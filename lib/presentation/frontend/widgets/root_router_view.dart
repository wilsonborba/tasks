/// Platform-aware entry router enforcing `AS3.NATIVE.01` (Web public portfolio
/// via `AsodyaPublicShell` vs Native onboarding via `AsodyaNativeOnboarding`).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/settings.dart';
import '../../../core/version_info.dart';
import '../../../dal/remote/auth_gateway_client.dart';
import '../../../domain/models/auth_models.dart';
import '../../../domain/services/tasks_state_controller.dart';
import '../handlers/app_router_controller.dart';
import '../handlers/legal_consent_handler.dart';
import '../handlers/preferences_controller.dart';
import '../handlers/tasks_ui_formatters.dart';
import 'onboarding/tasks_native_onboarding_view.dart';
import 'public/tasks_downloads_view.dart';
import 'public/tasks_home_view.dart';
import 'public/tasks_overview_view.dart';
import 'public/tasks_public_share_view.dart';
import 'public/tasks_sync_view.dart';
import 'workspace/tasks_workspace_view.dart';

/// Root presentation screen switching cleanly between Web public routes,
/// Native onboarding + handoff, and the authenticated Workspace.
class TasksRootRouterView extends StatefulWidget {
  const TasksRootRouterView({
    super.key,
    required this.settings,
    required this.versionInfo,
    required this.router,
    required this.preferences,
    required this.authGateway,
    required this.legalCoordinator,
    required this.authController,
    required this.workspacesController,
    required this.tasksController,
    required this.planningController,
    required this.draftsController,
    this.autoCheckSession = true,
    this.initialConsentAccepted = false,
    this.avatarImageProviderOverride,
  });

  final AppSettings settings;
  final AppVersionInfo versionInfo;
  final AppRouterController router;
  final PreferencesController preferences;
  final AuthGatewayClient authGateway;
  final TasksLegalConsentCoordinator legalCoordinator;
  final AuthStateController authController;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final PlanningController planningController;
  final DraftsController draftsController;
  final bool autoCheckSession;
  final bool initialConsentAccepted;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<TasksRootRouterView> createState() => _TasksRootRouterViewState();
}

