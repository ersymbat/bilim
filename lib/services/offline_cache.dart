import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class OfflineCache {
  const OfflineCache(this._preferences);

  final SharedPreferences _preferences;

  List<String> readStringList(String key) =>
      _preferences.getStringList(key) ?? const [];

  Future<void> writeStringList(String key, Iterable<String> values) =>
      _preferences.setStringList(key, values.toList(growable: false));

  Object? readJson(String key) {
    final value = _preferences.getString(key);
    if (value == null) return null;
    return jsonDecode(value);
  }

  Future<void> writeJson(String key, Object? value) =>
      _preferences.setString(key, jsonEncode(value));
}
