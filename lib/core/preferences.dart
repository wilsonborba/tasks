/// Pure Dart preference models and non-secret storage contract.
library;

/// Platform-agnostic theme preference values persisted across sessions.
enum AppThemePreference {
  system('system'),
  light('light'),
  dark('dark');

  const AppThemePreference(this.value);

  final String value;

  static AppThemePreference parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'light':
        return AppThemePreference.light;
      case 'dark':
        return AppThemePreference.dark;
      default:
        return AppThemePreference.system;
    }
  }
}

/// Immutable snapshot of non-secret UI preferences.
class AppPreferences {
  const AppPreferences({
    this.theme = AppThemePreference.system,
    this.localeCode = defaultLocaleCode,
    this.minimal3dMode = false,
  });

  static const String themeModeKey = 'tasks.preferences.theme_mode';
  static const String localeKey = 'tasks.preferences.locale';
  static const String minimal3dModeKey = 'tasks.preferences.minimal_3d_mode';
  static const String lastSectionKey = 'tasks.state.last_section';
  static const String lastWorkspaceKey = 'tasks.state.last_workspace_filter';
  static const String lastTaskIdKey = 'tasks.state.last_task_id';
  static const String lastDraftIdKey = 'tasks.state.last_draft_id';
  static const String lastSearchQueryKey = 'tasks.state.last_search_query';

  static const String defaultLocaleCode = 'en';
  static const List<String> supportedLocaleCodes = <String>['en', 'pt', 'th'];

  final AppThemePreference theme;
  final String localeCode;
  final bool minimal3dMode;

  /// Normalizes a locale tag such as `th_TH` or `pt-BR` to a supported code.
  static String normalizeLocaleCode(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return defaultLocaleCode;
    }
    final String primary =
        raw.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return supportedLocaleCodes.contains(primary)
        ? primary
        : defaultLocaleCode;
  }

  AppPreferences copyWith({
    AppThemePreference? theme,
    String? localeCode,
    bool? minimal3dMode,
  }) {
    return AppPreferences(
      theme: theme ?? this.theme,
      localeCode: localeCode != null
          ? normalizeLocaleCode(localeCode)
          : this.localeCode,
      minimal3dMode: minimal3dMode ?? this.minimal3dMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AppPreferences &&
        other.theme == theme &&
        other.localeCode == localeCode &&
        other.minimal3dMode == minimal3dMode;
  }

  @override
  int get hashCode => Object.hash(theme, localeCode, minimal3dMode);
}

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
