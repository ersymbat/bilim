import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/app_user.dart';
import 'auth_session.dart';

enum LoginError { invalidCredentials, wrongRole }

class LoginResult {
  const LoginResult.success(AppUser this.user)
    : error = null,
      actualRole = null;
  const LoginResult.failure(LoginError this.error, {this.actualRole})
    : user = null;

  final AppUser? user;
  final LoginError? error;
  final UserRole? actualRole;
}

class AuthService {
  AuthService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Таңдалған рөл құқық бермейді, ол тек түсінікті қате үшін жіберіледі.
  /// Рөлді сервер дерекқордан алады.
  Future<LoginResult> login({
    required String phone,
    required String password,
    required UserRole role,
  }) async {
    try {
      final data = await _client.postPublic(
        '/auth/login',
        body: {
          'phone': phone,
          'password': password,
          'expectedRole': role.apiValue,
        },
      ) as Map<String, dynamic>;
      await _client.saveTokens(ApiClient.tokensFrom(data));
      final user = AppUser.fromApi(data['user'] as Map<String, dynamic>);
      AuthSession.setUser(user);
      return LoginResult.success(user);
    } on ApiException catch (error) {
      return switch (error.code) {
        'INVALID_CREDENTIALS' => const LoginResult.failure(
          LoginError.invalidCredentials,
        ),
        'WRONG_ROLE' => LoginResult.failure(
          LoginError.wrongRole,
          actualRole: UserRole.fromApi(error.details['actualRole']! as String),
        ),
        _ => throw error,
      };
    }
  }

  /// Қолданба қайта ашылғанда сақталған кіруді қалпына келтіреді.
  /// Желі қатесі сыртқа шығады: сессия әлі жарамды болуы мүмкін, сондықтан
  /// пайдаланушыны шығармай, қайталауды ұсынамыз.
  Future<AppUser?> restoreSession() async {
    if (!await _client.hasSession) return null;
    try {
      final data = await _client.get('/me') as Map<String, dynamic>;
      final user = AppUser.fromApi(data);
      AuthSession.setUser(user);
      return user;
    } on ApiException catch (error) {
      if (error.statusCode == 401) return null;
      rethrow;
    }
  }

  Future<void> logout() async {
    await _client.logout();
    AuthSession.clear();
  }
}
