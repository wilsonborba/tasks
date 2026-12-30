/// Non-secret runtime configuration and canonical Asodya ecosystem URLs.
library;

/// Immutable environment configuration for the Tasks application.
class AppSettings {
  const AppSettings({
    this.apiBaseUrl = defaultApiBaseUrl,
    this.tasksAppUrl = defaultTasksAppUrl,
    this.supportsUrl = defaultSupportsUrl,
    this.profileUrl = defaultProfileUrl,
    this.asodyaHubUrl = defaultAsodyaHubUrl,
    this.authAppUrl = defaultAuthAppUrl,
    this.authAppContextKey = defaultAuthAppContextKey,
    this.appSlug = defaultAppSlug,
    this.appName = defaultAppName,
    this.githubOwner = defaultGithubOwner,
    this.githubRepo = defaultGithubRepo,
    this.development = false,
  });

  /// Builds settings from compile-time `--dart-define` values with production
  /// defaults.
  factory AppSettings.fromEnvironment() {
    return const AppSettings(
      apiBaseUrl: String.fromEnvironment(
        'ASODYA_API_URL',
        defaultValue: defaultApiBaseUrl,
      ),
      tasksAppUrl: String.fromEnvironment(
        'ASODYA_TASKS_URL',
        defaultValue: defaultTasksAppUrl,
      ),
      supportsUrl: String.fromEnvironment(
        'ASODYA_SUPPORTS_URL',
        defaultValue: defaultSupportsUrl,
      ),
      profileUrl: String.fromEnvironment(
        'ASODYA_PROFILE_URL',
        defaultValue: defaultProfileUrl,
      ),
      asodyaHubUrl: String.fromEnvironment(
        'ASODYA_HUB_URL',
        defaultValue: defaultAsodyaHubUrl,
      ),
      authAppUrl: String.fromEnvironment(
        'ASODYA_AUTH_URL',
        defaultValue: defaultAuthAppUrl,
      ),
      authAppContextKey: String.fromEnvironment(
        'AUTH_APP_CONTEXT_KEY',
        defaultValue: defaultAuthAppContextKey,
      ),
      development: bool.fromEnvironment('ASODYA_DEVELOPMENT'),
    );
  }

  static const String defaultApiBaseUrl = 'https://api.asodya.com';
  static const String defaultTasksAppUrl = 'https://tasks.asodya.com';
  static const String defaultSupportsUrl = 'https://supports.asodya.com';
  static const String defaultProfileUrl = 'https://profile.asodya.com';
  static const String defaultAsodyaHubUrl = 'https://asodya.com';
  static const String defaultAuthAppUrl = 'https://auth.asodya.com';

  /// Public protocol obfuscation key shared across Asodya frontends to encode
  /// non-sensitive `app_context` metadata for `auth.asodya.com`.
  static const String defaultAuthAppContextKey =
      'mEt5jdm9aTbUYnjhQM_tY_CTQL-JvXe0u9VdKEM2KmY=';

  static const String defaultAppSlug = 'tasks';
  static const String defaultAppName = 'Tasks';
  static const String defaultGithubOwner = 'wilsonborba';
  static const String defaultGithubRepo = 'tasks';

  static const String tasksApiPrefix = '/apps/tasks/v1';
  static const String domainLegalPrefix = '/apps/domain/v1/legal';
  static const String exchangePath = '/apps/api/v1/exchange';
  static const String userInfoPath = '/user/info/v1/';
  static const String userProfilePath = '/user/profile/v1/';
  static const String userAvatarPrefix = '/user/avatar/v1';
  static const String logoutPath = '/user/sync/v1/log-out';
  static const String authLoginPath = '/login';
  static const String authSignupPath = '/signup';
  static const String appContextQueryParam = 'app_context';
  static const String versionAssetPath =
      'lib/presentation/frontend/assets/version.json';

  final String apiBaseUrl;
  final String tasksAppUrl;
  final String supportsUrl;
  final String profileUrl;
  final String asodyaHubUrl;
  final String authAppUrl;
  final String authAppContextKey;
  final String appSlug;
  final String appName;
  final String githubOwner;
  final String githubRepo;
  final bool development;

  String get _normalizedApiBase => _trimTrailingSlash(apiBaseUrl);
  String get _normalizedTasksUrl => _trimTrailingSlash(tasksAppUrl);
  String get _normalizedSupportsUrl => _trimTrailingSlash(supportsUrl);
  String get _normalizedHubUrl => _trimTrailingSlash(asodyaHubUrl);
  String get _normalizedAuthUrl => _trimTrailingSlash(authAppUrl);

