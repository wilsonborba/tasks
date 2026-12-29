/// Presentation-layer ChangeNotifier mapping pure [AppPreferences] to Flutter
/// [ThemeMode] and [Locale] state.
library;

import 'package:flutter/material.dart';

import '../../../core/preferences.dart';

/// Persists and exposes Flutter theme, locale, and minimal 3D presentation
/// preferences backed by [LocalPreferencesStore].
class PreferencesController extends ChangeNotifier {
  PreferencesController({
    required LocalPreferencesStore store,
    AppPreferences initial = const AppPreferences(),
  })  : _store = store,
        _preferences = initial;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
    Locale('th'),
  ];

  final LocalPreferencesStore _store;
  AppPreferences _preferences;
  bool _loaded = false;

  AppPreferences get preferences => _preferences;
  ThemeMode get themeMode => toThemeMode(_preferences.theme);
  Locale get locale => Locale(_preferences.localeCode);
  bool get minimal3dMode => _preferences.minimal3dMode;
  bool get loaded => _loaded;

  /// Restores persisted non-secret preferences from [_store].
  Future<void> load() async {
    AppThemePreference nextTheme = _preferences.theme;
    String nextLocale = _preferences.localeCode;
    bool nextMinimal3d = _preferences.minimal3dMode;

    final String? savedTheme =
        await _store.readString(AppPreferences.themeModeKey);
    if (savedTheme != null) {
      nextTheme = AppThemePreference.parse(savedTheme);
    }

    final String? savedLocale =
        await _store.readString(AppPreferences.localeKey);
    if (savedLocale != null && savedLocale.trim().isNotEmpty) {
      nextLocale = AppPreferences.normalizeLocaleCode(savedLocale);
    }

    final bool? savedMinimal3d =
        await _store.readBool(AppPreferences.minimal3dModeKey);
    if (savedMinimal3d != null) {
      nextMinimal3d = savedMinimal3d;
    }

    _preferences = AppPreferences(
      theme: nextTheme,
      localeCode: nextLocale,
      minimal3dMode: nextMinimal3d,
    );
    _loaded = true;
    notifyListeners();
  }

  /// Updates and persists [mode] (`system`, `light`, or `dark`).
  Future<void> setThemeMode(ThemeMode mode) async {
    final AppThemePreference pref = fromThemeMode(mode);
    if (_preferences.theme == pref) {
      return;
    }
    _preferences = _preferences.copyWith(theme: pref);
    notifyListeners();
    await _store.writeString(AppPreferences.themeModeKey, pref.value);
  }

  /// Cycles between Light and Dark theme modes for quick toggles.
  Future<void> toggleLightDark(Brightness currentBrightness) {
    final ThemeMode next =
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    return setThemeMode(next);
  }

  /// Updates and persists [locale] when supported.
  Future<void> setLocale(Locale locale) async {
    final String normalized =
        AppPreferences.normalizeLocaleCode(locale.languageCode);
    if (_preferences.localeCode == normalized) {
      return;
    }
    _preferences = _preferences.copyWith(localeCode: normalized);
    notifyListeners();
    await _store.writeString(AppPreferences.localeKey, normalized);
  }

  /// Updates and persists the minimal 3D presentation flag.
  Future<void> setMinimal3dMode(bool enabled) async {
    if (_preferences.minimal3dMode == enabled) {
      return;
    }
    _preferences = _preferences.copyWith(minimal3dMode: enabled);
    notifyListeners();
    await _store.writeBool(AppPreferences.minimal3dModeKey, enabled);
  }

  /// Reads the last saved non-secret workspace screen state so relaunches and
  /// OS background evictions restore the exact section, workspace, and item.
  Future<
      ({
        String? sectionId,
        String? workspaceFilterId,
        String? selectedTaskId,
        String? selectedDraftId,
        String? searchQuery,
      })> readWorkspaceState() async {
    return (
      sectionId: await _store.readString(AppPreferences.lastSectionKey),
      workspaceFilterId:
          await _store.readString(AppPreferences.lastWorkspaceKey),
      selectedTaskId: await _store.readString(AppPreferences.lastTaskIdKey),
      selectedDraftId: await _store.readString(AppPreferences.lastDraftIdKey),
      searchQuery: await _store.readString(AppPreferences.lastSearchQueryKey),
    );
  }

  Future<void> saveWorkspaceState({
    String? sectionId,
    String? workspaceFilterId,
    bool updateWorkspaceFilter = false,
    String? selectedTaskId,
    bool updateSelectedTask = false,
    String? selectedDraftId,
    bool updateSelectedDraft = false,
    String? searchQuery,
    bool updateSearchQuery = false,
  }) async {
    if (sectionId != null && sectionId.trim().isNotEmpty) {
      await _store.writeString(AppPreferences.lastSectionKey, sectionId.trim());
    }
    if (updateWorkspaceFilter) {
      if (workspaceFilterId == null || workspaceFilterId.trim().isEmpty) {
        await _store.remove(AppPreferences.lastWorkspaceKey);
      } else {
        await _store.writeString(
          AppPreferences.lastWorkspaceKey,
          workspaceFilterId.trim(),
        );
      }
    }
    if (updateSelectedTask) {
      if (selectedTaskId == null || selectedTaskId.trim().isEmpty) {
        await _store.remove(AppPreferences.lastTaskIdKey);
      } else {
        await _store.writeString(
          AppPreferences.lastTaskIdKey,
          selectedTaskId.trim(),
        );
      }
    }
    if (updateSelectedDraft) {
      if (selectedDraftId == null || selectedDraftId.trim().isEmpty) {
        await _store.remove(AppPreferences.lastDraftIdKey);
      } else {
        await _store.writeString(
          AppPreferences.lastDraftIdKey,
          selectedDraftId.trim(),
        );
      }
    }
    if (updateSearchQuery) {
      if (searchQuery == null || searchQuery.isEmpty) {
        await _store.remove(AppPreferences.lastSearchQueryKey);
      } else {
        await _store.writeString(
          AppPreferences.lastSearchQueryKey,
          searchQuery,
        );
      }
    }
  }

  Future<void> clearWorkspaceState() async {
    await _store.remove(AppPreferences.lastSectionKey);
    await _store.remove(AppPreferences.lastWorkspaceKey);
    await _store.remove(AppPreferences.lastTaskIdKey);
    await _store.remove(AppPreferences.lastDraftIdKey);
    await _store.remove(AppPreferences.lastSearchQueryKey);
  }

  static ThemeMode toThemeMode(AppThemePreference preference) {
    switch (preference) {
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  static AppThemePreference fromThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return AppThemePreference.light;
      case ThemeMode.dark:
        return AppThemePreference.dark;
      case ThemeMode.system:
        return AppThemePreference.system;
    }
  }
}
