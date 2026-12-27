/// Airy editorial `/` Home view rendered inside `AsodyaPublicShell`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import 'tasks_landing_visuals.dart';

/// Calm editorial portfolio landing page for `tasks.asodya.com/` (`AS3.RULE.03`).
///
/// Built in 5 airy sections matching Annotations and Jira/Linear simplicity:
/// 1. Left-aligned editorial hero with strictly 1 primary CTA.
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

  final bool isSignedIn;
  final VoidCallback onPrimaryCta;
  final ValueChanged<String> onNavigateRoute;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double viewportWidth = MediaQuery.sizeOf(context).width;
        final bool isPhone = AsodyaSpacing.isMobile(viewportWidth);
        final double sectionGap = isPhone ? 48.0 : 72.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: isPhone ? 8 : 24),

            // 1. Airy Editorial Hero (zero eyebrow badge, strictly 1 primary CTA).
            KeyedSubtree(
              key: TasksHomeView.heroSectionKey,
              child: _buildHeroSection(
                context,
                tokens,
                textTheme,
                viewportWidth: viewportWidth,
                isPhone: isPhone,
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

  Widget _buildHeroSection(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required double viewportWidth,
    required bool isPhone,
  }) {
    final double headlineSize = viewportWidth < 600
        ? 40.0
        : viewportWidth < 1000
            ? 52.0
            : 64.0;
    final TextStyle headlineStyle =
        (textTheme.displayLarge ?? const TextStyle()).copyWith(
      fontSize: headlineSize,
      height: 1.08,
      letterSpacing: -headlineSize * 0.02,
      fontWeight: FontWeight.w700,
      color: tokens.inkPrimary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Semantics(
            header: true,
            label: 'Plan your day. Ship every project.',
            excludeSemantics: true,
            child: Text.rich(
              key: TasksHomeView.heroHeadlineKey,
              TextSpan(
                style: headlineStyle,
                children: <InlineSpan>[
                  const TextSpan(text: 'Plan your day. '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: CustomPaint(
                      painter: _HeroWordHighlightPainter(
                        highlight: tokens.brandGreen.withValues(
                          alpha: tokens.brightness == Brightness.dark
                              ? 0.28
                              : 0.22,
                        ),
                        underline: tokens.brandPurple,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: headlineSize * 0.06,
                        ),
                        child: Text('Ship', style: headlineStyle),
                      ),
                    ),
                  ),
                  const TextSpan(text: ' every project.'),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Text(
            'Start with a simple daily to-do list, then expand into boards, '
            'custom schedules, roles, and goals when you need them.',
            style: textTheme.bodyLarge?.copyWith(
              fontSize: isPhone ? 17 : 20,
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 32),
        AsodyaButton(
          key: TasksHomeView.primaryCtaKey,
          label: isSignedIn ? 'Open Workspace' : 'Sign In',
          size: AsodyaButtonSize.large,
          variant: AsodyaButtonVariant.primary,
          leading: AsodyaIcon(
            isSignedIn ? AsodyaIcons.dashboard : AsodyaIcons.login,
            size: 18,
          ),
          onPressed: onPrimaryCta,
        ),
      ],
    );
  }
}

class _HeroWordHighlightPainter extends CustomPainter {
  const _HeroWordHighlightPainter({
    required this.highlight,
    required this.underline,
  });

  final Color highlight;
  final Color underline;

  @override
  void paint(Canvas canvas, Size size) {
    final double barY = size.height * 0.78;
    final Paint highlightPaint = Paint()
      ..color = highlight
      ..strokeWidth = size.height * 0.20
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.04, barY),
      Offset(size.width * 0.96, barY - 2),
      highlightPaint,
    );

    final Path arc = Path()
      ..moveTo(size.width * 0.05, size.height * 0.91)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.85,
        size.width * 0.95,
        size.height * 0.90,
      );
    final Paint underlinePaint = Paint()
      ..color = underline
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.height * 0.045).clamp(2.0, 4.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(arc, underlinePaint);
  }

  @override
  bool shouldRepaint(_HeroWordHighlightPainter oldDelegate) =>
      oldDelegate.highlight != highlight || oldDelegate.underline != underline;
}
