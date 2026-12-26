/// Non-secret local preference storage adapters.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/preferences_controller.dart';

/// SharedPreferences-backed implementation of [LocalPreferencesStore].
///
/// Used strictly for non-secret UI settings (theme mode, locale, 3D mode).
class SharedPreferencesStore implements LocalPreferencesStore {
  SharedPreferencesStore({Future<SharedPreferences>? preferences})
      : _preferencesFuture = preferences ?? SharedPreferences.getInstance();

  final Future<SharedPreferences> _preferencesFuture;

  @override
  Future<String?> readString(String key) async {
    final SharedPreferences prefs = await _preferencesFuture;
    return prefs.getString(key);
  }

  @override
  Future<void> writeString(String key, String value) async {
    final SharedPreferences prefs = await _preferencesFuture;
    await prefs.setString(key, value);
  }

  @override
  Future<bool?> readBool(String key) async {
    final SharedPreferences prefs = await _preferencesFuture;
    return prefs.getBool(key);
  }

  @override
  Future<void> writeBool(String key, bool value) async {
    final SharedPreferences prefs = await _preferencesFuture;
    await prefs.setBool(key, value);
  }

  @override
  Future<void> remove(String key) async {
    final SharedPreferences prefs = await _preferencesFuture;
    await prefs.remove(key);
  }
}

/// In-memory [LocalPreferencesStore] for isolated unit tests.
class InMemoryPreferencesStore implements LocalPreferencesStore {
  final Map<String, Object> _data = <String, Object>{};

  @override
  Future<String?> readString(String key) async {
    final Object? value = _data[key];
    return value is String ? value : null;
  }

  @override
  Future<void> writeString(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<bool?> readBool(String key) async {
    final Object? value = _data[key];
    return value is bool ? value : null;
  }

  @override
  Future<void> writeBool(String key, bool value) async {
    _data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _data.remove(key);
  }
}
