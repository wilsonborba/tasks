/// Airy editorial `/` Home view rendered inside `AsodyaPublicShell`.
library;

import 'dart:async';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import 'tasks_landing_visuals.dart';

/// Calm editorial portfolio landing page for `tasks.asodya.com/` (`AS3.LAWS.v1`).
///
/// Built in 5 airy sections:
/// 1. Task-native kinetic hero with theme-paired `G5+G1` momentum scene and strictly 1 primary CTA.
/// 2. One wide interactive product showcase window (`List | Board | Schedules | Goals`).
/// 3. Clean 4-platform download strip linking to `/downloads`.
/// 4. Two side-by-side mode cards (`Daily To-Do`, `Structured Projects`).
/// 5. Three side-by-side capability cards (`Flexible Schedules`, `Life Roles and Goals`,
///    `AI Drafts and Public Share`).
class TasksHomeView extends StatelessWidget {
  const TasksHomeView({
    super.key,
    required this.isSignedIn,
    required this.onPrimaryCta,
    required this.onNavigateRoute,
  });

  static const Key heroSectionKey = ValueKey<String>('tasks_home_hero_section');
  static const Key heroHeadlineKey =
      ValueKey<String>('tasks_home_hero_headline');
  static const Key heroSceneKey = ValueKey<String>('tasks_home_hero_scene');
  static const Key kineticStripKey =
      ValueKey<String>('tasks_home_kinetic_strip');
  static const Key primaryCtaKey = ValueKey<String>('tasks_home_primary_cta');
  static const Key overviewLinkKey =
      ValueKey<String>('tasks_home_overview_link');

  static const Key modeTodoCardKey = ValueKey<String>('tasks_home_mode_todo');
  static const Key modeProjectsCardKey =
      ValueKey<String>('tasks_home_mode_projects');
  static const Key featureSchedulesCardKey =
      ValueKey<String>('tasks_home_feature_schedules');
  static const Key featureRolesCardKey =
      ValueKey<String>('tasks_home_feature_roles');
  static const Key featureAiShareCardKey =
      ValueKey<String>('tasks_home_feature_ai_share');

  static const String lightHeroSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_06_tasks_momentum_light.webp';
  static const String darkHeroSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_06_tasks_momentum_dark.webp';

  static Key kineticStageKey(int index) =>
      ValueKey<String>('tasks_home_kinetic_stage_$index');

