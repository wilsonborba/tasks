/// Non-secret key-value storage contract and theme/locale preference controller.
library;

import 'package:flutter/material.dart';

/// Persistence interface for non-secret UI preferences (theme, locale, 3D mode).
///
/// Never use this interface for session cookies, tokens, or credentials.
abstract interface class LocalPreferencesStore {
  Future<String?> readString(String key);
  Future<void> writeString(String key, String value);
  Future<bool?> readBool(String key);
  Future<void> writeBool(String key, bool value);
  Future<void> remove(String key);
}

/// Supported UI preferences persisted across sessions.
class PreferencesController extends ChangeNotifier {
  PreferencesController({
    required LocalPreferencesStore store,
    ThemeMode initialThemeMode = ThemeMode.system,
    Locale initialLocale = const Locale('en'),
    bool initialMinimal3dMode = false,
  })  : _store = store,
        _themeMode = initialThemeMode,
        _locale = initialLocale,
        _minimal3dMode = initialMinimal3dMode;

  static const String themeModeKey = 'tasks.preferences.theme_mode';
  static const String localeKey = 'tasks.preferences.locale';
  static const String minimal3dModeKey = 'tasks.preferences.minimal_3d_mode';

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
    Locale('th'),
  ];

  final LocalPreferencesStore _store;
  ThemeMode _themeMode;
  Locale _locale;
  bool _minimal3dMode;
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  Locale get locale => _locale;
  bool get minimal3dMode => _minimal3dMode;
  bool get loaded => _loaded;

  /// Restores persisted non-secret preferences from [_store].
  Future<void> load() async {
    final String? savedTheme = await _store.readString(themeModeKey);
    if (savedTheme != null) {
      _themeMode = parseThemeMode(savedTheme);
    }

    final String? savedLocale = await _store.readString(localeKey);
    if (savedLocale != null && savedLocale.trim().isNotEmpty) {
      _locale = parseLocale(savedLocale);
    }

    final bool? savedMinimal3d = await _store.readBool(minimal3dModeKey);
    if (savedMinimal3d != null) {
      _minimal3dMode = savedMinimal3d;
    }

    _loaded = true;
    notifyListeners();
  }

  /// Updates and persists [mode] (`system`, `light`, or `dark`).
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
    await _store.writeString(themeModeKey, encodeThemeMode(mode));
  }

  /// Cycles between Light and Dark theme modes for quick toggles.
  Future<void> toggleLightDark(Brightness currentBrightness) {
    final ThemeMode next =
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    return setThemeMode(next);
  }

  /// Updates and persists [locale] when supported.
  Future<void> setLocale(Locale locale) async {
    final Locale normalized = _normalizeLocale(locale);
    if (_locale == normalized) {
      return;
    }
    _locale = normalized;
    notifyListeners();
    await _store.writeString(localeKey, normalized.languageCode);
  }

  /// Updates and persists the minimal 3D presentation flag.
  Future<void> setMinimal3dMode(bool enabled) async {
    if (_minimal3dMode == enabled) {
      return;
    }
    _minimal3dMode = enabled;
    notifyListeners();
    await _store.writeBool(minimal3dModeKey, enabled);
  }

  static String encodeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static ThemeMode parseThemeMode(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static Locale parseLocale(String raw) {
    final String code = raw.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return _normalizeLocale(Locale(code));
  }

  static Locale _normalizeLocale(Locale candidate) {
    for (final Locale supported in supportedLocales) {
      if (supported.languageCode == candidate.languageCode) {
        return supported;
      }
    }
    return supportedLocales.first;
  }
}
