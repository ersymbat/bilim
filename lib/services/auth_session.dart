import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

abstract final class AuthSession {
  /// Ағымдағы пайдаланушы. Профиль, тақырып және басқа экрандар осыны тыңдайды,
  /// сондықтан фото немесе аты-жөні сақталған сәтте бірден жаңарады.
  static final ValueNotifier<AppUser?> user = ValueNotifier<AppUser?>(null);

  static AppUser? get current => user.value;

  static void setUser(AppUser value) => user.value = value;

  static void clear() => user.value = null;
}