  final bool isSignedIn;
  final VoidCallback onPrimaryCta;
  final ValueChanged<String> onNavigateRoute;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double viewportWidth = MediaQuery.sizeOf(context).width;
        final bool isPhone = AsodyaSpacing.isMobile(viewportWidth);
        final double sectionGap = isPhone ? 48.0 : 72.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: isPhone ? 8 : 24),

            // 1. Task-Native Kinetic Hero (zero eyebrow pills, strictly 1 primary CTA).
            KeyedSubtree(
              key: TasksHomeView.heroSectionKey,
              child: _TasksKineticHero(
                tokens: tokens,
                viewportWidth: viewportWidth,
                isPhone: isPhone,
                isSignedIn: isSignedIn,
                onPrimaryCta: onPrimaryCta,
              ),
            ),

            SizedBox(height: sectionGap),

            // 2. ONE Large Interactive Product Showcase Window.
            const TasksProductShowcase(),

            SizedBox(height: sectionGap),

            // 3. Clean 4-Platform Download Strip.
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const TasksEditorialSectionHeader(
                  title: 'Install anywhere',
                  lead:
                      'Native builds for desktop and mobile with hardware-backed storage.',
                ),
                const SizedBox(height: 24),
                TasksInstallStrip(onNavigateRoute: onNavigateRoute),
              ],
            ),

            SizedBox(height: sectionGap),

            // 4. Two Modes Side by Side.
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const TasksEditorialSectionHeader(title: 'Two ways to work'),
                const SizedBox(height: 24),
                TasksEditorialCardRow(
                  minRowWidth: 600,
                  children: <Widget>[
                    TasksEditorialCard(
                      key: TasksHomeView.modeTodoCardKey,
                      iconId: AsodyaCyber3dIconId.note,
                      iconSize: 48,
                      title: 'Daily To-Do',
                      body:
                          'Capture tasks in seconds with Today, Week, and smart horizon views.',
                      onTap: () => onNavigateRoute('/overview/features'),
                    ),
                    TasksEditorialCard(
                      key: TasksHomeView.modeProjectsCardKey,
                      iconId: AsodyaCyber3dIconId.folder,
                      iconSize: 48,
                      title: 'Structured Projects',
                      body:
                          'Promote any task into Projects, Kanban boards, subtasks, and team workspaces.',
                      onTap: () => onNavigateRoute('/overview/features'),
                    ),
                  ],
                ),
              ],
            ),

            SizedBox(height: sectionGap),

            // 5. Three Key Capabilities.
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TasksEditorialSectionHeader(
                  title: 'Built for real routines',
                  actionLabel: 'Explore overview',
                  actionKey: TasksHomeView.overviewLinkKey,
                  onAction: () => onNavigateRoute('/overview'),
                ),
                const SizedBox(height: 24),
                TasksEditorialCardRow(
                  minRowWidth: 720,
                  children: <Widget>[
                    TasksEditorialCard(
                      key: TasksHomeView.featureSchedulesCardKey,
                      iconId: AsodyaCyber3dIconId.chart,
                      iconSize: 44,
                      title: 'Flexible Schedules',
                      body:
                          'Repeat on fixed intervals, custom day loops, or irregular dates.',
                      onTap: () => onNavigateRoute('/overview/workflow'),
                    ),
                    TasksEditorialCard(
                      key: TasksHomeView.featureRolesCardKey,
                      iconId: AsodyaCyber3dIconId.shield,
                      iconSize: 44,
                      title: 'Life Roles and Goals',
                      body:
                          'Separate Worker, Personal, and Sportsman focus from workspace permissions.',
                      onTap: () => onNavigateRoute('/overview/features'),
                    ),
                    TasksEditorialCard(
                      key: TasksHomeView.featureAiShareCardKey,
                      iconId: AsodyaCyber3dIconId.lock,
                      iconSize: 44,
                      title: 'AI Drafts and Public Share',
                      body:
                          'Review drafts from Annotations and share minimal read-only task links.',
                      onTap: () => onNavigateRoute('/overview/api'),
                    ),
                  ],
                ),
              ],
            ),

            SizedBox(height: isPhone ? 16 : 24),
          ],
        );
      },
    );
  }
}

class _TasksKineticHero extends StatefulWidget {
  const _TasksKineticHero({
    required this.tokens,
    required this.viewportWidth,
    required this.isPhone,
    required this.isSignedIn,
    required this.onPrimaryCta,
  });

  final AsodyaColorTokens tokens;
  final double viewportWidth;
  final bool isPhone;
  final bool isSignedIn;
  final VoidCallback onPrimaryCta;

  @override
  State<_TasksKineticHero> createState() => _TasksKineticHeroState();
}

class _TasksKineticHeroState extends State<_TasksKineticHero> {
  static const List<String> _stages = <String>[
    'Capture',
    'Schedule',
    'Complete',
  ];

