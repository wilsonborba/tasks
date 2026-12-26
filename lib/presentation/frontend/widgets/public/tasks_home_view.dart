/// Flagship Web `/` Home view rendered inside `AsodyaPublicShell`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../components/tasks_common_widgets.dart';

/// Dedicated portfolio home content for `tasks.asodya.com/` (`AS3.RULE.03`).
///
/// Features a clean split hero, live interactive feature preview, and a
/// horizontal 4-stage carousel linking to dedicated routed pages.
class TasksHomeView extends StatefulWidget {
  const TasksHomeView({
    super.key,
    required this.isSignedIn,
    required this.onPrimaryCta,
    required this.onNavigateRoute,
  });

  static const Key primaryCtaKey = ValueKey<String>('tasks_home_primary_cta');
  static const Key overviewCtaKey = ValueKey<String>('tasks_home_overview_cta');
  static const Key downloadsCtaKey =
      ValueKey<String>('tasks_home_downloads_cta');
  static const Key carouselNextKey =
      ValueKey<String>('tasks_home_carousel_next');
  static const Key carouselPrevKey =
      ValueKey<String>('tasks_home_carousel_prev');

  final bool isSignedIn;
  final VoidCallback onPrimaryCta;
  final ValueChanged<String> onNavigateRoute;

  @override
  State<TasksHomeView> createState() => _TasksHomeViewState();
}

class _StageCardData {
  const _StageCardData({
    required this.stage,
    required this.title,
    required this.summary,
    required this.icon,
    required this.tone,
    required this.route,
  });

  final String stage;
  final String title;
  final String summary;
  final AsodyaIconData icon;
  final AsodyaBadgeTone tone;
  final String route;
}

class _TasksHomeViewState extends State<TasksHomeView> {
  int _carouselIndex = 0;

  static const List<_StageCardData> _stages = <_StageCardData>[
    _StageCardData(
      stage: 'Layer 1',
      title: 'Simple To-Do and Smart Horizons',
      summary:
          'Capture daily work fast with My Day, Important, Planned, and Today through Year horizon views.',
      icon: AsodyaIcons.checkCircle,
      tone: AsodyaBadgeTone.info,
      route: '/overview/features',
    ),
    _StageCardData(
      stage: 'Layer 2',
      title: 'Flexible Schedules and Custom Dates',
      summary:
          'Repeat every N days, weeks, months, or semesters, or pick explicit custom dates and variable cycles.',
      icon: AsodyaIcons.calendar,
      tone: AsodyaBadgeTone.success,
      route: '/overview/workflow',
    ),
    _StageCardData(
      stage: 'Layer 3',
      title: 'Personal Focus Roles and Goals',
      summary:
          'Balance life roles like Worker, Husband, Sportsman, and Student alongside separate strategic goals.',
      icon: AsodyaIcons.target,
      tone: AsodyaBadgeTone.info,
      route: '/overview/features',
    ),
    _StageCardData(
      stage: 'Layer 4',
      title: 'Projects, Kanban, App Workspaces, and AI Drafts',
      summary:
          'Promote any to-do to a structured work item, review AI drafts, and share minimal public task cards safely.',
      icon: AsodyaIcons.kanban,
      tone: AsodyaBadgeTone.neutral,
      route: '/overview/api',
    ),
  ];

