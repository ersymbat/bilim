import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/app_user.dart';
import 'auth_session.dart';

enum LoginError { invalidCredentials, wrongRole }

/// Кіру нәтижесі: кірді, профиль таңдау керек немесе қате.
class LoginResult {
  const LoginResult.success(AppUser this.user)
    : error = null,
      actualRole = null,
      selectionToken = null,
      profiles = const [];
  const LoginResult.selection(String this.selectionToken, this.profiles)
    : user = null,
      error = null,
      actualRole = null;
  const LoginResult.failure(LoginError this.error, {this.actualRole})
    : user = null,
      selectionToken = null,
      profiles = const [];

  final AppUser? user;
  final LoginError? error;
  final UserRole? actualRole;

  /// Нөмірде бірнеше профиль болса: таңдау экранына беріледі.
  final String? selectionToken;
  final List<ProfileOption> profiles;

  bool get needsProfileSelection => selectionToken != null;
}

class AuthService {
  AuthService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// Рөл құқық бермейді: ол тек нөмірде бірнеше профиль болса, керегін бірден
  /// ашу үшін жіберіледі. Рөлді сервер дерекқордан алады.
  Future<LoginResult> login({
    required String phone,
    required String password,
    UserRole? role,
  }) async {
    try {
      final data = await _client.postPublic(
        '/auth/login',
        body: {
          'phone': phone,
          'password': password,
          if (role != null) 'expectedRole': role.apiValue,
        },
      ) as Map<String, dynamic>;
      final selectionToken = data['selectionToken'] as String?;
      if (selectionToken != null) {
        return LoginResult.selection(
          selectionToken,
          ProfileOption.listFrom(data['profiles']),
        );
      }
      return LoginResult.success(await _signedIn(data));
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

  /// Кірудің екінші қадамы: таңдау токені 5 минут жарамды.
  Future<AppUser> selectProfile({
    required String selectionToken,
    required String profileId,
  }) async {
    final data = await _client.postPublic(
      '/auth/select-profile',
      body: {'selectionToken': selectionToken, 'profileId': profileId},
    ) as Map<String, dynamic>;
    return _signedIn(data);
  }

  /// Осы нөмірдің профильдері. Біреу болса, ауыстыру батырмасы көрсетілмейді.
  Future<List<ProfileOption>> profiles() async =>
      ProfileOption.listFrom(await _client.get('/auth/profiles'));

  /// Құпия сөзсіз ауысу, тек өз нөміріңіздің профильдері арасында.
  /// Ескі профильдің refresh-токені серверде жабылады.
  Future<AppUser> switchProfile(String profileId) async {
    final data = await _client.post(
      '/auth/switch-profile',
      body: {
        'profileId': profileId,
        'refreshToken': await _client.currentRefreshToken(),
      },
    ) as Map<String, dynamic>;
    return _signedIn(data);
  }

  Future<AppUser> _signedIn(Map<String, dynamic> data) async {
    await _client.saveTokens(ApiClient.tokensFrom(data));
    final user = AppUser.fromApi(data['user'] as Map<String, dynamic>);
    AuthSession.setUser(user);
    return user;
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
