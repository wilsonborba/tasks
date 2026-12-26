/// Web `/sync?auth_exchange_token=...` handler that exchanges the one-time
/// token and ALWAYS clears it from the browser URL in a `finally` block.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/services/tasks_state_controller.dart';

/// Completes wildcard `.asodya.com` web SSO return on `/sync`.
class TasksSyncView extends StatefulWidget {
  const TasksSyncView({
    super.key,
    required this.token,
    required this.authController,
    required this.onClearTokenFromUrl,
    required this.onSignedIn,
    required this.onRetrySignIn,
    required this.onReturnHome,
  });

  final String? token;
  final AuthStateController authController;
  final void Function(String targetPath) onClearTokenFromUrl;
  final VoidCallback onSignedIn;
  final VoidCallback onRetrySignIn;
  final VoidCallback onReturnHome;

  @override
  State<TasksSyncView> createState() => _TasksSyncViewState();
}

class _TasksSyncViewState extends State<TasksSyncView> {
  bool _exchanging = true;
  String? _failureMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runExchange());
  }

  Future<void> _runExchange() async {
    final String? token = widget.token?.trim();
    bool ok = false;
    try {
      if (token == null || token.isEmpty) {
        _failureMessage = 'Sign-in exchange token is missing.';
        return;
      }
      ok = await widget.authController.exchangeWebToken(token);
      if (!ok) {
        _failureMessage = widget.authController.errorMessage ??
            'Sign-in exchange failed. Start sign-in again.';
      }
    } catch (_) {
      _failureMessage = 'Could not complete sign-in exchange.';
    } finally {
      widget.onClearTokenFromUrl(ok ? '/workspace' : '/sync');
      if (mounted) {
        setState(() => _exchanging = false);
      }
    }

    if (ok && mounted) {
      widget.onSignedIn();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_exchanging) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxxl),
        child: AsodyaEmptyState(
          state: AsodyaVisualState.loading,
          title: 'Completing sign-in',
          body: 'Verifying your Asodya session and preparing your workspace.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
      child: AsodyaEmptyState(
        state: AsodyaVisualState.error,
        title: 'Sign-in did not complete',
        body: _failureMessage ?? 'Start sign-in again to open your workspace.',
        primaryActionLabel: 'Try Sign In Again',
        onPrimaryAction: widget.onRetrySignIn,
        secondaryActionLabel: 'Back to Home',
        onSecondaryAction: widget.onReturnHome,
      ),
    );
  }
}