  Timer? _cycleTimer;
  int _activeStage = 0;
  bool _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _cycleTimer?.cancel();
      _cycleTimer = null;
      _reducedMotion = true;
      _activeStage = _stages.length - 1;
    } else if (_reducedMotion || _cycleTimer == null) {
      _reducedMotion = false;
      _startTimer();
    }
  }

  void _startTimer() {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(
      const Duration(milliseconds: 2400),
      (_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _activeStage = (_activeStage + 1) % _stages.length;
        });
      },
    );
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = widget.tokens;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double headlineSize = widget.viewportWidth < 600
        ? 38.0
        : widget.viewportWidth < 1000
            ? 50.0
            : 60.0;
    final TextStyle headlineStyle =
        (textTheme.displayLarge ?? const TextStyle()).copyWith(
      fontSize: headlineSize,
      height: 1.06,
      letterSpacing: -headlineSize * 0.02,
      fontWeight: FontWeight.w700,
      color: tokens.inkPrimary,
    );

    final bool isDark = tokens.brightness == Brightness.dark;
    final String sceneAsset = isDark
        ? TasksHomeView.darkHeroSceneAsset
        : TasksHomeView.lightHeroSceneAsset;

    final Widget copyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Semantics(
            header: true,
            label: 'Turn intent into motion.',
            child: Text(
              'Turn intent\ninto motion.',
              key: TasksHomeView.heroHeadlineKey,
              style: headlineStyle,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildKineticStrip(context, tokens, textTheme),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Start with a calm daily to-do list, then grow into schedules, '
            'roles, and project boards when work scales.',
            style: textTheme.bodyLarge?.copyWith(
              fontSize: widget.isPhone ? 16.5 : 19.0,
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 28),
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
    );

    // Borderless G5+G1 theme-paired scene blending directly into L0 canvas.
    final Widget sceneVisual = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: widget.viewportWidth >= 960 ? 440 : 340,
        maxHeight: widget.viewportWidth >= 960 ? 400 : 260,
      ),
      child: Image.asset(
        sceneAsset,
        key: TasksHomeView.heroSceneKey,
        fit: BoxFit.contain,
        semanticLabel: 'Tasks workflow momentum illustration',
      ),
    );

    if (widget.viewportWidth >= 960) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(flex: 6, child: copyColumn),
          const SizedBox(width: 48),
          Expanded(
            flex: 5,
            child: Align(
              alignment: Alignment.centerRight,
              child: sceneVisual,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        copyColumn,
        SizedBox(height: widget.isPhone ? 28 : 36),
        Center(child: sceneVisual),
      ],
    );
  }

  Widget _buildKineticStrip(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    final Duration duration =
        _reducedMotion ? Duration.zero : const Duration(milliseconds: 280);

    return Container(
      key: TasksHomeView.kineticStripKey,
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceL1,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(color: tokens.border),
      ),
      child: Wrap(
        spacing: AsodyaSpacing.md,
        runSpacing: AsodyaSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          for (int i = 0; i < _stages.length; i++) ...<Widget>[
            _buildStageChip(
              context,
              tokens,
              textTheme,
              index: i,
              label: _stages[i],
              duration: duration,
            ),
            if (i < _stages.length - 1)
              AnimatedContainer(
                duration: duration,
                width: widget.isPhone ? 12 : 22,
                height: 2,
                color: i < _activeStage ? tokens.brandGreen : tokens.border,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildStageChip(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required int index,
    required String label,
    required Duration duration,
  }) {
    final bool isCompleted =
        index < _activeStage || (index == _stages.length - 1 && _activeStage == index);
    final bool isActive = index == _activeStage;
    final Color boxColor = isCompleted
        ? tokens.brandGreen
        : (isActive ? tokens.brandPurple.withValues(alpha: 0.14) : Colors.transparent);
    final Color borderColor = isCompleted
        ? tokens.brandGreen
        : (isActive ? tokens.brandPurple : tokens.border);

    return InkWell(
      key: TasksHomeView.kineticStageKey(index),
      borderRadius: AsodyaRadius.tagBorder,
      onTap: () {
        setState(() => _activeStage = index);
        if (!_reducedMotion) {
          _startTimer();
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: duration,
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: boxColor,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: borderColor, width: 1.5),
              ),
              child: Center(
                child: AnimatedScale(
                  duration: duration,
                  curve: _reducedMotion ? Curves.linear : Curves.easeOutBack,
                  scale: isCompleted ? 1.0 : (isActive ? 0.55 : 0.0),
                  child: isCompleted
                      ? AsodyaIcon(
                          AsodyaIcons.check,
                          size: 12,
                          color: tokens.onBrandGreen,
                        )
                      : Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tokens.brandPurple,
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                color: isActive || isCompleted
                    ? tokens.inkPrimary
                    : tokens.inkMuted,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
