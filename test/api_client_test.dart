import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/core/network/api_exception.dart';
import 'package:home_learn/core/network/token_store.dart';
import 'package:home_learn/core/utils/error_text.dart';
import 'package:home_learn/models/app_user.dart';
import 'package:home_learn/services/auth_service.dart';
import 'package:home_learn/services/auth_session.dart';

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.tokens]);
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> write(AuthTokens value) async => tokens = value;
  @override
  Future<void> clear() async => tokens = null;
}

const _old = AuthTokens(accessToken: 'old-access', refreshToken: 'old-refresh');

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _error(int status, String code, [String message = 'Қате']) =>
    _json({'code': code, 'message': message}, status);

Map<String, Object?> _authResponse(String suffix, {String role = 'STUDENT'}) =>
    {
      'accessToken': 'access-$suffix',
      'refreshToken': 'refresh-$suffix',
      'accessTokenExpiresIn': 900,
      'user': {
        'id': 'user-1',
        'fullName': 'Әлихан',
        'phone': '77000000003',
        'role': role,
        'avatarUrl': null,
      },
    };

ApiClient _client(MemoryTokenStore store, MockClientHandler handler) =>
    ApiClient(
      baseUrl: 'http://server:8080/',
      tokens: store,
      client: MockClient(handler),
      timeout: const Duration(milliseconds: 200),
    );

