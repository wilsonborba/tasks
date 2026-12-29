/// Native-only onboarding and Fernet `app_context` handoff sign-in flow
/// (`AS3.NATIVE.01`, Rule 26).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/version_info.dart';
import '../../../../dal/remote/auth_gateway_client.dart';
import '../../../../domain/models/auth_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../handlers/legal_consent_handler.dart';

/// Native entry view shown on Android, iOS, Tablet, Linux, and macOS.
///
/// Renders zero marketing landing page: starts with [AsodyaNativeOnboarding]
/// (locked `Tasks` logo + 3 concise value steps + mandatory non-skippable
/// Privacy Policy and Terms acceptance) and transitions directly into the
/// native browser handoff sign-in screen.
class TasksNativeEntryView extends StatefulWidget {
  const TasksNativeEntryView({
    super.key,
    required this.authController,
    required this.authGateway,
    required this.legalCoordinator,
    required this.platformSlug,
    required this.versionInfo,
    required this.onOpenExternalUri,
    required this.onSignedIn,
    this.initialConsentAccepted = false,
  });

  static const Key nativeSignInButtonKey =
      ValueKey<String>('tasks_native_sign_in_button');
  static const Key nativeSignUpButtonKey =
      ValueKey<String>('tasks_native_sign_up_button');
  static const Key nativeCompleteHandoffKey =
      ValueKey<String>('tasks_native_complete_handoff_button');
  static const Key nativeMatchCodeKey =
      ValueKey<String>('tasks_native_match_code');

  final AuthStateController authController;
  final AuthGatewayClient authGateway;
  final TasksLegalConsentCoordinator legalCoordinator;
  final String platformSlug;
  final AppVersionInfo versionInfo;
  final Future<bool> Function(Uri uri) onOpenExternalUri;
  final VoidCallback onSignedIn;
  final bool initialConsentAccepted;

  @override
  State<TasksNativeEntryView> createState() => _TasksNativeEntryViewState();
}

