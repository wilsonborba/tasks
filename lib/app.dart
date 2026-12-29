/// Composition root wiring Core, DAL, Domain, and Asodya v3 multi-platform
/// presentation layer.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;

import 'core/logs.dart';
import 'core/preferences.dart';
import 'core/settings.dart';
import 'core/version_info.dart';
import 'dal/local/platform_bridge.dart';
import 'dal/local/preferences_adapter.dart';
import 'dal/local/secure_session_storage.dart';
import 'dal/remote/auth_gateway_client.dart';
import 'dal/remote/http_transport.dart';
import 'dal/remote/legal_consent_client.dart';
import 'dal/remote/release_downloads_client.dart';
import 'dal/remote/tasks_api_client.dart';
import 'dal/remote/version_loader.dart';
import 'domain/repositories/tasks_repository.dart';
import 'domain/services/tasks_state_controller.dart';
import 'presentation/frontend/handlers/app_router_controller.dart';
import 'presentation/frontend/handlers/legal_consent_handler.dart';
import 'presentation/frontend/handlers/preferences_controller.dart';
import 'presentation/frontend/handlers/tasks_ui_formatters.dart';
import 'presentation/frontend/widgets/root_router_view.dart';

/// Dependency container assembling all core, DAL, and domain services.
class TasksAppContainer {
  TasksAppContainer({
    required this.settings,
    required this.logger,
    required this.preferences,
    required this.platformBridge,
    required this.transport,
    required this.tasksApi,
    required this.authGateway,
    required this.legalConsent,
    required this.legalConsentService,
    required this.legalCoordinator,
    required this.releaseDownloads,
    required this.authRepository,
    required this.workspacesRepository,
    required this.tasksRepository,
    required this.planningRepository,
    required this.draftsRepository,
    required this.authController,
    required this.workspacesController,
    required this.tasksController,
    required this.planningController,
    required this.draftsController,
    required this.versionLoader,
  });

