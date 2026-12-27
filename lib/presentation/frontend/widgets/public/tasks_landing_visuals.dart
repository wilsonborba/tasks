/// Rich visual showcase components for the `tasks.asodya.com` public landing
/// page and overview storytelling (`AS3.RULE.01`, `AS3.RULE.02`, `AS3.3D.FINAL`).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

/// Sculptural Cyberpunk 3D icon badge paired to the active theme brightness.
class TasksCyber3dIcon extends StatelessWidget {
  const TasksCyber3dIcon(
    this.iconId, {
    super.key,
    this.size = 40.0,
    this.semanticLabel,
  });

  final AsodyaCyber3dIconId iconId;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final AsodyaCyber3dAssetRef ref = AsodyaCyber3dCatalog.resolveIconById(
      iconId,
      brightness: Theme.of(context).brightness,
    );
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        ref.assetPath,
        package: ref.packageName,
        fit: BoxFit.contain,
        semanticLabel: semanticLabel ?? ref.semanticLabel,
        excludeFromSemantics: semanticLabel == null,
      ),
    );
  }
}

/// Hero visual pairing a realistic Tasks workspace preview card with a
/// transparent floating 3D character on tablet/desktop viewports (`>= 600px`,
/// hidden in minimal 3D mode or on compact mobile `< 600px` per `C3D5_asodya`).
class HeroWorkspaceShowcaseVisual extends StatelessWidget {
  const HeroWorkspaceShowcaseVisual({
    super.key,
    required this.showFloatingCast,
  });