void main() {
  group('запросы', () {
    test('адрес, токен и тело собираются в одном месте', () async {
      late http.Request seen;
      final client = _client(MemoryTokenStore(_old), (request) async {
        seen = request;
        return _json({'ok': true});
      });

      await client.post('/messages', body: {'body': 'Сәлем'});

      expect(seen.url.toString(), 'http://server:8080/api/v1/messages');
      expect(seen.headers['Authorization'], 'Bearer old-access');
      expect(jsonDecode(utf8.decode(seen.bodyBytes)), {'body': 'Сәлем'});
    });

    test('параметры передаются и кодируются', () async {
      late Uri seen;
      final client = _client(MemoryTokenStore(_old), (request) async {
        seen = request.url;
        return _json({});
      });

      await client.get('/news', query: {'page': '0', 'q': 'әкімші аты'});

      expect(seen.queryParameters, {'page': '0', 'q': 'әкімші аты'});
    });

    test('казахский текст читается как UTF-8 без заголовка charset', () async {
      final client = _client(
        MemoryTokenStore(_old),
        (_) async => http.Response.bytes(utf8.encode('{"name":"Әлихан"}'), 200),
      );

      expect(await client.get('/me'), {'name': 'Әлихан'});
    });

    test('ответ 204 без тела возвращает null', () async {
      final client = _client(
        MemoryTokenStore(_old),
        (_) async => http.Response('', 204),
      );

      expect(await client.delete('/news/1'), isNull);
    });
  });

  group('ошибки', () {
    test('формат ошибки сервера сохраняется целиком', () async {
      final client = _client(
        MemoryTokenStore(_old),
        (_) async => _json({
          'code': 'VALIDATION_ERROR',
          'message': 'Өрістерді тексеріңіз.',
          'fieldErrors': [
            {'field': 'phone', 'message': 'Телефон нөмірін дұрыс енгізіңіз'},
          ],
          'requestId': 'abc',
        }, 400),
      );

      final error = await client
          .get('/x')
          .then<ApiException>(
            (_) => fail('ожидалась ошибка'),
            onError: (Object e) => e as ApiException,
          );

      expect(error.statusCode, 400);
      expect(error.code, 'VALIDATION_ERROR');
      expect(error.fieldErrors['phone'], 'Телефон нөмірін дұрыс енгізіңіз');
      expect(errorText(error), 'Телефон нөмірін дұрыс енгізіңіз');
    });

    test('HTML от прокси не показывается пользователю', () async {
      final client = _client(
        MemoryTokenStore(_old),
        (_) async => http.Response('<html>502 Bad Gateway</html>', 502),
      );

      await expectLater(
        client.get('/x'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'UNEXPECTED_RESPONSE')
              .having((e) => e.message, 'message', isNot(contains('html'))),
        ),
      );
    });

    for (final (name, failure) in <(String, Object)>[
      ('нет соединения', const SocketException('refused')),
      ('ошибка HTTP-клиента', http.ClientException('closed')),
    ]) {
      test('$name превращается в понятную ошибку', () async {
        final client = _client(MemoryTokenStore(_old), (_) async {
          throw failure;
        });

        await expectLater(client.get('/x'), throwsA(isA<NetworkException>()));
        expect(errorText(const NetworkException()), contains('Серверге'));
      });
    }

    test('долгий ответ заканчивается ошибкой сети', () async {
      final client = _client(MemoryTokenStore(_old), (_) async {
        await Future<void>.delayed(const Duration(seconds: 5));
        return _json({});
      });

      await expectLater(client.get('/x'), throwsA(isA<NetworkException>()));
    });
  });

  group('обновление токена', () {
    test('после 401 токен обновляется, а запрос повторяется', () async {
      final store = MemoryTokenStore(_old);
      final seen = <String>[];
      final client = _client(store, (request) async {
        seen.add('${request.url.path} ${request.headers['Authorization']}');
        if (request.url.path.endsWith('/auth/refresh')) {
          expect(jsonDecode(request.body), {'refreshToken': 'old-refresh'});
          return _json(_authResponse('new'));
        }
        return request.headers['Authorization'] == 'Bearer access-new'
            ? _json({'ok': true})
            : _error(401, 'UNAUTHORIZED');
      });

      expect(await client.get('/me'), {'ok': true});
      expect(seen, [
        '/api/v1/me Bearer old-access',
        '/api/v1/auth/refresh null',
        '/api/v1/me Bearer access-new',
      ]);
      expect(store.tokens?.refreshToken, 'refresh-new');
    });

    test('параллельные запросы обновляют токен один раз', () async {
      var refreshes = 0;
      final client = _client(MemoryTokenStore(_old), (request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          refreshes++;
          // Повторное использование токена сервер считает кражей.
          expect(refreshes, 1);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return _json(_authResponse('new'));
        }
        return request.headers['Authorization'] == 'Bearer access-new'
            ? _json({'path': request.url.path})
            : _error(401, 'UNAUTHORIZED');
      });

      final results = await Future.wait([
        client.get('/a'),
        client.get('/b'),
        client.get('/c'),
      ]);

      expect(refreshes, 1);
      expect(results, hasLength(3));
    });

    test('отклонённый refresh завершает сессию', () async {
      final store = MemoryTokenStore(_old);
      var expired = 0;
      final client = _client(store, (request) async {
        return request.url.path.endsWith('/auth/refresh')
            ? _error(401, 'INVALID_REFRESH_TOKEN')
            : _error(401, 'UNAUTHORIZED');
      })..onSessionExpired = () => expired++;

      await expectLater(
        client.get('/me'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );

      expect(expired, 1);
      expect(store.tokens, isNull);
      expect(await client.hasSession, isFalse);
    });

    test('без сети при обновлении вход сохраняется', () async {
      final store = MemoryTokenStore(_old);
      var expired = 0;
      final client = _client(store, (request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          throw const SocketException('offline');
        }
        return _error(401, 'UNAUTHORIZED');
      })..onSessionExpired = () => expired++;

      await expectLater(client.get('/me'), throwsA(isA<NetworkException>()));

      expect(expired, 0);
      expect(store.tokens?.refreshToken, 'old-refresh');
    });

    test('сбой сервера при обновлении не завершает сессию', () async {
      final store = MemoryTokenStore(_old);
      final client = _client(store, (request) async {
        return request.url.path.endsWith('/auth/refresh')
            ? _error(500, 'INTERNAL_ERROR')
            : _error(401, 'UNAUTHORIZED');
      });

      await expectLater(client.get('/me'), throwsA(isA<ApiException>()));

      expect(store.tokens?.refreshToken, 'old-refresh');
    });

    test('401 и после обновления завершает сессию без цикла', () async {
      final store = MemoryTokenStore(_old);
      var calls = 0;
      var expired = 0;
      final client = _client(store, (request) async {
        calls++;
        return request.url.path.endsWith('/auth/refresh')
            ? _json(_authResponse('new'))
            : _error(401, 'UNAUTHORIZED');
      })..onSessionExpired = () => expired++;

      await expectLater(client.get('/me'), throwsA(isA<ApiException>()));

      expect(calls, 3);
      expect(expired, 1);
      expect(store.tokens, isNull);
    });

    test('поздний ответ refresh не возвращает сессию после выхода', () async {
      final store = MemoryTokenStore(_old);
      final refreshGate = Completer<void>();
      final client = _client(store, (request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          await refreshGate.future;
          return _json(_authResponse('new'));
        }
        return _error(401, 'UNAUTHORIZED');
      });

      final pending = client.get('/me').catchError((_) => null);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await client.clearSession();
      refreshGate.complete();
      await pending;

      expect(store.tokens, isNull);
      expect(await client.hasSession, isFalse);
    });

    test('403 не считается окончанием сессии', () async {
      final store = MemoryTokenStore(_old);
      var calls = 0;
      final client = _client(store, (_) async {
        calls++;
        return _error(403, 'FORBIDDEN');
      });

      await expectLater(client.get('/x'), throwsA(isA<ApiException>()));

      expect(calls, 1);
      expect(store.tokens, isNotNull);
    });
  });

  group('вход и выход', () {
    setUp(AuthSession.clear);

    test('вход сохраняет токены, а роль берёт из ответа сервера', () async {
      final store = MemoryTokenStore();
      late Map<String, dynamic> sent;
      final auth = AuthService(
        client: _client(store, (request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          expect(request.headers.containsKey('Authorization'), isFalse);
          return _json(_authResponse('a', role: 'TEACHER'));
        }),
      );

      final result = await auth.login(
        phone: '+7 700 000 00 03',
        password: 'Secret123!',
        role: UserRole.teacher,
      );

      expect(sent, {
        'phone': '+7 700 000 00 03',
        'password': 'Secret123!',
        'expectedRole': 'TEACHER',
      });
      expect(result.user?.role, UserRole.teacher);
      expect(result.user?.teacherId, 'user-1');
      expect(result.user?.studentId, isNull);
      expect(store.tokens?.accessToken, 'access-a');
      expect(AuthSession.current?.fullName, 'Әлихан');
    });

    test('неверный пароль не запускает обновление токена', () async {
      var calls = 0;
      final auth = AuthService(
        client: _client(MemoryTokenStore(_old), (_) async {
          calls++;
          return _error(401, 'INVALID_CREDENTIALS');
        }),
      );

      final result = await auth.login(
        phone: '77000000003',
        password: 'wrong-password',
        role: UserRole.student,
      );

      expect(result.error, LoginError.invalidCredentials);
      expect(calls, 1);
      expect(AuthSession.current, isNull);
    });

    test('чужая роль сообщает настоящую роль и не даёт входа', () async {
      final store = MemoryTokenStore();
      final auth = AuthService(
        client: _client(
          store,
          (_) async => _json({
            'code': 'WRONG_ROLE',
            'message': 'Қате',
            'actualRole': 'STUDENT',
          }, 403),
        ),
      );

      final result = await auth.login(
        phone: '77000000003',
        password: 'Secret123!',
        role: UserRole.admin,
      );

      expect(result.error, LoginError.wrongRole);
      expect(result.actualRole, UserRole.student);
      expect(store.tokens, isNull);
    });

    test('блокировка показывается текстом сервера', () async {
      final auth = AuthService(
        client: _client(
          MemoryTokenStore(),
          (_) async => _error(429, 'LOGIN_LOCKED', 'Кіру уақытша бұғатталды.'),
        ),
      );

      await expectLater(
        auth.login(phone: '7', password: 'x', role: UserRole.student),
        throwsA(
          isA<ApiException>().having(
            (e) => errorText(e),
            'text',
            'Кіру уақытша бұғатталды.',
          ),
        ),
      );
    });

    test('восстановление: нет токенов, значит нет запроса', () async {
      final auth = AuthService(
        client: _client(MemoryTokenStore(), (_) async {
          fail('запроса быть не должно');
        }),
      );

      expect(await auth.restoreSession(), isNull);
    });

    test('восстановление берёт пользователя с сервера', () async {
      final auth = AuthService(
        client: _client(
          MemoryTokenStore(_old),
          (_) async => _json({
            'id': 'admin-1',
            'fullName': 'Әкімші',
            'phone': '77000000001',
            'role': 'ADMIN',
            'avatarUrl': null,
          }),
        ),
      );

      final user = await auth.restoreSession();

      expect(user?.role, UserRole.admin);
      expect(AuthSession.current?.id, 'admin-1');
    });

    test('восстановление без сети сохраняет вход для повтора', () async {
      final store = MemoryTokenStore(_old);
      final auth = AuthService(
        client: _client(store, (_) async {
          throw const SocketException('offline');
        }),
      );

      await expectLater(
        auth.restoreSession(),
        throwsA(isA<NetworkException>()),
      );
      expect(store.tokens, isNotNull);
    });

    test('удалённый пользователь попадает на экран входа', () async {
      final store = MemoryTokenStore(_old);
      final auth = AuthService(
        client: _client(
          store,
          (request) async => request.url.path.endsWith('/auth/refresh')
              ? _error(401, 'INVALID_REFRESH_TOKEN')
              : _error(401, 'UNAUTHORIZED'),
        ),
      );

      expect(await auth.restoreSession(), isNull);
      expect(store.tokens, isNull);
    });

    test('выход отзывает токен на сервере', () async {
      final store = MemoryTokenStore(_old);
      late String body;
      final auth = AuthService(
        client: _client(store, (request) async {
          body = request.body;
          return http.Response('', 204);
        }),
      );
      AuthSession.setUser(
        const AppUser(id: '1', fullName: 'А', phone: '7', role: UserRole.admin),
      );

      await auth.logout();

      expect(jsonDecode(body), {'refreshToken': 'old-refresh'});
      expect(store.tokens, isNull);
      expect(AuthSession.current, isNull);
    });

    test('выход работает без сети и не показывает истечение сессии', () async {
      final store = MemoryTokenStore(_old);
      var expired = 0;
      final client = _client(store, (_) async {
        throw const SocketException('offline');
      })..onSessionExpired = () => expired++;

      await AuthService(client: client).logout();

      expect(store.tokens, isNull);
      expect(expired, 0);
    });

    test('выход с истёкшим токеном отзывает уже новый refresh', () async {
      final bodies = <String>[];
      final client = _client(MemoryTokenStore(_old), (request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _json(_authResponse('new'));
        }
        if (request.headers['Authorization'] != 'Bearer access-new') {
          return _error(401, 'UNAUTHORIZED');
        }
        bodies.add(request.body);
        return http.Response('', 204);
      });

      await client.logout();

      expect(jsonDecode(bodies.single), {'refreshToken': 'refresh-new'});
    });
  });
}