  factory TasksAppContainer.create({
    AppSettings? settings,
    LocalPreferencesStore? preferencesStore,
    SecureSessionStorage? secureStorage,
    PlatformBridge? platformBridge,
    http.Client? httpClient,
    GatewayHttpTransport? transport,
    AuthRepository? authRepositoryOverride,
    WorkspacesRepository? workspacesRepositoryOverride,
    TasksRepository? tasksRepositoryOverride,
    PlanningRepository? planningRepositoryOverride,
    DraftsRepository? draftsRepositoryOverride,
  }) {
    final AppSettings resolvedSettings = settings ?? AppSettings.fromEnvironment();
    final AppLogger logger = AppLogger(
      development: resolvedSettings.development,
      appSlug: resolvedSettings.appSlug,
    );
    final LocalPreferencesStore resolvedPrefsStore =
        preferencesStore ?? SharedPreferencesStore();
    final PreferencesController preferences = PreferencesController(
      store: resolvedPrefsStore,
    );
    final PlatformBridge resolvedBridge =
        platformBridge ?? const DefaultPlatformBridge();
    final NativeSessionHolder sessionHolder = NativeSessionHolder();
    final GatewayHttpTransport httpTransport = transport ??
        GatewayHttpTransport(
          client: httpClient,
          logger: logger,
          nativeSessionReader: () => sessionHolder.current,
        );
    final TasksApiClient tasksApi = TasksApiClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );
    final AuthGatewayClient authGateway = AuthGatewayClient(
      settings: resolvedSettings,
      transport: httpTransport,
      secureStorage: secureStorage ?? const OsSecureSessionStorage(),
      sessionHolder: sessionHolder,
    );
    final LegalConsentClient legalConsent = LegalConsentClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );
    final ReleaseDownloadsClient releaseDownloads = ReleaseDownloadsClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );

    final AuthRepository authRepository = authRepositoryOverride ??
        RemoteAuthRepository(
          authClient: authGateway,
          legalClient: legalConsent,
          downloadsClient: releaseDownloads,
        );
    final WorkspacesRepository workspacesRepository =
        workspacesRepositoryOverride ?? RemoteWorkspacesRepository(tasksApi);
    final TasksRepository tasksRepository =
        tasksRepositoryOverride ?? RemoteTasksRepository(tasksApi);
    final PlanningRepository planningRepository =
        planningRepositoryOverride ?? RemotePlanningRepository(tasksApi);
    final DraftsRepository draftsRepository =
        draftsRepositoryOverride ?? RemoteDraftsRepository(tasksApi);

    final AuthStateController authController =
        AuthStateController(repository: authRepository);
    final LegalConsentAdapter legalAdapter = LegalConsentAdapter(
      store: PreferencesLegalKeyValueStore(resolvedPrefsStore),
      httpClient: httpTransport.rawClient,
      apiBaseUrl: resolvedSettings.apiBaseUrl,
      csrfTokenProvider: () async => httpTransport.readCsrfToken(),
    );
    final LegalConsentService legalConsentService = LegalConsentService(
      adapter: legalAdapter,
    );
    final TasksLegalConsentCoordinator legalCoordinator =
        TasksLegalConsentCoordinator(
      adapter: legalAdapter,
      service: legalConsentService,
      authController: authController,
    );

    return TasksAppContainer(
      settings: resolvedSettings,
      logger: logger,
      preferences: preferences,
      platformBridge: resolvedBridge,
      transport: httpTransport,
      tasksApi: tasksApi,
      authGateway: authGateway,
      legalConsent: legalConsent,
      legalConsentService: legalConsentService,
      legalCoordinator: legalCoordinator,
      releaseDownloads: releaseDownloads,
      authRepository: authRepository,
      workspacesRepository: workspacesRepository,
      tasksRepository: tasksRepository,
      planningRepository: planningRepository,
      draftsRepository: draftsRepository,
      authController: authController,
      workspacesController: WorkspacesController(
        repository: workspacesRepository,
      ),
      tasksController: TasksController(repository: tasksRepository),
      planningController: PlanningController(repository: planningRepository),
      draftsController: DraftsController(repository: draftsRepository),
      versionLoader: VersionLoader(client: httpTransport.rawClient),
    );
  }

  final AppSettings settings;
  final AppLogger logger;
  final PreferencesController preferences;
  final PlatformBridge platformBridge;
  final GatewayHttpTransport transport;
  final TasksApiClient tasksApi;
  final AuthGatewayClient authGateway;
  final LegalConsentClient legalConsent;
  final LegalConsentService legalConsentService;
  final TasksLegalConsentCoordinator legalCoordinator;
  final ReleaseDownloadsClient releaseDownloads;
  final AuthRepository authRepository;
  final WorkspacesRepository workspacesRepository;
  final TasksRepository tasksRepository;
  final PlanningRepository planningRepository;
  final DraftsRepository draftsRepository;
  final AuthStateController authController;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final PlanningController planningController;
  final DraftsController draftsController;
  final VersionLoader versionLoader;

  void dispose() {
    authController.dispose();
    workspacesController.dispose();
    tasksController.dispose();
    planningController.dispose();
    draftsController.dispose();
    preferences.dispose();
    transport.close();
  }
}

/// Root Flutter widget wiring `MaterialApp` to canonical `AsodyaTheme` (light
/// and dark, zero Orange brand color) and platform-aware entry routing.
class TasksApp extends StatefulWidget {
  const TasksApp({
    super.key,
    required this.container,
    this.initialVersionInfo,
    this.home,
    this.isWebOverride,
    this.platformOverride,
    this.initialRoute,
    this.onOpenExternalUri,
    this.replaceBrowserUrl,
    this.autoCheckSession = true,
    this.initialConsentAccepted = false,
    this.avatarImageProviderOverride,
    this.desktopUpdater,
  });

  final TasksAppContainer container;
  final AppVersionInfo? initialVersionInfo;
  final Widget? home;
  final bool? isWebOverride;
  final TargetPlatform? platformOverride;
  final String? initialRoute;
  final Future<bool> Function(Uri uri)? onOpenExternalUri;
  final void Function(String path)? replaceBrowserUrl;
  final bool autoCheckSession;
  final bool initialConsentAccepted;
  final ImageProvider? avatarImageProviderOverride;
  final AsodyaDesktopUpdater? desktopUpdater;

  @override
  State<TasksApp> createState() => _TasksAppState();
}