  /// Builds a gateway [Uri] for an absolute path such as `/user/info/v1/`.
  Uri gatewayUri(String path, {Map<String, String>? queryParameters}) {
    final String normalizedPath = path.startsWith('/') ? path : '/$path';
    final Uri base = Uri.parse('$_normalizedApiBase$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return base;
    }
    return base.replace(queryParameters: queryParameters);
  }

  /// Builds a public `tasks_api` v1 [Uri] under `/apps/tasks/v1`.
  Uri tasksApiUri(String path, {Map<String, String>? queryParameters}) {
    final String normalizedPath = path.startsWith('/') ? path : '/$path';
    return gatewayUri(
      '$tasksApiPrefix$normalizedPath',
      queryParameters: queryParameters,
    );
  }

  /// Builds a public `domain_api` legal [Uri] under `/apps/domain/v1/legal`.
  Uri legalApiUri(String suffix) {
    final String normalizedSuffix = suffix.startsWith('/') ? suffix : '/$suffix';
    return gatewayUri('$domainLegalPrefix$normalizedSuffix');
  }

  /// Builds the canonical shared avatar URL under `/user/avatar/v1/{user_uuid_id}`.
  ///
  /// Never uses `/apps/profile/`.
  Uri avatarUri(String userUuidId) {
    final String trimmed = userUuidId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        userUuidId,
        'userUuidId',
        'User UUID must not be empty.',
      );
    }
    return gatewayUri('$userAvatarPrefix/${Uri.encodeComponent(trimmed)}');
  }

  /// Builds the public attachment download URL for [attachmentId].
  Uri attachmentDownloadUri(String attachmentId) {
    return tasksApiUri('/attachments/${Uri.encodeComponent(attachmentId)}');
  }

  /// Builds the public share URL for a published task on `tasks.asodya.com`.
  Uri publicTaskShareUri(String publicShareId) {
    return Uri.parse(
      '$_normalizedTasksUrl/public/tasks/${Uri.encodeComponent(publicShareId)}',
    );
  }

  /// Builds the Support portal URL pre-filled with `?app=tasks`.
  Uri supportPortalUri() {
    return Uri.parse(_normalizedSupportsUrl).replace(
      queryParameters: <String, String>{'app': appSlug},
    );
  }

  /// Canonical central company and legal links on `asodya.com`.
  Uri get aboutUri => Uri.parse('$_normalizedHubUrl/about');

  /// Direct Support portal contact link pre-filled with `?app=tasks` (ASB.1).
  Uri get contactUri => supportPortalUri();
  Uri get privacyPolicyUri => Uri.parse('$_normalizedHubUrl/privacy-policy');
  Uri get termsOfServiceUri => Uri.parse('$_normalizedHubUrl/terms-of-service');
  Uri get consentUri => Uri.parse('$_normalizedHubUrl/consent');
  Uri get profilePortalUri => Uri.parse(_trimTrailingSlash(profileUrl));
  Uri get apiDocsUri => gatewayUri('/docs');
  Uri get authBaseUri => Uri.parse(_normalizedAuthUrl);
  Uri get authLoginUri => Uri.parse('$_normalizedAuthUrl$authLoginPath');

  /// Canonical public GitHub links for reference and source cloning.
  Uri get githubReleasesApiUri => Uri.parse(
        'https://api.github.com/repos/$githubOwner/$githubRepo/releases?per_page=30',
      );
  Uri get githubReleasesPageUri => Uri.parse(
        'https://github.com/$githubOwner/$githubRepo/releases',
      );
  Uri get githubRepoPageUri => Uri.parse(
        'https://github.com/$githubOwner/$githubRepo',
      );
  Uri get githubCliReleasesPageUri => Uri.parse(
        'https://github.com/$githubOwner/tasks_cli/releases',
      );
  Uri get githubCliRepoPageUri => Uri.parse(
        'https://github.com/$githubOwner/tasks_cli',
      );
  String get cloneCommand =>
      'git clone https://github.com/$githubOwner/$githubRepo.git';
  String get linuxInstallCommand =>
      'curl -fsSL $_normalizedTasksUrl/install.sh | bash';
  String get cliInstallCommand =>
      'curl -fsSL $_normalizedTasksUrl/cli.sh | bash';

  static String _trimTrailingSlash(String raw) {
    String result = raw.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }
}
