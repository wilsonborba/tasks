/// Airy editorial showcase components for `tasks.asodya.com` (`AS3.RULE.01`,
/// `AS3.RULE.02`, `AS3.3D.FINAL`).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/auth_models.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Sculptural Cyberpunk 3D icon paired to the active theme brightness.
class TasksCyber3dIcon extends StatelessWidget {
  const TasksCyber3dIcon(
    this.iconId, {
    super.key,
    this.size = 44.0,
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

/// Editorial section heading rendered directly on the calm L0 canvas.
class TasksEditorialSectionHeader extends StatelessWidget {
  const TasksEditorialSectionHeader({
    super.key,
    required this.title,
    this.lead,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  final String title;
  final String? lead;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);

    final Widget heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: isPhone ? 24 : 28,
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (lead != null && lead!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              lead!,
              style: textTheme.bodyLarge?.copyWith(
                fontSize: isPhone ? 15 : 17,
                color: tokens.inkMuted,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );

    if (actionLabel == null || onAction == null) {
      return heading;
    }

    final Widget actionLink = _EditorialTextLink(
      key: actionKey,
      label: actionLabel!,
      onTap: onAction!,
    );

    if (isPhone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          heading,
          const SizedBox(height: 14),
          actionLink,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(child: heading),
        const SizedBox(width: AsodyaSpacing.lg),
        actionLink,
      ],
    );
  }
}

class _EditorialTextLink extends StatefulWidget {
  const _EditorialTextLink({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  State<_EditorialTextLink> createState() => _EditorialTextLinkState();
}

class _EditorialTextLinkState extends State<_EditorialTextLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final Color linkColor =
        tokens.brightness == Brightness.dark
            ? tokens.brandGreen
            : tokens.brandPurple;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: linkColor,
                  fontWeight: FontWeight.w600,
                  decoration:
                      _hovered ? TextDecoration.underline : TextDecoration.none,
                  decorationColor: linkColor,
                ),
              ),
              const SizedBox(width: 6),
              AsodyaIcon(
                AsodyaIcons.arrowRight,
                size: 14,
                color: linkColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// View tabs inside the single large interactive [TasksProductShowcase] window.
enum TasksShowcaseTab {
  list('List'),
  board('Board'),
  schedules('Schedules'),
  goals('Goals');

  const TasksShowcaseTab(this.label);

  final String label;
}

class _ShowcaseTaskItem {
  _ShowcaseTaskItem({
    required this.title,
    required this.role,
    required this.dueTime,
    required this.dotKind,
    this.completed = false,
  });

  final String title;
  final String role;
  final String dueTime;
  final _RoleDotKind dotKind;
  bool completed;
}

enum _RoleDotKind { purple, cyan, green }

/// Single wide interactive desktop app window (`maxWidth: 1120`) inspired by
/// Annotations, Jira, and Linear. Switches cleanly across `List`, `Board`,
/// `Schedules`, and `Goals` with zero nested border clutter.
class TasksProductShowcase extends StatefulWidget {
  const TasksProductShowcase({super.key});

  static const Key windowKey = ValueKey<String>('tasks_showcase_window');

  static Key tabKey(TasksShowcaseTab tab) =>
      ValueKey<String>('tasks_showcase_tab_${tab.name}');

  static Key viewKey(TasksShowcaseTab tab) =>
      ValueKey<String>('tasks_showcase_view_${tab.name}');

  @override
  State<TasksProductShowcase> createState() => _TasksProductShowcaseState();
}

class _TasksProductShowcaseState extends State<TasksProductShowcase> {
  TasksShowcaseTab _activeTab = TasksShowcaseTab.list;

  final List<_ShowcaseTaskItem> _todayItems = <_ShowcaseTaskItem>[
    _ShowcaseTaskItem(
      title: 'Finalize Q1 release checklist',
      role: 'Worker',
      dueTime: '09:30',
      dotKind: _RoleDotKind.purple,
    ),
    _ShowcaseTaskItem(
      title: 'Review Annotations draft queue',
      role: 'Worker',
      dueTime: '11:00',
      dotKind: _RoleDotKind.cyan,
    ),
    _ShowcaseTaskItem(
      title: 'Evening 8 km endurance run',
      role: 'Sportsman',
      dueTime: '18:00',
      dotKind: _RoleDotKind.green,
    ),
    _ShowcaseTaskItem(
      title: 'Book weekend family dinner',
      role: 'Personal',
      dueTime: 'Done',
      dotKind: _RoleDotKind.purple,
      completed: true,
    ),
  ];

  Color _dotColor(_RoleDotKind kind, AsodyaColorTokens tokens) {
    switch (kind) {
      case _RoleDotKind.purple:
        return tokens.brandPurple;
      case _RoleDotKind.cyan:
        return tokens.brandCyan;
      case _RoleDotKind.green:
        return tokens.brandGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Container(
          key: TasksProductShowcase.windowKey,
          decoration: BoxDecoration(
            color: tokens.surfaceL1,
            borderRadius: AsodyaRadius.cardBorder,
            border: Border.all(color: tokens.border),
            boxShadow: ext.isDark
                ? null
                : <BoxShadow>[
                    BoxShadow(
                      color:
                          AsodyaColors.obsidianBlack.withValues(alpha: 0.05),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final double width = box.maxWidth.isFinite
                  ? box.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final bool compact = width < 600;
              final bool showSidebar = width >= 680;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildWindowBar(context, tokens, textTheme, compact),
                  Divider(height: 1, thickness: 1, color: tokens.border),
                  if (!showSidebar)
                    Padding(
                      padding: EdgeInsets.all(
                        compact ? AsodyaSpacing.lg : AsodyaSpacing.xl,
                      ),
                      child: _buildActiveView(
                        context,
                        tokens,
                        textTheme,
                        compact: compact,
                      ),
                    )
                  else
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildSidebarRail(context, tokens, textTheme),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: tokens.border,
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(AsodyaSpacing.xl),
                              child: _buildActiveView(
                                context,
                                tokens,
                                textTheme,
                                compact: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWindowBar(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    bool compact,
  ) {
    final Widget brandRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AsodyaLogo(AsodyaAppId.tasks, size: 18),
        const SizedBox(width: AsodyaSpacing.sm),
        Text(
          'Tasks',
          style: textTheme.titleSmall?.copyWith(
            color: tokens.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );

    final Widget switcher = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final TasksShowcaseTab tab in TasksShowcaseTab.values)
            _ShowcaseSwitcherTab(
              key: TasksProductShowcase.tabKey(tab),
              label: tab.label,
              selected: _activeTab == tab,
              onTap: () => setState(() => _activeTab = tab),
            ),
        ],
      ),
    );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AsodyaSpacing.lg,
          AsodyaSpacing.md,
          AsodyaSpacing.lg,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            brandRow,
            const SizedBox(height: AsodyaSpacing.sm),
            switcher,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AsodyaSpacing.xl),
      child: Row(
        children: <Widget>[
          brandRow,
          const Spacer(),
          switcher,
        ],
      ),
    );
  }

  Widget _buildSidebarRail(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    const List<(String, AsodyaIconData, TasksShowcaseTab)> items =
        <(String, AsodyaIconData, TasksShowcaseTab)>[
      ('Today', AsodyaIcons.checkCircle, TasksShowcaseTab.list),
      ('Projects', AsodyaIcons.kanban, TasksShowcaseTab.board),
      ('Schedules', AsodyaIcons.calendar, TasksShowcaseTab.schedules),
      ('Goals', AsodyaIcons.target, TasksShowcaseTab.goals),
    ];

    return Container(
      width: 164,
      color: tokens.surfaceL2.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: AsodyaSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (String label, AsodyaIconData icon, TasksShowcaseTab tab)
              in items) ...<Widget>[
            InkWell(
              onTap: () => setState(() => _activeTab = tab),
              borderRadius: AsodyaRadius.controlBorder,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AsodyaSpacing.md,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: _activeTab == tab
                      ? tokens.surfaceL1
                      : Colors.transparent,
                  borderRadius: AsodyaRadius.controlBorder,
                ),
                child: Row(
                  children: <Widget>[
                    AsodyaIcon(
                      icon,
                      size: 15,
                      color: _activeTab == tab
                          ? tokens.brandPurple
                          : tokens.inkMuted,
                    ),
                    const SizedBox(width: AsodyaSpacing.sm),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelLarge?.copyWith(
                          color: _activeTab == tab
                              ? tokens.inkPrimary
                              : tokens.inkMuted,
                          fontWeight: _activeTab == tab
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveView(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required bool compact,
  }) {
    switch (_activeTab) {
      case TasksShowcaseTab.list:
        return _buildListPreview(context, tokens, textTheme, compact: compact);
      case TasksShowcaseTab.board:
        return _buildBoardPreview(context, tokens, textTheme, compact: compact);
      case TasksShowcaseTab.schedules:
        return _buildSchedulesPreview(context, tokens, textTheme);
      case TasksShowcaseTab.goals:
        return _buildGoalsPreview(context, tokens, textTheme);
    }
  }

  Widget _buildListPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required bool compact,
  }) {
    return Column(
      key: TasksProductShowcase.viewKey(TasksShowcaseTab.list),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _previewViewHeader(
          tokens,
          textTheme,
          title: 'Today',
          meta: '${_todayItems.where((e) => !e.completed).length} open',
        ),
        const SizedBox(height: AsodyaSpacing.md),
        for (int i = 0; i < _todayItems.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, thickness: 1, color: tokens.border),
          InkWell(
            onTap: () => setState(() {
              _todayItems[i].completed = !_todayItems[i].completed;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: <Widget>[
                  AsodyaIcon(
                    _todayItems[i].completed
                        ? AsodyaIcons.checkCircle
                        : AsodyaIcons.checkBox,
                    size: 18,
                    color: _todayItems[i].completed
                        ? tokens.brandGreen
                        : tokens.inkMuted,
                  ),
                  const SizedBox(width: AsodyaSpacing.md),
                  Expanded(
                    child: Text(
                      _todayItems[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: _todayItems[i].completed
                            ? tokens.inkMuted
                            : tokens.inkPrimary,
                        decoration: _todayItems[i].completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  if (!compact) ...<Widget>[
                    const SizedBox(width: AsodyaSpacing.md),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _dotColor(_todayItems[i].dotKind, tokens),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _todayItems[i].role,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                  const SizedBox(width: AsodyaSpacing.md),
                  Text(
                    _todayItems[i].dueTime,
                    style: AsodyaTypography.monoStyle(
                      fontSize: 12,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBoardPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required bool compact,
  }) {
    final List<({
      String name,
      Color dot,
      List<(String, String)> cards,
    })> columns = <({
      String name,
      Color dot,
      List<(String, String)> cards,
    })>[
      (
        name: 'To Do',
        dot: tokens.brandPurple,
        cards: const <(String, String)>[
          ('Add keyboard shortcuts', 'Desktop'),
          ('Audit mobile spacing', 'UI'),
        ],
      ),
      (
        name: 'In Progress',
        dot: tokens.brandCyan,
        cards: const <(String, String)>[
          ('Custom date recurrence', 'Engine'),
          ('Public read-only route', 'API'),
        ],
      ),
      (
        name: 'Done',
        dot: tokens.brandGreen,
        cards: const <(String, String)>[
          ('Wildcard SSO handoff', 'Auth'),
          ('Signed Linux tar.gz', 'Release'),
        ],
      ),
    ];

    Widget buildColumn(
      ({String name, Color dot, List<(String, String)> cards}) col,
    ) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: col.dot,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  col.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              Text(
                '${col.cards.length}',
                style: AsodyaTypography.monoStyle(
                  fontSize: 11.5,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          for (int i = 0; i < col.cards.length; i++) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tokens.surfaceL2,
                borderRadius: AsodyaRadius.cardBorder,
                border: Border.all(color: tokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    col.cards[i].$1,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    col.cards[i].$2,
                    style: textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (i < col.cards.length - 1)
              const SizedBox(height: AsodyaSpacing.sm),
          ],
        ],
      );
    }

    return Column(
      key: TasksProductShowcase.viewKey(TasksShowcaseTab.board),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _previewViewHeader(
          tokens,
          textTheme,
          title: 'Launch Board',
          meta: '3 columns',
        ),
        const SizedBox(height: AsodyaSpacing.lg),
        if (compact)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < columns.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AsodyaSpacing.lg),
                buildColumn(columns[i]),
              ],
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (int i = 0; i < columns.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: AsodyaSpacing.lg),
                Expanded(child: buildColumn(columns[i])),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildSchedulesPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    const List<(String, String, String)> schedules = <(String, String, String)>[
      ('Weekly sprint planning', 'Every Monday at 09:00', 'Fixed'),
      ('Tax and compliance filings', 'Jan 20, Mar 4, Jul 26', 'Custom dates'),
      ('Spaced review cycle', 'Day 1, 3, 7, 15, 30', 'Day loop'),
    ];

    return Column(
      key: TasksProductShowcase.viewKey(TasksShowcaseTab.schedules),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _previewViewHeader(
          tokens,
          textTheme,
          title: 'Schedules',
          meta: 'Fixed & irregular',
        ),
        const SizedBox(height: AsodyaSpacing.md),
        for (int i = 0; i < schedules.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, thickness: 1, color: tokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: <Widget>[
                AsodyaIcon(
                  AsodyaIcons.calendar,
                  size: 17,
                  color: tokens.brandCyan,
                ),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        schedules[i].$1,
                        style: textTheme.bodyMedium?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        schedules[i].$2,
                        style: AsodyaTypography.monoStyle(
                          fontSize: 12,
                          color: tokens.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AsodyaSpacing.sm),
                Text(
                  schedules[i].$3,
                  style: textTheme.labelSmall?.copyWith(
                    color: tokens.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGoalsPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
  ) {
    final List<(String, String, double, Color)> goals =
        <(String, String, double, Color)>[
      ('Ship Tasks v3 across 5 platforms', 'Worker', 0.82, tokens.brandPurple),
      ('Run 600 km in 2027', 'Sportsman', 0.65, tokens.brandGreen),
      ('Finish distributed systems notes', 'Personal', 0.50, tokens.brandCyan),
    ];

    return Column(
      key: TasksProductShowcase.viewKey(TasksShowcaseTab.goals),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _previewViewHeader(
          tokens,
          textTheme,
          title: 'Goals',
          meta: 'Linked to focus roles',
        ),
        const SizedBox(height: AsodyaSpacing.md),
        for (int i = 0; i < goals.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, thickness: 1, color: tokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        goals[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AsodyaSpacing.sm),
                    Text(
                      goals[i].$2,
                      style: textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(width: AsodyaSpacing.md),
                    Text(
                      '${(goals[i].$3 * 100).round()}%',
                      style: AsodyaTypography.monoStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: AsodyaRadius.tagBorder,
                  child: LinearProgressIndicator(
                    value: goals[i].$3,
                    minHeight: 5,
                    backgroundColor: tokens.surfaceL2,
                    color: goals[i].$4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _previewViewHeader(
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required String title,
    required String meta,
  }) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: AsodyaSpacing.sm),
        Flexible(
          child: Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ),
      ],
    );
  }
}

class _ShowcaseSwitcherTab extends StatelessWidget {
  const _ShowcaseSwitcherTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final Color indicatorColor =
        tokens.brightness == Brightness.dark
            ? tokens.brandGreen
            : tokens.brandPurple;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? indicatorColor : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? tokens.inkPrimary : tokens.inkMuted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean 4-platform download strip matching `annotations`'s minimal install grid.
class TasksInstallStrip extends StatelessWidget {
  const TasksInstallStrip({
    super.key,
    required this.onNavigateRoute,
  });

  final ValueChanged<String> onNavigateRoute;

  static Key tileKey(DownloadPlatform platform) =>
      ValueKey<String>('tasks_home_install_${platform.name}');

  static const Map<DownloadPlatform, (AsodyaIconData, String)> _meta =
      <DownloadPlatform, (AsodyaIconData, String)>{
    DownloadPlatform.linux: (AsodyaIcons.terminal, 'x86_64 tar.gz'),
    DownloadPlatform.macos: (AsodyaIcons.deviceLaptop, 'macOS dmg installer'),
    DownloadPlatform.android: (AsodyaIcons.deviceMobile, 'Direct apk package'),
    DownloadPlatform.ios: (AsodyaIcons.deviceTablet, 'Direct ipa package'),
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.maxWidth.isFinite
            ? box.maxWidth
            : MediaQuery.sizeOf(context).width;
        final int columns = width >= 920
            ? 4
            : width >= 580
                ? 2
                : 1;
        final double tileWidth =
            (width - (columns - 1) * AsodyaSpacing.lg) / columns;

        return Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            for (final DownloadPlatform platform in DownloadPlatform.values)
              SizedBox(
                width: tileWidth,
                child: _InstallPlatformTile(
                  key: tileKey(platform),
                  icon: _meta[platform]!.$1,
                  title: downloadPlatformTitle(platform),
                  note: _meta[platform]!.$2,
                  onTap: () => onNavigateRoute('/downloads'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InstallPlatformTile extends StatefulWidget {
  const _InstallPlatformTile({
    super.key,
    required this.icon,
    required this.title,
    required this.note,
    required this.onTap,
  });

  final AsodyaIconData icon;
  final String title;
  final String note;
  final VoidCallback onTap;

  @override
  State<_InstallPlatformTile> createState() => _InstallPlatformTileState();
}

class _InstallPlatformTileState extends State<_InstallPlatformTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: '${widget.title} ${widget.note}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ext.motion.effectiveFast,
            curve: ext.motion.standardCurve,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _hovered ? tokens.surfaceL2 : tokens.surfaceL1,
              borderRadius: AsodyaRadius.cardBorder,
              border: Border.all(
                color: _hovered ? tokens.inkMuted : tokens.border,
              ),
            ),
            child: Row(
              children: <Widget>[
                AsodyaIcon(
                  widget.icon,
                  size: 22,
                  color: tokens.inkPrimary,
                ),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        widget.title,
                        style: textTheme.titleSmall?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.note,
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
          ),
        ),
      ),
    );
  }
}

/// Clean flat editorial card (zero colored accent stripes, zero nested boxes,
/// zero bullet lists) matching `annotations`'s minimalist `IllustratedCard`.
class TasksEditorialCard extends StatefulWidget {
  const TasksEditorialCard({
    super.key,
    required this.iconId,
    required this.title,
    required this.body,
    this.iconSize = 44,
    this.onTap,
  });

  final AsodyaCyber3dIconId iconId;
  final String title;
  final String body;
  final double iconSize;
  final VoidCallback? onTap;

  @override
  State<TasksEditorialCard> createState() => _TasksEditorialCardState();
}

class _TasksEditorialCardState extends State<TasksEditorialCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool interactive = widget.onTap != null;

    final Widget card = AnimatedContainer(
      duration: ext.motion.effectiveFast,
      curve: ext.motion.standardCurve,
      transform: Matrix4.translationValues(
        0,
        interactive && _hovered ? -2 : 0,
        0,
      ),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: interactive && _hovered ? tokens.surfaceL2 : tokens.surfaceL1,
        borderRadius: AsodyaRadius.cardBorder,
        border: Border.all(
          color: interactive && _hovered ? tokens.inkMuted : tokens.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TasksCyber3dIcon(
            widget.iconId,
            size: widget.iconSize,
            semanticLabel: widget.title,
          ),
          const SizedBox(height: 20),
          Text(
            widget.title,
            style: textTheme.titleLarge?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.body,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );

    if (!interactive) {
      return card;
    }

    return Semantics(
      button: true,
      label: widget.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: card,
        ),
      ),
    );
  }
}

/// Responsive row of equal-height cards on wide screens, stacked on narrow.
class TasksEditorialCardRow extends StatelessWidget {
  const TasksEditorialCardRow({
    super.key,
    required this.children,
    this.minRowWidth = 680,
  });

  final List<Widget> children;
  final double minRowWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.maxWidth.isFinite
            ? box.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (width < minRowWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AsodyaSpacing.lg),
                children[i],
              ],
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: AsodyaSpacing.lg),
                Expanded(child: children[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}