  void _stepCarousel(int delta) {
    setState(() {
      _carouselIndex = (_carouselIndex + delta) % _stages.length;
      if (_carouselIndex < 0) {
        _carouselIndex += _stages.length;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final bool isMobile = AsodyaSpacing.isMobile(width);
        final bool isDesktop = AsodyaSpacing.isDesktop(width);
        final bool minimal3d = AsodyaTheme.isMinimal3dMode(context);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Split Hero section.
            isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: _buildHeroCopy(context, tokens, textTheme),
                      ),
                      if (!minimal3d) ...<Widget>[
                        const SizedBox(width: AsodyaSpacing.xl),
                        const Flexible(
                          flex: 2,
                          child: Center(
                            child: AsodyaFloatingAvatar.forState(
                              state: AsodyaVisualState.welcome,
                              castMember: AsodyaCastMember.woman,
                              height: 244,
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _buildHeroCopy(context, tokens, textTheme),
                      if (!isMobile && !minimal3d) ...<Widget>[
                        const SizedBox(height: AsodyaSpacing.xl),
                        const Center(
                          child: AsodyaFloatingAvatar.forState(
                            state: AsodyaVisualState.welcome,
                            castMember: AsodyaCastMember.woman,
                            height: 196,
                          ),
                        ),
                      ],
                    ],
                  ),

            const SizedBox(height: AsodyaSpacing.xxl),

            // Interactive preview + bounded highlights (AS3.RULE.01).
            isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Expanded(
                        flex: 3,
                        child: InteractiveFeaturePreview(),
                      ),
                      const SizedBox(width: AsodyaSpacing.xl),
                      Expanded(
                        flex: 2,
                        child: _buildArchitectureHighlights(
                          context,
                          tokens,
                          textTheme,
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const InteractiveFeaturePreview(),
                      const SizedBox(height: AsodyaSpacing.lg),
                      _buildArchitectureHighlights(context, tokens, textTheme),
                    ],
                  ),

            const SizedBox(height: AsodyaSpacing.xxl),

            // Horizontal 4-stage progressive carousel (AS3.RULE.03).
            _buildStageCarousel(context, tokens, textTheme, isMobile),
          ],
        );
      },
    );
  }

