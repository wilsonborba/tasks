/// Flagship Web `/` Home view rendered inside `AsodyaPublicShell`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../components/tasks_common_widgets.dart';
import 'tasks_landing_visuals.dart';

/// Dedicated portfolio home content for `tasks.asodya.com/` (`AS3.RULE.03`).
///
/// Features an asymmetric split hero with strictly 1 primary CTA and rich
/// workspace + 3D preview showcase, an interactive live preview paired with
/// architectural trust highlights, alternating visual showcases for Progressive
/// Simplicity and Schedules/Roles/Goals, an interactive 4-layer carousel, and
/// a bounded Ecosystem & AI Integration bento grid.
class TasksHomeView extends StatefulWidget {
  const TasksHomeView({
    super.key,
    required this.isSignedIn,
    required this.onPrimaryCta,
    required this.onNavigateRoute,
  });

  static const Key heroSectionKey = ValueKey<String>('tasks_home_hero_section');
  static const Key primaryCtaKey = ValueKey<String>('tasks_home_primary_cta');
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
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final bool isMobile = AsodyaSpacing.isMobile(width);
        final bool isDesktop = AsodyaSpacing.isDesktop(width);
        final bool minimal3d = AsodyaTheme.isMinimal3dMode(context);
        final bool showFloatingCast = !isMobile && !minimal3d;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Asymmetric Split Hero: strictly 1 primary CTA + rich visual showcase.
            KeyedSubtree(
              key: TasksHomeView.heroSectionKey,
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          flex: 5,
                          child: _buildHeroCopy(context, tokens, textTheme),
                        ),
                        const SizedBox(width: AsodyaSpacing.xl),
                        Expanded(
                          flex: 6,
                          child: HeroWorkspaceShowcaseVisual(
                            showFloatingCast: showFloatingCast,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildHeroCopy(context, tokens, textTheme),
                        const SizedBox(height: AsodyaSpacing.xl),
                        HeroWorkspaceShowcaseVisual(
                          showFloatingCast: showFloatingCast,
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: AsodyaSpacing.xxl),

            // 2. Interactive Workspace Preview + Sculptural 3D Architectural Highlights.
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

            // 3. Showcase 1: Progressive Simplicity (copy + Hierarchy/Kanban visual).
            _buildTwoColumnShowcase(
              isDesktop: isDesktop,
              visualFirst: false,
              narrative: _buildShowcaseCopy(
                context,
                tokens,
                textTheme,
                eyebrow: 'Progressive Simplicity',
                title: 'From Daily Checklist to Structured Engineering Projects',
                body:
                    'Start by typing one task title. Activate Projects, Lists, '
                    'Workflow Flags, 5-column Kanban boards, and Subtasks only '
                    'when your scope grows.',
                bullets: const <String>[
                  'Promote any simple To-Do into a structured Work Item in one click',
                  'Fixed 5-state core lifecycle: Idea, To Do, In Progress, Completed, Cancelled',
                  'Clean hierarchy path: Workspace / Project / List / Task / Subtask',
                ],
                linkLabel: 'Explore Progressive Stages',
                route: '/overview/features',
              ),
              visual: const HierarchyKanbanVisual(),
            ),

            const SizedBox(height: AsodyaSpacing.xxl),

            // 4. Showcase 2: Flexible Schedules, Life Roles & Goals.
            _buildTwoColumnShowcase(
              isDesktop: isDesktop,
              visualFirst: true,
              narrative: _buildShowcaseCopy(
                context,
                tokens,
                textTheme,
                eyebrow: 'Independent Layers',
                title: 'Flexible Schedules, Life Roles, and Strategic Goals',
                body:
                    'Plan across Today, Week, Month, Semester, and Year horizons. '
                    'Combine fixed intervals, irregular date sets, or repeating '
                    'day loops alongside private Life Roles.',
                bullets: const <String>[
                  'Custom date collections and repeating offset loops ([1, 3, 7, 15d])',
                  'Private Focus Roles (Worker, Personal, Sportsman) stay separate from RBAC',
                  'Goal progress rollups aggregate linked Tasks and Sub-Goals cleanly',
                ],
                linkLabel: 'Inspect Recurrence Model',
                route: '/overview/workflow',
              ),
              visual: const ScheduleRolesGoalsVisual(),
            ),

            const SizedBox(height: AsodyaSpacing.xxl),

            // 5. Horizontal 4-stage interactive carousel (AS3.RULE.03).
            _buildStageCarousel(context, tokens, textTheme, isMobile),

            const SizedBox(height: AsodyaSpacing.xxl),

            // 6. Ecosystem, AI Integration, and Native Downloads Bento Grid.
            TasksSectionHeader(
              eyebrow: 'Ecosystem & Native Apps',
              title: 'Connected Across Asodya Web and Desktop',
              subtitle:
                  'Review AI drafts from Annotations, share read-only tasks safely, and run native builds with hardware-backed storage.',
              trailing: AsodyaButton(
                label: 'Open Downloads',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.download, size: 14),
                onPressed: () => widget.onNavigateRoute('/downloads'),
              ),
            ),
            const SizedBox(height: AsodyaSpacing.lg),
            EcosystemBentoGrid(onNavigateRoute: widget.onNavigateRoute),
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
      constraints: const BoxConstraints(maxWidth: 580),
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
          // Strictly 1 primary CTA in the hero (secondary routes live in top bar).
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
        ],
      ),
    );
  }

  Widget _buildTwoColumnShowcase({
    required bool isDesktop,
    required bool visualFirst,
    required Widget narrative,
    required Widget visual,
  }) {
    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          narrative,
          const SizedBox(height: AsodyaSpacing.lg),
          visual,
        ],
      );
    }
    final List<Widget> children = visualFirst
        ? <Widget>[
            Expanded(flex: 6, child: visual),
            const SizedBox(width: AsodyaSpacing.xl),
            Expanded(flex: 5, child: narrative),
          ]
        : <Widget>[
            Expanded(flex: 5, child: narrative),
            const SizedBox(width: AsodyaSpacing.xl),
            Expanded(flex: 6, child: visual),
          ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }

  Widget _buildShowcaseCopy(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required String eyebrow,
    required String title,
    required String body,
    required List<String> bullets,
    required String linkLabel,
    required String route,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AsodyaBadge(
          label: eyebrow,
          tone: AsodyaBadgeTone.info,
          accentEdge: AsodyaAccentEdge.left,
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(
            color: tokens.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        Text(
          body,
          style: textTheme.bodyMedium?.copyWith(
            color: tokens.inkMuted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.md),
        for (final String bullet in bullets)
          Padding(
            padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: AsodyaIcon(
                    AsodyaIcons.check,
                    size: 14,
                    color: tokens.brandGreen,
                  ),
                ),
                const SizedBox(width: AsodyaSpacing.sm),
                Expanded(
                  child: Text(
                    bullet,
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AsodyaSpacing.sm),
        AsodyaButton(
          label: linkLabel,
          size: AsodyaButtonSize.small,
          variant: AsodyaButtonVariant.ghost,
          trailing: const AsodyaIcon(AsodyaIcons.arrowRight, size: 14),
          onPressed: () => widget.onNavigateRoute(route),
        ),
      ],
    );
  }

  Widget _buildArchitectureHighlights(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    const List<({
      String title,
      String body,
      AsodyaCyber3dIconId iconId,
      Color accent,
      String? route,
    })> points = <({
      String title,
      String body,
      AsodyaCyber3dIconId iconId,
      Color accent,
      String? route,
    })>[
      (
        title: 'One Account Across Asodya',
        body:
            'Wildcard .asodya.com web SSO and OS secure storage native handoff.',
        iconId: AsodyaCyber3dIconId.shield,
        accent: AsodyaColors.brandPurpleDark,
        route: null,
      ),
      (
        title: 'Private by Default',
        body:
            'Tasks stay private until you preview fields and explicitly confirm public sharing.',
        iconId: AsodyaCyber3dIconId.lock,
        accent: AsodyaColors.brandGreenDark,
        route: '/overview/api',
      ),
      (
        title: 'Native Multi-Platform Builds',
        body:
            'Direct Linux, macOS, Android, and iOS release packages verified with SHA-256.',
        iconId: AsodyaCyber3dIconId.folder,
        accent: AsodyaColors.brandCyanDark,
        route: '/downloads',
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
            accentColor: points[i].accent,
            padding: const EdgeInsets.all(AsodyaSpacing.lg),
            onTap: points[i].route == null
                ? null
                : () => widget.onNavigateRoute(points[i].route!),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TasksCyber3dIcon(
                  points[i].iconId,
                  size: 36,
                  semanticLabel: points[i].title,
                ),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        points[i].title,
                        style: textTheme.titleSmall?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.xs),
                      Text(
                        points[i].body,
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
          eyebrow: 'Four-Layer Architecture',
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