class _TasksAppState extends State<TasksApp> {
  late final ValueNotifier<AppRouterController> _routerNotifier;
  late final ValueNotifier<AppVersionInfo> _versionNotifier;

  AppRouterController get _router => _routerNotifier.value;

  @override
  void initState() {
    super.initState();
    _versionNotifier = ValueNotifier<AppVersionInfo>(
      widget.initialVersionInfo ?? fallbackAppVersionInfo,
    );
    _routerNotifier = ValueNotifier<AppRouterController>(_createRouter());
    widget.container.preferences.load();
    if (widget.initialVersionInfo == null) {
      _loadVersion();
    }
  }

  @override
  void didUpdateWidget(covariant TasksApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialVersionInfo != null &&
        widget.initialVersionInfo != oldWidget.initialVersionInfo) {
      _versionNotifier.value = widget.initialVersionInfo!;
    }
    if (oldWidget.container != widget.container ||
        oldWidget.initialRoute != widget.initialRoute ||
        oldWidget.isWebOverride != widget.isWebOverride ||
        oldWidget.platformOverride != widget.platformOverride) {
      final AppRouterController previous = _router;
      _routerNotifier.value = _createRouter();
      previous.dispose();
    }
  }

  AppRouterController _createRouter() {
    return AppRouterController(
      settings: widget.container.settings,
      platformBridge: widget.container.platformBridge,
      isWeb: widget.isWebOverride ?? kIsWeb,
      targetPlatform: widget.platformOverride ?? defaultTargetPlatform,
      initialPath: widget.initialRoute,
      externalUriHandler: widget.onOpenExternalUri,
      browserPathReplacer: widget.replaceBrowserUrl,
    );
  }

  @override
  void dispose() {
    _routerNotifier.value.dispose();
    _routerNotifier.dispose();
    _versionNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadVersion() async {
    try {
      final AppVersionInfo loaded = await widget.container.versionLoader.load();
      if (mounted) {
        _versionNotifier.value = loaded;
      }
    } catch (_) {
      // Fall back cleanly to bundled metadata in isolated test environments.
    }
  }

  Widget _buildEntry(BuildContext context, PreferencesController prefs) {
    if (widget.home != null) {
      return widget.home!;
    }
    return ValueListenableBuilder<AppRouterController>(
      valueListenable: _routerNotifier,
      builder: (BuildContext context, AppRouterController router, Widget? _) {
        return ValueListenableBuilder<AppVersionInfo>(
          valueListenable: _versionNotifier,
          builder: (
            BuildContext context,
            AppVersionInfo resolvedVersion,
            Widget? _,
          ) {
            return TasksRootRouterView(
              settings: widget.container.settings,
              versionInfo: resolvedVersion,
              router: router,
              preferences: prefs,
              authGateway: widget.container.authGateway,
              legalCoordinator: widget.container.legalCoordinator,
              authController: widget.container.authController,
              workspacesController: widget.container.workspacesController,
              tasksController: widget.container.tasksController,
              planningController: widget.container.planningController,
              draftsController: widget.container.draftsController,
              autoCheckSession: widget.autoCheckSession,
              initialConsentAccepted: widget.initialConsentAccepted,
              avatarImageProviderOverride: widget.avatarImageProviderOverride,
              desktopUpdater: widget.desktopUpdater,
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.container.preferences,
      builder: (BuildContext context, Widget? child) {
        final PreferencesController prefs = widget.container.preferences;
        return MaterialApp(
          restorationScopeId: 'asodya_tasks',
          title: widget.container.settings.appName,
          debugShowCheckedModeBanner: false,
          theme: AsodyaTheme.light(minimal3dMode: prefs.minimal3dMode),
          darkTheme: AsodyaTheme.dark(minimal3dMode: prefs.minimal3dMode),
          themeMode: prefs.themeMode,
          locale: prefs.locale,
          supportedLocales: PreferencesController.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          onGenerateRoute: (RouteSettings _) => MaterialPageRoute<void>(
            builder: (BuildContext context) => _buildEntry(context, prefs),
          ),
          onUnknownRoute: (RouteSettings _) => MaterialPageRoute<void>(
            builder: (BuildContext context) => _buildEntry(context, prefs),
          ),
        );
      },
    );
  }
}
