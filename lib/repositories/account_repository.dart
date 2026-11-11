import 'dart:async';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import '../services/auth_session.dart';
import '../services/data_events.dart';
import 'api_helpers.dart';

class AccountRepository {
  AccountRepository({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<AppUser>> getAdmins() async => [
    for (final json in (await _client.get('/admin/admins') as List<dynamic>))
      AppUser.fromApi({...json as Json, 'role': 'ADMIN'}),
  ];

  /// Бос нәтиже: профиль бар аккаунтқа қосылды, құпия сөз өзгермеді.
  Future<String?> addAdmin({
    required String fullName,
    required String phone,
    bool linkExistingAccount = false,
  }) async {
    final data = await _client.post(
      '/admin/admins',
      body: {
        'fullName': fullName,
        'phone': phone,
        if (linkExistingAccount) 'linkExistingAccount': true,
      },
    ) as Json;
    DataEvents.changed();
    return data['temporaryPassword'] as String?;
  }

  Future<void> deleteAdmin(String id) async {
    await _client.delete('/admin/admins/$id');
    DataEvents.changed();
  }

  Future<String> resetPassword(String accountId) async {
    final data =
        await _client.post('/admin/users/$accountId/reset-password') as Json;
    return data['temporaryPassword'] as String;
  }

  /// Сервер құпия сөз ауысқанда барлық сессияны жабады. Пайдаланушы осы
  /// құрылғыда жаңа құпия сөзбен қайта кіреді, сондықтан ештеңе байқамайды.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _client.post(
      '/auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    final data = await _client.postPublic(
      '/auth/login',
      body: {'phone': AuthSession.current!.phone, 'password': newPassword},
    ) as Json;
    await _client.saveTokens(ApiClient.tokensFrom(data));
  }

  Future<AppUser> saveProfile({
    required AppUser user,
    required String fullName,
    String? pickedPhotoPath,
  }) async {
    if (pickedPhotoPath != null) {
      await _client.putFile(
        '/me/avatar',
        field: 'file',
        filePath: pickedPhotoPath,
      );
    }
    final data =
        await _client.patch('/me', body: {'fullName': fullName}) as Json;
    DataEvents.changed();
    return AppUser.fromApi(data);
  }
}
