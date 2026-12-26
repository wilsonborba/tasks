/// Minimal Asodya v3 themed bootstrap shell stub wired for Issue #2 UI handoff.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/preferences_controller.dart';
import '../../../core/settings.dart';
import '../../../core/version_info.dart';

/// Bootstrap shell confirming theme integration, locked Tasks logo, and Rule 29
/// single-line version display while Issue #2 builds the full application UI.
class TasksBootstrapShell extends StatelessWidget {
  const TasksBootstrapShell({
    super.key,
    required this.settings,
    required this.preferences,
    this.versionInfo,
  });

  final AppSettings settings;
  final PreferencesController preferences;
  final AppVersionInfo? versionInfo;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: ext.colors.canvas,
      appBar: AppBar(
        backgroundColor: ext.colors.surfaceL1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ext.colors.border),
        ),
        titleSpacing: AsodyaSpacing.lg,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const AsodyaLogo(AsodyaAppId.tasks, size: 28),
            const SizedBox(width: AsodyaSpacing.sm),
            Text(
              settings.appName,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: ext.colors.inkPrimary,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AsodyaSpacing.md),
            child: AsodyaButton(
              label: isDark ? 'Light theme' : 'Dark theme',
              variant: AsodyaButtonVariant.secondary,
              size: AsodyaButtonSize.small,
              onPressed: () => preferences.toggleLightDark(theme.brightness),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(AsodyaSpacing.xl),
              child: AsodyaCard(
                accentEdge: AsodyaAccentEdge.left,
                accentColor: ext.colors.brandPurple,
                padding: const EdgeInsets.all(AsodyaSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const AsodyaLogo(AsodyaAppId.tasks, size: 48),
                        const SizedBox(width: AsodyaSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                settings.appName,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: ext.colors.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AsodyaSpacing.xs),
                              Text(
                                'Core, DAL, and Domain layers initialized.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: ext.colors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AsodyaSpacing.lg),
                    Wrap(
                      spacing: AsodyaSpacing.sm,
                      runSpacing: AsodyaSpacing.sm,
                      children: const <Widget>[
                        AsodyaBadge(
                          label: 'tasks_api v1',
                          tone: AsodyaSemanticTone.info,
                        ),
                        AsodyaBadge(
                          label: 'Wildcard SSO',
                          tone: AsodyaSemanticTone.success,
                        ),
                        AsodyaBadge(
                          label: 'Option 2 Envelope',
                          tone: AsodyaSemanticTone.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: AsodyaSpacing.lg),
                    Divider(color: ext.colors.border),
                    const SizedBox(height: AsodyaSpacing.md),
                    if (versionInfo != null)
                      AsodyaVersionLabel(
                        version: versionInfo!.version,
                        deployedAt: versionInfo!.deployedAt,
                      )
                    else
                      Text(
                        settings.tasksAppUrl,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ext.colors.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
