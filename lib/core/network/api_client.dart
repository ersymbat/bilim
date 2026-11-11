import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'api_exception.dart';
import 'token_store.dart';

/// Сервермен байланыстың жалғыз нүктесі: адрес, токен, қате форматы және
/// токенді жаңарту тек осында.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required TokenStore tokens,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _origin = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _apiRoot = '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/api/v1',
       _store = tokens,
       _http = client ?? http.Client();

  static final ApiClient instance = ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokens: SecureTokenStore(),
  );

  static const _maxPageSize = 100;

  final String _origin;
  final String _apiRoot;
  final TokenStore _store;
  final http.Client _http;
  final Duration timeout;

  /// Сессия серверде аяқталғанда шақырылады: қолданба кіру экранын ашады.
  void Function()? onSessionExpired;

  AuthTokens? _tokens;
  bool _loaded = false;
  Future<void>? _refreshing;

  /// Шығудан кейін кешіккен жаңарту жауабы сессияны қайта тірілтпеуі үшін.
  int _sessionVersion = 0;

  Future<bool> get hasSession async {
    await _ensureLoaded();
    return _tokens != null;
  }

  /// WebSocket сияқты HTTP клиенттен тыс байланыстар үшін.
  /// Мерзімі өткен токенді жаңарту үшін алдымен кез келген REST сұрауын жіберіңіз.
  Future<String?> currentAccessToken() async {
    await _ensureLoaded();
    return _tokens?.accessToken;
  }

  Future<String?> currentRefreshToken() async {
    await _ensureLoaded();
    return _tokens?.refreshToken;
  }

  /// Сервер адресі ws:// немесе wss:// түрінде: HTTPS болса, байланыс та шифрланады.
  Uri webSocketUri(String path) {
    final origin = Uri.parse(_origin);
    return origin.replace(
      scheme: origin.scheme == 'https' ? 'wss' : 'ws',
      path: '${origin.path}$path',
    );
  }

  Future<void> saveTokens(AuthTokens tokens) async {
    _sessionVersion++;
    _loaded = true;
    _tokens = tokens;
    await _store.write(tokens);
  }

  Future<void> clearSession() async {
    _sessionVersion++;
    _loaded = true;
    _tokens = null;
    await _store.clear();
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _authorized('GET', path, query: query);

  Future<dynamic> post(String path, {Object? body}) =>
      _authorized('POST', path, body: () => body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _authorized('PATCH', path, body: () => body);

  Future<dynamic> delete(String path) => _authorized('DELETE', path);

  /// Тізімнің барлық беттерін жинайды: экрандар пагинацияны білмейді.
  Future<List<Map<String, dynamic>>> getAllPages(
    String path, {
    Map<String, String>? query,
  }) async {
    final items = <Map<String, dynamic>>[];
    for (var page = 0; ; page++) {
      final data = await get(
        path,
        query: {...?query, 'page': '$page', 'size': '$_maxPageSize'},
      ) as Map<String, dynamic>;
      items.addAll((data['items'] as List<dynamic>).cast());
      if (page + 1 >= (data['totalPages'] as num)) return items;
    }
  }

  /// Токенмен қорғалған файл, мысалы профиль фотосы.
  Future<Uint8List> getBytes(String relativeUrl) async {
    final response = await _withToken(
      (accessToken) => _send(
        http.Request('GET', Uri.parse('$_origin$relativeUrl')),
        accessToken,
      ),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    return throw _decodeError(response);
  }

  Future<dynamic> putFile(
    String path, {
    required String field,
    required String filePath,
  }) => _sendFile('PUT', path, field: field, filePath: filePath);

  Future<dynamic> postFile(
    String path, {
    required String field,
    required String filePath,
  }) => _sendFile('POST', path, field: field, filePath: filePath);

  Future<dynamic> _sendFile(
    String method,
    String path, {
    required String field,
    required String filePath,
  }) async => _decode(
    await _withToken((accessToken) async {
      final request = http.MultipartRequest(method, Uri.parse('$_apiRoot$path'))
        ..files.add(await http.MultipartFile.fromPath(field, filePath));
      return _send(request, accessToken);
    }),
  );

  /// Токенсіз сұраулар үшін, мысалы кіру. 401 бұл жерде сессияға әсер етпейді.
  Future<dynamic> postPublic(String path, {Object? body}) async =>
      _decode(await _transmit('POST', path, body: body));

  /// Серверде жазылады, бірақ құрылғыдағы сессия кез келген жағдайда өшіріледі:
  /// интернет жоқ болса да пайдаланушы шыға алады.
  Future<void> logout() async {
    await _ensureLoaded();
    try {
      if (_tokens != null) {
        await _authorized(
          'POST',
          '/auth/logout',
          // Сұрау кезінде токен жаңарса, ескісі емес, жаңасы жабылады.
          body: () => {'refreshToken': _tokens?.refreshToken},
          notifyExpired: false,
        );
      }
    } on ApiException {
      // Сессия серверде онсыз да жарамсыз.
    } on NetworkException {
      // Токен өз мерзімі біткенде жарамсыз болады.
    } finally {
      await clearSession();
    }
  }

  Future<dynamic> _authorized(
    String method,
    String path, {
    Map<String, String>? query,
    Object? Function()? body,
    bool notifyExpired = true,
  }) async => _decode(
    await _withToken(
      (accessToken) => _transmit(
        method,
        path,
        query: query,
        body: body?.call(),
        accessToken: accessToken,
      ),
      notifyExpired: notifyExpired,
    ),
  );

  /// Сұрауды токенмен жібереді. 401 болса, токенді жаңартып, бір рет қайталайды.
  Future<http.Response> _withToken(
    Future<http.Response> Function(String? accessToken) send, {
    bool notifyExpired = true,
  }) async {
    await _ensureLoaded();
    final used = _tokens;
    var response = await send(used?.accessToken);
    if (response.statusCode != HttpStatus.unauthorized || used == null) {
      return response;
    }
    // Токен басқа сұрау кезінде жаңарып үлгерсе, серверге қайта бармаймыз.
    if (identical(_tokens, used)) await _refresh(notifyExpired);
    final fresh = _tokens;
    if (fresh == null) return response;
    response = await send(fresh.accessToken);
    if (response.statusCode == HttpStatus.unauthorized) {
      await _expire(notifyExpired);
    }
    return response;
  }

  /// Бірнеше сұрау қатар 401 алса да, жаңарту бір рет орындалады: сервер
  /// ескі токеннің қайта қолданылуын ұрлық деп санап, бүкіл сессияны жабады.
  Future<void> _refresh(bool notifyExpired) =>
      _refreshing ??= _performRefresh(notifyExpired)
          .whenComplete(() => _refreshing = null);

  Future<void> _performRefresh(bool notifyExpired) async {
    final version = _sessionVersion;
    final response = await _transmit(
      'POST',
      '/auth/refresh',
      body: {'refreshToken': _tokens!.refreshToken},
    );
    if (version != _sessionVersion) return;
    if (response.statusCode == HttpStatus.unauthorized) {
      await _expire(notifyExpired);
      return;
    }
    // Желі немесе сервер ақауында токендер сақталады: кейін қайталауға болады.
    final data = _decode(response) as Map<String, dynamic>;
    await saveTokens(tokensFrom(data));
  }

  Future<void> _expire(bool notify) async {
    await clearSession();
    if (notify) onSessionExpired?.call();
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    final stored = await _store.read();
    if (_loaded) return;
    _tokens = stored;
    _loaded = true;
  }

  Future<http.Response> _transmit(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    String? accessToken,
  }) async {
    final request = http.Request(
      method,
      Uri.parse('$_apiRoot$path').replace(queryParameters: query),
    );
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    return _send(request, accessToken);
  }

  Future<http.Response> _send(
    http.BaseRequest request,
    String? accessToken,
  ) async {
    request.headers['Accept'] = 'application/json';
    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    try {
      final streamed = await _http.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException catch (error) {
      throw _networkFailure(request, error);
    } on http.ClientException catch (error) {
      throw _networkFailure(request, error);
    } on IOException catch (error) {
      throw _networkFailure(request, error);
    }
  }

  /// Пайдаланушыға жалпы хабар көрсетіледі, себебі журналда қалады.
  static NetworkException _networkFailure(
    http.BaseRequest request,
    Object error,
  ) {
    debugPrint(
      'HomeLearn network: ${request.method} ${request.url.path}: $error',
    );
    return const NetworkException();
  }

  static AuthTokens tokensFrom(Map<String, dynamic> data) => AuthTokens(
    accessToken: data['accessToken'] as String,
    refreshToken: data['refreshToken'] as String,
  );

  static dynamic _decode(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (response.bodyBytes.isEmpty) return null;
      final data = _parse(response);
      if (data == null) throw _unexpected(status);
      return data;
    }
    throw _decodeError(response);
  }

  static ApiException _decodeError(http.Response response) {
    final status = response.statusCode;
    final data = _parse(response);
    if (data is! Map<String, dynamic> || data['code'] is! String) {
      // Мысалы, прокси қайтарған HTML: мұндай мәтін пайдаланушыға көрсетілмейді.
      return _unexpected(status);
    }
    return ApiException(
      statusCode: status,
      code: data['code'] as String,
      message: data['message'] as String? ?? _unexpected(status).message,
      fieldErrors: {
        for (final item in data['fieldErrors'] as List<dynamic>? ?? const [])
          (item as Map<String, dynamic>)['field'] as String:
              item['message'] as String,
      },
      details: data,
    );
  }

  static Object? _parse(http.Response response) {
    try {
      // response.body тақырыпқа сенеді, ал қазақ әріптері UTF-8 ретінде оқылуы керек.
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  static ApiException _unexpected(int status) => ApiException(
    statusCode: status,
    code: 'UNEXPECTED_RESPONSE',
    message: 'Әрекет орындалмады. Қайталап көріңіз.',
  );
}