class _TasksRootRouterViewState extends State<TasksRootRouterView> {
  List<String> _pendingLegalDocs = const <String>[];
  bool _acceptingLegalUpdate = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoCheckSession &&
        widget.router.route.kind != TasksRouteKind.sync &&
        widget.router.route.kind != TasksRouteKind.publicTask) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkSession());
    }
  }

  Future<void> _checkSession() async {
    await widget.authController.checkSession(
      loadLegalConsent: !widget.router.isWeb,
    );
    if (mounted && widget.authController.isSignedIn && !widget.router.isWeb) {
      final List<String> pending =
          await widget.legalCoordinator.syncWithAuthenticatedAccount();
      if (mounted) {
        setState(() => _pendingLegalDocs = pending);
      }
    }
  }

  Future<void> _acceptPendingLegalDocs() async {
    setState(() => _acceptingLegalUpdate = true);
    try {
      for (final String docType in List<String>.from(_pendingLegalDocs)) {
        await widget.authController.acceptLegalDocument(docType);
      }
      final List<String> remaining =
          await widget.legalCoordinator.syncWithAuthenticatedAccount();
      if (mounted) {
        setState(() {
          _pendingLegalDocs = remaining;
          _acceptingLegalUpdate = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _acceptingLegalUpdate = false);
      }
    }
  }

  void _startWebSignIn() {
    final Uri uri = widget.authGateway.buildWebSignInUri();
    widget.router.openExternalUri(uri, newTab: false);
  }

  Future<void> _handleSignOut() async {
    await widget.authController.logout();
    if (mounted && widget.router.isWeb) {
      widget.router.navigateTo('/');
    }
  }

  void _handleOpenExternalUri(Uri uri) {
    widget.router.openExternalUri(uri, newTab: true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.router,
        widget.authController,
      ]),
      builder: (BuildContext context, Widget? _) {
        if (!widget.router.isWeb) {
          return _buildNativeEntry(context);
        }
        return _buildWebRoute(context);
      },
    );
  }

  /// Strict native routing (`!kIsWeb`): ZERO marketing landing page.
  Widget _buildNativeEntry(BuildContext context) {
    if (widget.authController.status == AuthSessionStatus.checking &&
        widget.autoCheckSession) {
      return Scaffold(
        backgroundColor: AsodyaThemeExtension.of(context).colors.canvas,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final AuthSessionUser? user = widget.authController.user;
    if (widget.authController.isSignedIn && user != null) {
      if (_pendingLegalDocs.isNotEmpty) {
        return _buildPendingLegalUpdateGate(context);
      }
      return TasksWorkspaceView(
        settings: widget.settings,
        versionInfo: widget.versionInfo,
        user: user,
        preferences: widget.preferences,
        authController: widget.authController,
        workspacesController: widget.workspacesController,
        tasksController: widget.tasksController,
        planningController: widget.planningController,
        draftsController: widget.draftsController,
        onOpenUri: _handleOpenExternalUri,
        onNavigateRoute: widget.router.navigateTo,
        onSignOut: _handleSignOut,
        avatarImageProviderOverride: widget.avatarImageProviderOverride,
      );
    }

    return TasksNativeEntryView(
      authController: widget.authController,
      authGateway: widget.authGateway,
      legalCoordinator: widget.legalCoordinator,
      platformSlug: widget.router.nativeHandoffPlatformSlug,
      versionInfo: widget.versionInfo,
      initialConsentAccepted: widget.initialConsentAccepted,
      onOpenExternalUri: (Uri uri) =>
          widget.router.openExternalUri(uri, newTab: true),
      onSignedIn: () async {
        final List<String> pending =
            await widget.legalCoordinator.syncWithAuthenticatedAccount();
        if (mounted) {
          setState(() => _pendingLegalDocs = pending);
        }
      },
    );
  }

  Widget _buildPendingLegalUpdateGate(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AsodyaSpacing.xl),
            child: AsodyaCard(
              maxWidth: AsodyaSpacing.formMaxWidth,
              accentEdge: AsodyaAccentEdge.left,
              accentColor: tokens.brandPurple,
              padding: const EdgeInsets.all(AsodyaSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const AsodyaLogo(AsodyaAppId.tasks, size: 36),
                      const SizedBox(width: AsodyaSpacing.md),
                      Expanded(
                        child: Text(
                          'Updated Legal Terms',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: tokens.inkPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  Text(
                    'Review and accept the updated Asodya Privacy Policy and Terms of Service to continue.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: tokens.inkMuted,
                        ),
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  Wrap(
                    spacing: AsodyaSpacing.sm,
                    runSpacing: AsodyaSpacing.sm,
                    children: <Widget>[
                      AsodyaButton(
                        label: 'Privacy Policy',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.ghost,
                        trailing: const AsodyaIcon(
                          AsodyaIcons.externalLink,
                          size: 13,
                        ),
                        onPressed: () => _handleOpenExternalUri(
                          widget.settings.privacyPolicyUri,
                        ),
                      ),
                      AsodyaButton(
                        label: 'Terms of Service',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.ghost,
                        trailing: const AsodyaIcon(
                          AsodyaIcons.externalLink,
                          size: 13,
                        ),
                        onPressed: () => _handleOpenExternalUri(
                          widget.settings.termsOfServiceUri,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.lg),
                  AsodyaButton(
                    label: 'Accept and Continue',
                    loading: _acceptingLegalUpdate,
                    onPressed: _acceptPendingLegalDocs,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Dedicated routed web pages (`kIsWeb`).
  Widget _buildWebRoute(BuildContext context) {
    final TasksRoute route = widget.router.route;
    final AuthSessionUser? user = widget.authController.user;
    final bool signedIn = widget.authController.isSignedIn && user != null;

    if (route.kind == TasksRouteKind.workspace && signedIn) {
      return TasksWorkspaceView(
        settings: widget.settings,
        versionInfo: widget.versionInfo,
        user: user,
        preferences: widget.preferences,
        authController: widget.authController,
        workspacesController: widget.workspacesController,
        tasksController: widget.tasksController,
        planningController: widget.planningController,
        draftsController: widget.draftsController,
        onOpenUri: _handleOpenExternalUri,
        onNavigateRoute: widget.router.navigateTo,
        onSignOut: _handleSignOut,
        avatarImageProviderOverride: widget.avatarImageProviderOverride,
      );
    }

    final Brightness brightness = Theme.of(context).brightness;
    final List<AsodyaPublicSubTab> subTabs =
        route.kind == TasksRouteKind.overview
            ? TasksOverviewView.subTabs
            : const <AsodyaPublicSubTab>[];

    return AsodyaPublicShell(
      app: AsodyaAppId.tasks,
      activeDestination: route.publicNavDestination,
      version: widget.versionInfo.version,
      deployedAt: widget.versionInfo.deployedAt,
      showOverview: true,
      showDownloads: true,
      showAbout: true,
      showContact: true,
      showFooter: true,
      subTabs: subTabs,
      activeSubTabId: route.subTab ?? 'features',
      user: signedIn
          ? toAsodyaUserProfile(
              user,
              avatarUrlOverride: widget.authController.avatarUrl,
            )
          : null,
      apiBaseUrl: widget.settings.apiBaseUrl,
      avatarImageProviderOverride: widget.avatarImageProviderOverride,
      onLogoTap: () => widget.router.navigateTo('/'),
      onNavigateRoute: widget.router.navigateTo,
      onOpenUri: _handleOpenExternalUri,
      onSignIn: _startWebSignIn,
      onSignOut: _handleSignOut,
      onToggleTheme: () => widget.preferences.toggleLightDark(brightness),
      body: _buildPublicBody(context, route, signedIn),
    );
  }

  Widget _buildPublicBody(
    BuildContext context,
    TasksRoute route,
    bool signedIn,
  ) {
    switch (route.kind) {
      case TasksRouteKind.home:
        return TasksHomeView(
          isSignedIn: signedIn,
          onPrimaryCta: () {
            if (signedIn) {
              widget.router.navigateTo('/workspace');
            } else {
              _startWebSignIn();
            }
          },
          onNavigateRoute: widget.router.navigateTo,
        );
      case TasksRouteKind.overview:
        return TasksOverviewView(
          activeSubTab: route.subTab ?? 'features',
          settings: widget.settings,
          isSignedIn: signedIn,
          onPrimaryCta: () {
            if (signedIn) {
              widget.router.navigateTo('/workspace');
            } else {
              _startWebSignIn();
            }
          },
          onOpenUri: _handleOpenExternalUri,
        );
      case TasksRouteKind.downloads:
        return TasksDownloadsView(
          settings: widget.settings,
          authController: widget.authController,
          platformFilter: route.platformFilter,
          onOpenUri: _handleOpenExternalUri,
          onNavigateRoute: widget.router.navigateTo,
        );
      case TasksRouteKind.about:
        return _CentralRedirectCard(
          title: 'About Asodya',
          body: 'Company story and background live centrally on asodya.com/about.',
          buttonLabel: 'Open asodya.com/about',
          targetUri: widget.settings.aboutUri,
          onOpenUri: _handleOpenExternalUri,
        );
      case TasksRouteKind.contact:
        return _CentralRedirectCard(
          title: 'Contact Support',
          body: 'Support requests for Tasks route directly to supports.asodya.com.',
          buttonLabel: 'Open Support Portal',
          targetUri: widget.settings.contactUri,
          onOpenUri: _handleOpenExternalUri,
        );
      case TasksRouteKind.sync:
        return TasksSyncView(
          token: route.syncToken,
          authController: widget.authController,
          onClearTokenFromUrl: widget.router.replaceBrowserUrl,
          onSignedIn: () async {
            await widget.legalCoordinator.syncWithAuthenticatedAccount();
            if (mounted) {
              widget.router.navigateTo('/workspace');
            }
          },
          onRetrySignIn: _startWebSignIn,
          onReturnHome: () => widget.router.navigateTo('/'),
        );
      case TasksRouteKind.publicTask:
        return TasksPublicShareView(
          publicShareToken: route.publicShareToken ?? '',
          settings: widget.settings,
          tasksController: widget.tasksController,
          onReturnHome: () => widget.router.navigateTo('/'),
          onSignIn: _startWebSignIn,
        );
      case TasksRouteKind.workspace:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
          child: AsodyaEmptyState(
            state: AsodyaVisualState.security,
            title: 'Sign in to open your workspace',
            body:
                'Sign in with your Asodya account to access your workspaces, tasks, goals, and AI drafts.',
            primaryActionLabel: 'Sign In',
            onPrimaryAction: _startWebSignIn,
            secondaryActionLabel: 'Back to Home',
            onSecondaryAction: () => widget.router.navigateTo('/'),
          ),
        );
    }
  }
}

class _CentralRedirectCard extends StatefulWidget {
  const _CentralRedirectCard({
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.targetUri,
    required this.onOpenUri,
  });

  final String title;
  final String body;
  final String buttonLabel;
  final Uri targetUri;
  final ValueChanged<Uri> onOpenUri;

  @override
  State<_CentralRedirectCard> createState() => _CentralRedirectCardState();
}

class _CentralRedirectCardState extends State<_CentralRedirectCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onOpenUri(widget.targetUri);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
      child: AsodyaEmptyState(
        state: AsodyaVisualState.welcome,
        title: widget.title,
        body: widget.body,
        primaryActionLabel: widget.buttonLabel,
        onPrimaryAction: () => widget.onOpenUri(widget.targetUri),
      ),
    );
  }
}