class _TasksNativeEntryViewState extends State<TasksNativeEntryView>
    with WidgetsBindingObserver {
  late bool _consentAccepted = widget.initialConsentAccepted;
  bool _checkingConsent = true;
  String? _handoffMessage;

  static const List<AsodyaOnboardingStep> _tasksSteps = <AsodyaOnboardingStep>[
    AsodyaOnboardingStep(
      badgeLabel: 'Step 1 of 3',
      title: 'Capture daily work in seconds',
      description:
          'Plan Today, This Week, This Month, Semester, and Year horizons in one calm view.',
      visualState: AsodyaVisualState.welcome,
      icon: AsodyaIcons.checkCircle,
    ),
    AsodyaOnboardingStep(
      badgeLabel: 'Step 2 of 3',
      title: 'Scale to projects, roles, and goals',
      description:
          'Switch cleanly between simple lists, Kanban boards, custom recurrences, and Life Roles.',
      visualState: AsodyaVisualState.documents,
      icon: AsodyaIcons.kanban,
    ),
    AsodyaOnboardingStep(
      badgeLabel: 'Step 3 of 3',
      title: 'Sync privately across every device',
      description:
          'Sign in through your Asodya account with OS secure storage and private-by-default tasks.',
      visualState: AsodyaVisualState.security,
      icon: AsodyaIcons.shield,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLocalConsent();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restorePendingOnResume();
    }
  }

  Future<void> _restorePendingOnResume() async {
    final PendingNativeHandoff? pending =
        await widget.authController.restorePendingNativeHandoff();
    if (!mounted || pending == null) {
      return;
    }
    if (!_consentAccepted) {
      setState(() {
        _consentAccepted = true;
        _checkingConsent = false;
      });
    }
  }

  Future<void> _loadLocalConsent() async {
    final PendingNativeHandoff? restored =
        await widget.authController.restorePendingNativeHandoff();
    if (restored != null) {
      if (mounted) {
        setState(() {
          _consentAccepted = true;
          _checkingConsent = false;
          _handoffMessage ??=
              'Confirm the match code in your browser, then select Complete Sign-In.';
        });
      }
      return;
    }
    if (_consentAccepted) {
      if (mounted) {
        setState(() => _checkingConsent = false);
      }
      return;
    }
    final bool accepted = await widget.legalCoordinator.hasLocalAcceptance();
    if (mounted) {
      setState(() {
        _consentAccepted = accepted;
        _checkingConsent = false;
      });
    }
  }

  Future<void> _startBrowserSignIn({
    bool signUp = false,
    bool forceNew = false,
  }) async {
    final PendingNativeHandoff handoff = widget.authController
        .startNativeHandoff(signUp: signUp, forceNew: forceNew);
    await widget.authGateway.persistPendingHandoff(handoff, signUp: signUp);
    final Uri uri = widget.authGateway.buildNativeSignInUri(
      handoff,
      platform: widget.platformSlug,
      signUp: signUp,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _handoffMessage =
          'Confirm the match code in your browser, then select Complete Sign-In.';
    });
    final bool opened = await widget.onOpenExternalUri(uri);
    if (!mounted) {
      return;
    }
    if (!opened) {
      setState(() {
        _handoffMessage =
            'Could not open the system browser. Open a browser and try again.';
      });
    }
  }

  Future<void> _cancelPendingHandoff() async {
    await widget.authController.cancelPendingNativeHandoff();
    if (mounted) {
      setState(() {
        _handoffMessage = null;
      });
    }
  }

  Future<void> _completeHandoff() async {
    final NativeHandoffResult result =
        await widget.authController.finishNativeHandoff();
    if (!mounted) {
      return;
    }
    if (result.status == NativeHandoffStatus.success &&
        widget.authController.isSignedIn) {
      await widget.legalCoordinator.syncWithAuthenticatedAccount();
      widget.onSignedIn();
      return;
    }
    setState(() {
      _handoffMessage = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingConsent) {
      return Scaffold(
        backgroundColor: AsodyaThemeExtension.of(context).colors.canvas,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!_consentAccepted) {
      return AsodyaNativeOnboarding(
        app: AsodyaAppId.tasks,
        steps: _tasksSteps,
        legalConsentService: widget.legalCoordinator.service,
        version: widget.versionInfo.version,
        deployedAt: widget.versionInfo.deployedAt,
        onOpenLegalUri: (Uri uri) {
          widget.onOpenExternalUri(uri);
        },
        onConsentAccepted: (_) {
          if (mounted) {
            setState(() => _consentAccepted = true);
          }
        },
        onContinue: () {
          if (mounted) {
            setState(() => _consentAccepted = true);
          }
        },
      );
    }

    return _buildNativeSignInScreen(context);
  }

  Widget _buildNativeSignInScreen(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool minimal3d = AsodyaTheme.isMinimal3dMode(context);

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.authController,
          builder: (BuildContext context, Widget? _) {
            final PendingNativeHandoff? pending =
                widget.authController.pendingHandoff;
            final bool busy = widget.authController.isBusy;

            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool showMarginAvatar = !minimal3d &&
                    constraints.maxWidth >= AsodyaSpacing.desktopMinWidth;

                final Widget card = AsodyaCard(
                  maxWidth: AsodyaSpacing.formMaxWidth,
                  padding: const EdgeInsets.all(AsodyaSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const AsodyaLogo(AsodyaAppId.tasks, size: 40),
                          const SizedBox(width: AsodyaSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Tasks',
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: tokens.inkPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Sign in with your Asodya account',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AsodyaSpacing.lg),
                      Text(
                        'Continue in your system browser to sign in safely. '
                        'Your session is stored in OS secure storage.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.lg),
                      if (pending != null) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(AsodyaSpacing.md),
                          decoration: BoxDecoration(
                            color: tokens.surfaceL2,
                            borderRadius: AsodyaRadius.cardBorder,
                            border: Border.all(color: tokens.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Verification Match Code',
                                style: textTheme.labelMedium?.copyWith(
                                  color: tokens.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AsodyaSpacing.xs),
                              Text(
                                pending.matchCode,
                                key: TasksNativeEntryView.nativeMatchCodeKey,
                                style: AsodyaTypography.monoStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.brandCyan,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AsodyaSpacing.md),
                        AsodyaButton(
                          key: TasksNativeEntryView.nativeCompleteHandoffKey,
                          label: 'Complete Sign-In',
                          loading: busy,
                          expand: true,
                          variant: AsodyaButtonVariant.limeConfirm,
                          leading:
                              const AsodyaIcon(AsodyaIcons.checkCircle, size: 16),
                          onPressed: _completeHandoff,
                        ),
                        const SizedBox(height: AsodyaSpacing.sm),
                      ],
                      Wrap(
                        spacing: AsodyaSpacing.sm,
                        runSpacing: AsodyaSpacing.sm,
                        children: <Widget>[
                          AsodyaButton(
                            key: TasksNativeEntryView.nativeSignInButtonKey,
                            label: pending == null
                                ? 'Sign In with Browser'
                                : 'Open Browser Again',
                            loading: busy && pending == null,
                            leading:
                                const AsodyaIcon(AsodyaIcons.login, size: 16),
                            onPressed: () => _startBrowserSignIn(
                              signUp: pending != null &&
                                  widget.authController.pendingHandoffSignUp,
                            ),
                          ),
                          if (pending != null)
                            AsodyaButton(
                              label: 'Start Over',
                              variant: AsodyaButtonVariant.ghost,
                              onPressed: busy ? null : _cancelPendingHandoff,
                            )
                          else
                            AsodyaButton(
                              key: TasksNativeEntryView.nativeSignUpButtonKey,
                              label: 'Create Account',
                              variant: AsodyaButtonVariant.secondary,
                              leading: const AsodyaIcon(
                                AsodyaIcons.userAdd,
                                size: 16,
                              ),
                              onPressed: () => _startBrowserSignIn(
                                signUp: true,
                                forceNew: true,
                              ),
                            ),
                        ],
                      ),
                      if (_handoffMessage != null ||
                          widget.authController.errorMessage != null) ...<Widget>[
                        const SizedBox(height: AsodyaSpacing.md),
                        AsodyaBadge(
                          label: _handoffMessage ??
                              widget.authController.errorMessage!,
                          tone: widget.authController.errorMessage != null
                              ? AsodyaBadgeTone.warning
                              : AsodyaBadgeTone.info,
                          accentEdge: widget.authController.errorMessage != null
                              ? AsodyaAccentEdge.left
                              : null,
                        ),
                      ],
                      const SizedBox(height: AsodyaSpacing.lg),
                      Divider(height: 1, color: tokens.border),
                      const SizedBox(height: AsodyaSpacing.md),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: AsodyaVersionLabel(
                              version: widget.versionInfo.version,
                              deployedAt: widget.versionInfo.deployedAt,
                            ),
                          ),
                          const SizedBox(width: AsodyaSpacing.sm),
                          AsodyaButton(
                            label: 'Review Steps',
                            size: AsodyaButtonSize.small,
                            variant: AsodyaButtonVariant.ghost,
                            onPressed: () =>
                                setState(() => _consentAccepted = false),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AsodyaSpacing.xl),
                    child: showMarginAvatar
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              card,
                              const SizedBox(width: AsodyaSpacing.xxl),
                              const AsodyaFloatingAvatar.forState(
                                state: AsodyaVisualState.security,
                                castMember: AsodyaCastMember.robot,
                                height: 224,
                              ),
                            ],
                          )
                        : card,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