  final bool showFloatingCast;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Widget previewCard = AsodyaCard(
      maxWidth: 520,
      accentEdge: AsodyaAccentEdge.top,
      accentColor: tokens.brandPurple,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AsodyaLogo(AsodyaAppId.tasks, size: 18),
              const SizedBox(width: AsodyaSpacing.xs),
              Expanded(
                child: Text(
                  'Today Horizon',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const AsodyaBadge(
                label: 'Synced',
                tone: AsodyaBadgeTone.success,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: const <Widget>[
              AsodyaBadge(
                label: 'Today',
                tone: AsodyaBadgeTone.info,
                accentEdge: AsodyaAccentEdge.bottom,
              ),
              AsodyaBadge(label: 'Week', tone: AsodyaBadgeTone.neutral),
              AsodyaBadge(label: 'Worker', tone: AsodyaBadgeTone.success),
              AsodyaBadge(label: 'Sportsman', tone: AsodyaBadgeTone.neutral),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Container(
            padding: const EdgeInsets.all(AsodyaSpacing.sm),
            decoration: BoxDecoration(
              color: tokens.surfaceL2,
              borderRadius: AsodyaRadius.controlBorder,
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Q1 Multi-Platform Launch',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '82%',
                      style: AsodyaTypography.monoStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tokens.brandCyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: AsodyaRadius.tagBorder,
                  child: LinearProgressIndicator(
                    value: 0.82,
                    minHeight: 6,
                    backgroundColor: tokens.surfaceL1,
                    color: tokens.brandPurple,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AsodyaSpacing.md),
          const _ShowcaseTaskRow(
            code: 'TSK-14',
            title: 'Finalize custom recurrence rules',
            badge: 'In Progress',
            tone: AsodyaBadgeTone.info,
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          const _ShowcaseTaskRow(
            code: 'TSK-18',
            title: 'Review Annotations AI draft queue',
            badge: 'AI Draft',
            tone: AsodyaBadgeTone.caution,
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          const _ShowcaseTaskRow(
            code: 'TSK-21',
            title: 'Publish signed desktop installers',
            badge: 'Done',
            tone: AsodyaBadgeTone.success,
            completed: true,
          ),
        ],
      ),
    );

    if (!showFloatingCast) {
      return previewCard;
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool roomForCastAside = constraints.maxWidth >= 460;
        if (!roomForCastAside) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              previewCard,
              const SizedBox(height: AsodyaSpacing.md),
              const Center(
                child: AsodyaFloatingAvatar.forState(
                  state: AsodyaVisualState.thinking,
                  castMember: AsodyaCastMember.teenager,
                  height: 184,
                ),
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(flex: 7, child: previewCard),
            const SizedBox(width: AsodyaSpacing.md),
            const Expanded(
              flex: 4,
              child: Center(
                child: AsodyaFloatingAvatar.forState(
                  state: AsodyaVisualState.thinking,
                  castMember: AsodyaCastMember.teenager,
                  height: 228,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ShowcaseTaskRow extends StatelessWidget {
  const _ShowcaseTaskRow({
    required this.code,
    required this.title,
    required this.badge,
    required this.tone,
    this.completed = false,
  });

  final String code;
  final String title;
  final String badge;
  final AsodyaBadgeTone tone;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.sm,
        vertical: AsodyaSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(color: tokens.border),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool compact =
              constraints.maxWidth.isFinite && constraints.maxWidth < 260;
          return Row(
            children: <Widget>[
              AsodyaIcon(
                completed ? AsodyaIcons.checkCircle : AsodyaIcons.checkBox,
                size: 14,
                color: completed ? tokens.brandGreen : tokens.brandCyan,
              ),
              if (!compact) ...<Widget>[
                const SizedBox(width: AsodyaSpacing.xs),
                Text(
                  code,
                  style: AsodyaTypography.monoStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.brandCyan,
                  ),
                ),
              ],
              const SizedBox(width: AsodyaSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: completed ? tokens.inkMuted : tokens.inkPrimary,
                    decoration: completed ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              AsodyaBadge(label: badge, tone: tone),
            ],
          );
        },
      ),
    );
  }
}

/// Visual showcase for Progressive Simplicity: hierarchy path + Kanban preview.
class HierarchyKanbanVisual extends StatelessWidget {
  const HierarchyKanbanVisual({super.key});

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    const List<(String, String, Color)> cols = <(String, String, Color)>[
      ('Idea', 'Offline queue spec', AsodyaColors.brandCyanDark),
      ('To Do', 'Add role filter bar', AsodyaColors.brandPurpleDark),
      ('In Progress', 'Verify DMG signing', AsodyaColors.brandPurpleLight),
      ('Completed', 'Sync SSO cookies', AsodyaColors.brandGreenDark),
    ];

    return AsodyaCard(
      maxWidth: 620,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: tokens.brandPurple,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              TasksCyber3dIcon(
                AsodyaCyber3dIconId.folder,
                size: 38,
                semanticLabel: 'Project hierarchy 3D icon',
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Execution Hierarchy',
                      style: textTheme.titleSmall?.copyWith(
                        color: tokens.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Workspace / Project / List / Task / Subtask',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AsodyaTypography.monoStyle(
                        fontSize: 11,
                        color: tokens.brandCyan,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              for (final (String colTitle, String sample, Color accent) in cols)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 120, maxWidth: 140),
                  child: Container(
                    padding: const EdgeInsets.all(AsodyaSpacing.sm),
                    decoration: BoxDecoration(
                      color: tokens.surfaceL2,
                      borderRadius: AsodyaRadius.controlBorder,
                      border: Border.all(color: tokens.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(height: 3, width: 32, color: accent),
                        const SizedBox(height: 6),
                        Text(
                          colTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: tokens.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          sample,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Visual showcase for Irregular Dates, Cycles, Life Roles, and Horizons.
class ScheduleRolesGoalsVisual extends StatelessWidget {
  const ScheduleRolesGoalsVisual({super.key});

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AsodyaCard(
      maxWidth: 620,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: tokens.brandCyan,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              TasksCyber3dIcon(
                AsodyaCyber3dIconId.chart,
                size: 38,
                semanticLabel: 'Planning analytics 3D icon',
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Schedules, Roles, and Horizons',
                      style: textTheme.titleSmall?.copyWith(
                        color: tokens.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Custom Dates + Rolling Cycles + Yearly Targets',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Container(
            padding: const EdgeInsets.all(AsodyaSpacing.sm),
            decoration: BoxDecoration(
              color: tokens.surfaceL2,
              borderRadius: AsodyaRadius.controlBorder,
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'IRREGULAR DATES & STATIC CYCLE',
                  style: textTheme.labelSmall?.copyWith(
                    color: tokens.inkMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AsodyaSpacing.xs,
                  runSpacing: AsodyaSpacing.xs,
                  children: const <Widget>[
                    AsodyaBadge(label: 'Jan 20', tone: AsodyaBadgeTone.info),
                    AsodyaBadge(label: 'Mar 04', tone: AsodyaBadgeTone.info),
                    AsodyaBadge(label: 'Jul 26', tone: AsodyaBadgeTone.info),
                    AsodyaBadge(
                      label: 'Cycle [1, 3, 7, 15d]',
                      tone: AsodyaBadgeTone.success,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: const <Widget>[
              AsodyaBadge(label: 'Worker', tone: AsodyaBadgeTone.info),
              AsodyaBadge(label: 'Personal', tone: AsodyaBadgeTone.neutral),
              AsodyaBadge(label: 'Sportsman', tone: AsodyaBadgeTone.success),
              AsodyaBadge(label: 'AI Agent', tone: AsodyaBadgeTone.caution),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: const <Widget>[
              AsodyaBadge(label: 'Today', tone: AsodyaBadgeTone.info),
              AsodyaBadge(label: 'Week', tone: AsodyaBadgeTone.neutral),
              AsodyaBadge(label: 'Month', tone: AsodyaBadgeTone.neutral),
              AsodyaBadge(label: 'Semester', tone: AsodyaBadgeTone.neutral),
              AsodyaBadge(label: 'Year', tone: AsodyaBadgeTone.neutral),
            ],
          ),
        ],
      ),
    );
  }
}

/// 4-card ecosystem bento showcasing AI drafts, public sharing, multi-app
/// isolation, and native builds.
class EcosystemBentoGrid extends StatelessWidget {
  const EcosystemBentoGrid({
    super.key,
    required this.onNavigateRoute,
  });

  final ValueChanged<String> onNavigateRoute;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;

    final List<({
      String title,
      String badge,
      AsodyaBadgeTone badgeTone,
      AsodyaCyber3dIconId iconId,
      Color accent,
      String body,
      String? actionLabel,
      String? route,
    })> cards = <({
      String title,
      String badge,
      AsodyaBadgeTone badgeTone,
      AsodyaCyber3dIconId iconId,
      Color accent,
      String body,
      String? actionLabel,
      String? route,
    })>[
      (
        title: 'Annotations AI Draft Handoff',
        badge: 'AI OUTPUT',
        badgeTone: AsodyaBadgeTone.info,
        iconId: AsodyaCyber3dIconId.note,
        accent: tokens.brandPurple,
        body:
            'Extract candidate tasks from notes in Annotations, review provenance, edit due dates, and apply safely.',
        actionLabel: 'Explore Overview',
        route: '/overview/features',
      ),
      (
        title: 'Opt-In Public Task Sharing',
        badge: 'Allowlist Only',
        badgeTone: AsodyaBadgeTone.success,
        iconId: AsodyaCyber3dIconId.shield,
        accent: tokens.brandGreen,
        body:
            'Share minimal read-only /public/tasks/{slug} cards after explicit preview while accounts, roles, and notes stay private.',
        actionLabel: 'Inspect API Contract',
        route: '/overview/api',
      ),
      (
        title: 'Multi-Workspace App Isolation',
        badge: 'Personal & Team',
        badgeTone: AsodyaBadgeTone.neutral,
        iconId: AsodyaCyber3dIconId.lock,
        accent: tokens.brandCyan,
        body:
            'Switch cleanly between Personal, Team, Annotations, and Certifications workspaces without mixing private roles.',
        actionLabel: 'View Architecture',
        route: '/overview/workflow',
      ),
      (
        title: 'Native Cross-Platform Apps',
        badge: 'Linux / macOS / Mobile',
        badgeTone: AsodyaBadgeTone.info,
        iconId: AsodyaCyber3dIconId.folder,
        accent: tokens.brandPurple,
        body:
            'Download verified desktop and mobile packages with OS secure storage handoff and SHA-256 verification.',
        actionLabel: 'Open Downloads',
        route: '/downloads',
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final bool twoCols = width >= 720;
        final double itemWidth =
            twoCols ? (width - AsodyaSpacing.lg) / 2 : width;

        return Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            for (final card in cards)
              SizedBox(
                width: itemWidth,
                child: AsodyaWorkspaceCard(
                  maxWidth: null,
                  title: card.title,
                  preview: card.body,
                  accentEdge: AsodyaAccentEdge.left,
                  accentColor: card.accent,
                  metadata: <Widget>[
                    TasksCyber3dIcon(
                      card.iconId,
                      size: 24,
                      semanticLabel: card.title,
                    ),
                    AsodyaBadge(
                      label: card.badge,
                      tone: card.badgeTone,
                    ),
                  ],
                  onTap: card.route == null
                      ? null
                      : () => onNavigateRoute(card.route!),
                  details: card.actionLabel == null || card.route == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: AsodyaButton(
                            label: card.actionLabel!,
                            size: AsodyaButtonSize.small,
                            variant: AsodyaButtonVariant.ghost,
                            trailing: const AsodyaIcon(
                              AsodyaIcons.arrowRight,
                              size: 13,
                            ),
                            onPressed: () => onNavigateRoute(card.route!),
                          ),
                        ),
                ),
              ),
          ],
        );
      },
    );
  }
}