  Widget _buildHeroCopy(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const AsodyaBadge(
            label: 'Multi-Platform Task, Goal, and Project Workspace',
            tone: AsodyaBadgeTone.info,
            accentEdge: AsodyaAccentEdge.left,
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Start with a calm daily list. Scale to full structured projects.',
            style: textTheme.displaySmall?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
              height: 1.18,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Organize daily tasks, flexible custom recurrences, personal life roles, '
            'strategic goals, Kanban boards, and AI drafts across Web, Linux, macOS, '
            'Android, and iOS.',
            style: textTheme.bodyLarge?.copyWith(
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xl),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              AsodyaButton(
                key: TasksHomeView.primaryCtaKey,
                label: widget.isSignedIn ? 'Open Workspace' : 'Sign In',
                size: AsodyaButtonSize.large,
                variant: AsodyaButtonVariant.primary,
                leading: AsodyaIcon(
                  widget.isSignedIn ? AsodyaIcons.dashboard : AsodyaIcons.login,
                  size: 18,
                ),
                onPressed: widget.onPrimaryCta,
              ),
              AsodyaButton(
                key: TasksHomeView.overviewCtaKey,
                label: 'Explore Overview',
                size: AsodyaButtonSize.large,
                variant: AsodyaButtonVariant.secondary,
                trailing: const AsodyaIcon(AsodyaIcons.arrowRight, size: 16),
                onPressed: () => widget.onNavigateRoute('/overview'),
              ),
              AsodyaButton(
                key: TasksHomeView.downloadsCtaKey,
                label: 'Download Apps',
                size: AsodyaButtonSize.large,
                variant: AsodyaButtonVariant.ghost,
                leading: const AsodyaIcon(AsodyaIcons.download, size: 16),
                onPressed: () => widget.onNavigateRoute('/downloads'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArchitectureHighlights(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    const List<(String, String, AsodyaIconData)> points =
        <(String, String, AsodyaIconData)>[
      (
        'One Account Across Asodya',
        'Wildcard .asodya.com web SSO and OS secure storage native handoff.',
        AsodyaIcons.shield,
      ),
      (
        'Private by Default',
        'Tasks stay private until you preview fields and explicitly confirm public sharing.',
        AsodyaIcons.lock,
      ),
      (
        'Native Multi-Platform Builds',
        'Direct Linux, macOS, Android, and iOS release packages verified with SHA-256.',
        AsodyaIcons.deviceAll,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < points.length; i++) ...<Widget>[
          AsodyaCard(
            maxWidth: 560,
            accentEdge: AsodyaAccentEdge.left,
            accentColor: i == 0
                ? tokens.brandPurple
                : (i == 1 ? tokens.brandGreen : tokens.brandCyan),
            padding: const EdgeInsets.all(AsodyaSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AsodyaIcon(
                  points[i].$3,
                  size: 20,
                  color: i == 0
                      ? tokens.brandPurple
                      : (i == 1 ? tokens.brandGreen : tokens.brandCyan),
                ),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        points[i].$1,
                        style: textTheme.titleSmall?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.xs),
                      Text(
                        points[i].$2,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (i < points.length - 1) const SizedBox(height: AsodyaSpacing.md),
        ],
      ],
    );
  }

  Widget _buildStageCarousel(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    bool isMobile,
  ) {
    final _StageCardData active = _stages[_carouselIndex];
    final _StageCardData next = _stages[(_carouselIndex + 1) % _stages.length];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TasksSectionHeader(
          eyebrow: 'Progressive Simplicity',
          title: 'Four Independent Layers',
          subtitle: 'Use only the layers you need today and activate more later.',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AsodyaButton(
                key: TasksHomeView.carouselPrevKey,
                label: 'Prev',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.chevronLeft, size: 14),
                onPressed: () => _stepCarousel(-1),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              AsodyaButton(
                key: TasksHomeView.carouselNextKey,
                label: 'Next',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                trailing: const AsodyaIcon(AsodyaIcons.chevronRight, size: 14),
                onPressed: () => _stepCarousel(1),
              ),
            ],
          ),
        ),
        const SizedBox(height: AsodyaSpacing.lg),
        isMobile
            ? _buildStageCard(context, tokens, textTheme, active, true)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _buildStageCard(
                      context,
                      tokens,
                      textTheme,
                      active,
                      true,
                    ),
                  ),
                  const SizedBox(width: AsodyaSpacing.lg),
                  Expanded(
                    child: _buildStageCard(
                      context,
                      tokens,
                      textTheme,
                      next,
                      false,
                    ),
                  ),
                ],
              ),
        const SizedBox(height: AsodyaSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < _stages.length; i++) ...<Widget>[
              GestureDetector(
                onTap: () => setState(() => _carouselIndex = i),
                child: AnimatedContainer(
                  duration: extDuration(context),
                  width: _carouselIndex == i ? 28 : 8,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _carouselIndex == i
                        ? tokens.brandPurple
                        : tokens.border,
                    borderRadius: AsodyaRadius.tagBorder,
                  ),
                ),
              ),
              if (i < _stages.length - 1)
                const SizedBox(width: AsodyaSpacing.xs),
            ],
          ],
        ),
      ],
    );
  }

  Duration extDuration(BuildContext context) =>
      AsodyaThemeExtension.of(context).motion.effectiveFast;

  Widget _buildStageCard(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    _StageCardData stage,
    bool highlighted,
  ) {
    return AsodyaCard(
      maxWidth: 560,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: highlighted ? tokens.brandPurple : tokens.brandCyan,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      onTap: () => widget.onNavigateRoute(stage.route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaBadge(label: stage.stage, tone: stage.tone),
              const Spacer(),
              AsodyaIcon(
                stage.icon,
                size: 18,
                color: highlighted ? tokens.brandPurple : tokens.brandCyan,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            stage.title,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            stage.summary,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.inkMuted,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Learn more',
                style: textTheme.labelMedium?.copyWith(
                  color: tokens.brandCyan,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              AsodyaIcon(
                AsodyaIcons.arrowRight,
                size: 14,
                color: tokens.brandCyan,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
