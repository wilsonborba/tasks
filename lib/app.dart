/// Composition root wiring Core, DAL, Domain, and Asodya v3 themed MaterialApp.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import 'core/logs.dart';
import 'core/preferences.dart';
import 'core/settings.dart';
import 'core/version_info.dart';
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
import 'presentation/frontend/handlers/preferences_controller.dart';
import 'presentation/frontend/widgets/bootstrap_shell.dart';

/// Dependency container assembling all core, DAL, and domain services.
class TasksAppContainer {
  TasksAppContainer({
    required this.settings,
    required this.logger,
    required this.preferences,
    required this.transport,
    required this.tasksApi,
    required this.authGateway,
    required this.legalConsent,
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
    GatewayHttpTransport? transport,
  }) {
    final AppSettings resolvedSettings = settings ?? AppSettings.fromEnvironment();
    final AppLogger logger = AppLogger(
      development: resolvedSettings.development,
      appSlug: resolvedSettings.appSlug,
    );
    final PreferencesController preferences = PreferencesController(
      store: preferencesStore ?? SharedPreferencesStore(),
    );
    final GatewayHttpTransport httpTransport =
        transport ?? GatewayHttpTransport(logger: logger);
    final TasksApiClient tasksApi = TasksApiClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );
    final AuthGatewayClient authGateway = AuthGatewayClient(
      settings: resolvedSettings,
      transport: httpTransport,
      secureStorage: secureStorage ?? const OsSecureSessionStorage(),
    );
    final LegalConsentClient legalConsent = LegalConsentClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );
    final ReleaseDownloadsClient releaseDownloads = ReleaseDownloadsClient(
      settings: resolvedSettings,
      transport: httpTransport,
    );

    final AuthRepository authRepository = RemoteAuthRepository(
      authClient: authGateway,
      legalClient: legalConsent,
      downloadsClient: releaseDownloads,
    );
    final WorkspacesRepository workspacesRepository =
        RemoteWorkspacesRepository(tasksApi);
    final TasksRepository tasksRepository = RemoteTasksRepository(tasksApi);
    final PlanningRepository planningRepository =
        RemotePlanningRepository(tasksApi);
    final DraftsRepository draftsRepository = RemoteDraftsRepository(tasksApi);

    return TasksAppContainer(
      settings: resolvedSettings,
      logger: logger,
      preferences: preferences,
      transport: httpTransport,
      tasksApi: tasksApi,
      authGateway: authGateway,
      legalConsent: legalConsent,
      releaseDownloads: releaseDownloads,
      authRepository: authRepository,
      workspacesRepository: workspacesRepository,
      tasksRepository: tasksRepository,
      planningRepository: planningRepository,
      draftsRepository: draftsRepository,
      authController: AuthStateController(repository: authRepository),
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
  final GatewayHttpTransport transport;
  final TasksApiClient tasksApi;
  final AuthGatewayClient authGateway;
  final LegalConsentClient legalConsent;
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
/// and dark, zero Orange brand color).
class TasksApp extends StatefulWidget {
  const TasksApp({
    super.key,
    required this.container,
    this.initialVersionInfo,
    this.home,
  });

  final TasksAppContainer container;
  final AppVersionInfo? initialVersionInfo;
  final Widget? home;

  @override
  State<TasksApp> createState() => _TasksAppState();
}

class _TasksAppState extends State<TasksApp> {
  AppVersionInfo? _versionInfo;

  @override
  void initState() {
    super.initState();
    _versionInfo = widget.initialVersionInfo;
    widget.container.preferences.load();
    if (_versionInfo == null) {
      _loadVersion();
    }
  }

  Future<void> _loadVersion() async {
    try {
      final AppVersionInfo loaded = await widget.container.versionLoader.load();
      if (mounted) {
        setState(() {
          _versionInfo = loaded;
        });
      }
    } catch (_) {
      // Keep running when version metadata cannot be loaded in isolated tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.container.preferences,
      builder: (BuildContext context, Widget? child) {
        final PreferencesController prefs = widget.container.preferences;
        return MaterialApp(
          title: widget.container.settings.appName,
          debugShowCheckedModeBanner: false,
          theme: AsodyaTheme.light(minimal3dMode: prefs.minimal3dMode),
          darkTheme: AsodyaTheme.dark(minimal3dMode: prefs.minimal3dMode),
          themeMode: prefs.themeMode,
          locale: prefs.locale,
          supportedLocales: PreferencesController.supportedLocales,
          home: widget.home ??
              TasksBootstrapShell(
                settings: widget.container.settings,
                preferences: prefs,
                versionInfo: _versionInfo,
              ),
        );
      },
    );
  }
}
