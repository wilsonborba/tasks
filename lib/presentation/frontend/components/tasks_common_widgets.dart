/// Shared presentation components for Tasks public pages and workspace views.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/task_models.dart';
import '../handlers/tasks_ui_formatters.dart';

/// Bounded section header with optional eyebrow badge and trailing action.
class TasksSectionHeader extends StatelessWidget {
  const TasksSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Widget copyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (eyebrow != null) ...<Widget>[
          AsodyaBadge(
            label: eyebrow!,
            tone: AsodyaBadgeTone.info,
            accentEdge: AsodyaAccentEdge.left,
          ),
          const SizedBox(height: AsodyaSpacing.sm),
        ],
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(
            color: ext.colors.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            subtitle!,
            style: textTheme.bodyMedium?.copyWith(
              color: ext.colors.inkMuted,
            ),
          ),
        ],
      ],
    );

    if (trailing == null) {
      return copyColumn;
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stack = constraints.maxWidth.isFinite &&
            constraints.maxWidth < 520;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              copyColumn,
              const SizedBox(height: AsodyaSpacing.md),
              trailing!,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: copyColumn),
            const SizedBox(width: AsodyaSpacing.md),
            trailing!,
          ],
        );
      },
    );
  }
}

/// Copyable monospace command or SHA-256 verification box.
class CommandCopyBox extends StatelessWidget {
  const CommandCopyBox({
    super.key,
    required this.label,
    required this.value,
    this.copyMessage = 'Copied to clipboard.',
  });

  final String label;
  final String value;
  final String copyMessage;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: tokens.inkMuted,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AsodyaSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AsodyaSpacing.md,
            vertical: AsodyaSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: tokens.surfaceL2,
            borderRadius: AsodyaRadius.controlBorder,
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: SelectableText(
                  value,
                  style: AsodyaTypography.monoStyle(
                    fontSize: 12,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              AsodyaButton(
                label: 'Copy',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.copy, size: 14),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(copyMessage)),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Calm Fluent/Carbon task card with sharp `0px` left accent stripe (`AS3.RULE.02`).
class TaskSummaryCard extends StatelessWidget {
  const TaskSummaryCard({
    super.key,
    required this.task,
    this.selected = false,
    this.subtaskCount = 0,
    this.onTap,
    this.onToggleComplete,
    this.onToggleImportant,
    this.onToggleSubtasks,
    this.subtasksExpanded = false,
    this.compact = false,
  });

  final TaskSummary task;
  final bool selected;
  final int subtaskCount;
  final VoidCallback? onTap;
  final VoidCallback? onToggleComplete;
  final VoidCallback? onToggleImportant;
  final VoidCallback? onToggleSubtasks;
  final bool subtasksExpanded;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color stripeColor = taskStatusAccentColor(task.status, tokens);

    return AsodyaCard(
      maxWidth: null,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: stripeColor,
      borderColor: selected ? tokens.brandPurple : tokens.border,
      elevated: selected,
      padding: EdgeInsets.all(compact ? AsodyaSpacing.md : AsodyaSpacing.lg),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: task.isCompleted,
              activeColor: tokens.brandGreen,
              checkColor: tokens.onBrandGreen,
              side: BorderSide(color: tokens.border, width: 1.5),
              onChanged: onToggleComplete == null
                  ? null
                  : (bool? _) => onToggleComplete!(),
            ),
          ),
          const SizedBox(width: AsodyaSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    if (task.taskKey != null) ...<Widget>[
                      Text(
                        task.taskKey!,
                        style: AsodyaTypography.monoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tokens.brandCyan,
                        ),
                      ),
                      const SizedBox(width: AsodyaSpacing.sm),
                    ],
                    Expanded(
                      child: AsodyaTruncatedText(
                        task.title,
                        style: textTheme.titleSmall?.copyWith(
                          color: task.isCompleted
                              ? tokens.inkMuted
                              : tokens.inkPrimary,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AsodyaSpacing.sm),
                Wrap(
                  spacing: AsodyaSpacing.xs,
                  runSpacing: AsodyaSpacing.xs,
                  children: <Widget>[
                    AsodyaBadge(
                      label: taskStatusLabel(task.status),
                      tone: taskStatusTone(task.status),
                    ),
                    if (task.taskKind == TaskKind.workItem)
                      const AsodyaBadge(
                        label: 'Work Item',
                        tone: AsodyaBadgeTone.neutral,
                      ),
                    if (task.priority > 0)
                      AsodyaBadge(
                        label: taskPriorityLabel(task.priority),
                        tone: taskPriorityTone(task.priority),
                      ),
                    if (task.horizon != null)
                      AsodyaBadge(
                        label: task.horizonKey ?? taskHorizonLabel(task.horizon!),
                        tone: AsodyaBadgeTone.info,
                      ),
                    if (task.dueDate != null || task.nextDueAt != null)
                      AsodyaBadge(
                        label: formatShortIsoDate(
                          task.nextDueAt ?? task.dueDate,
                        ),
                        tone: AsodyaBadgeTone.neutral,
                        leading: const AsodyaIcon(AsodyaIcons.calendar, size: 12),
                      ),
                    if (task.isPublic)
                      const AsodyaBadge(
                        label: 'Public',
                        tone: AsodyaBadgeTone.warning,
                        leading: AsodyaIcon(AsodyaIcons.globe, size: 12),
                      ),
                    if (task.ownerAppId != 'tasks')
                      AsodyaBadge(
                        label: task.ownerAppId,
                        tone: AsodyaBadgeTone.neutral,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onToggleSubtasks != null)
            IconButton(
              tooltip: subtasksExpanded ? 'Hide subtasks' : 'Show subtasks',
              visualDensity: VisualDensity.compact,
              onPressed: onToggleSubtasks,
              icon: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AsodyaIcon(
                    subtasksExpanded
                        ? AsodyaIcons.chevronDown
                        : AsodyaIcons.chevronRight,
                    size: 15,
                    color: tokens.inkMuted,
                  ),
                  if (subtaskCount > 0) ...<Widget>[
                    const SizedBox(width: 2),
                    Text(
                      '$subtaskCount',
                      style: textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (onToggleImportant != null)
            IconButton(
              tooltip: task.isImportant
                  ? 'Remove from Important'
                  : 'Mark Important',
              visualDensity: VisualDensity.compact,
              onPressed: onToggleImportant,
              icon: AsodyaIcon(
                task.isImportant ? AsodyaIcons.starFilled : AsodyaIcons.star,
                size: 16,
                color: task.isImportant ? tokens.brandPurple : tokens.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}

/// Live interactive feature preview rendered on the public `/` Home route.
///
/// Visitors can switch between Simple To-Do, Horizons, Kanban, and Goals
/// without signing in.
class InteractiveFeaturePreview extends StatefulWidget {
  const InteractiveFeaturePreview({super.key});

  static const Key quickAddInputKey =
      ValueKey<String>('tasks_preview_quick_add_input');
  static const Key quickAddButtonKey =
      ValueKey<String>('tasks_preview_quick_add_button');

  @override
  State<InteractiveFeaturePreview> createState() =>
      _InteractiveFeaturePreviewState();
}

class _PreviewItem {
  _PreviewItem({
    required this.title,
    required this.horizon,
    required this.status,
    required this.role,
    this.completed = false,
  });

  final String title;
  final String horizon;
  TaskStatus status;
  final String role;
  bool completed;
}

class _InteractiveFeaturePreviewState extends State<InteractiveFeaturePreview> {
  int _activeTab = 0;
  String _selectedHorizon = 'Today';
  final TextEditingController _inputController = TextEditingController();

  final List<_PreviewItem> _items = <_PreviewItem>[
    _PreviewItem(
      title: 'Review sprint architecture notes',
      horizon: 'Today',
      status: TaskStatus.inProgress,
      role: 'Worker',
    ),
    _PreviewItem(
      title: 'Plan Saturday 10 km trail run',
      horizon: 'This Week',
      status: TaskStatus.todo,
      role: 'Sportsman',
    ),
    _PreviewItem(
      title: 'Book family anniversary dinner',
      horizon: 'This Month',
      status: TaskStatus.todo,
      role: 'Husband',
    ),
    _PreviewItem(
      title: 'Complete distributed systems module',
      horizon: 'Semester',
      status: TaskStatus.completed,
      role: 'Student',
      completed: true,
    ),
  ];

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _addPreviewTask() {
    final String text = _inputController.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() {
      _items.insert(
        0,
        _PreviewItem(
          title: text,
          horizon: _selectedHorizon,
          status: TaskStatus.todo,
          role: 'Personal',
        ),
      );
      _inputController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    const List<String> tabLabels = <String>[
      'Simple To-Do',
      'Horizons',
      'Kanban',
      'Roles and Goals',
    ];

    return AsodyaCard(
      maxWidth: 680,
      accentEdge: AsodyaAccentEdge.top,
      accentColor: tokens.brandCyan,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaIcon(
                AsodyaIcons.dashboard,
                size: 18,
                color: tokens.brandCyan,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  'Interactive Workspace Preview',
                  style: textTheme.titleMedium?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const AsodyaBadge(
                label: 'Live Sandbox',
                tone: AsodyaBadgeTone.success,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (int i = 0; i < tabLabels.length; i++)
                AsodyaButton(
                  label: tabLabels[i],
                  size: AsodyaButtonSize.small,
                  variant: _activeTab == i
                      ? AsodyaButtonVariant.primary
                      : AsodyaButtonVariant.secondary,
                  onPressed: () => setState(() => _activeTab = i),
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          if (_activeTab == 0) _buildTodoPreview(context, tokens),
          if (_activeTab == 1) _buildHorizonPreview(context, tokens),
          if (_activeTab == 2) _buildKanbanPreview(context, tokens),
          if (_activeTab == 3) _buildGoalsPreview(context, tokens),
        ],
      ),
    );
  }

  Widget _buildTodoPreview(BuildContext context, AsodyaColorTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: InteractiveFeaturePreview.quickAddInputKey,
                controller: _inputController,
                decoration: const InputDecoration(
                  hintText: 'Try adding a sample task...',
                  isDense: true,
                ),
                onSubmitted: (_) => _addPreviewTask(),
              ),
            ),
            const SizedBox(width: AsodyaSpacing.sm),
            AsodyaButton(
              key: InteractiveFeaturePreview.quickAddButtonKey,
              label: 'Add',
              size: AsodyaButtonSize.small,
              leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
              onPressed: _addPreviewTask,
            ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.md),
        for (final _PreviewItem item in _items.take(4))
          Padding(
            padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
            child: InkWell(
              onTap: () => setState(() {
                item.completed = !item.completed;
                item.status =
                    item.completed ? TaskStatus.completed : TaskStatus.todo;
              }),
              borderRadius: AsodyaRadius.controlBorder,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AsodyaSpacing.xs,
                  vertical: AsodyaSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    Checkbox(
                      value: item.completed,
                      activeColor: tokens.brandGreen,
                      checkColor: tokens.onBrandGreen,
                      onChanged: (bool? next) => setState(() {
                        item.completed = next ?? false;
                        item.status = item.completed
                            ? TaskStatus.completed
                            : TaskStatus.todo;
                      }),
                    ),
                    Expanded(
                      child: AsodyaTruncatedText(
                        item.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: item.completed
                                  ? tokens.inkMuted
                                  : tokens.inkPrimary,
                              decoration: item.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                    ),
                    const SizedBox(width: AsodyaSpacing.sm),
                    AsodyaBadge(
                      label: item.horizon,
                      tone: AsodyaBadgeTone.info,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHorizonPreview(BuildContext context, AsodyaColorTokens tokens) {
    const List<String> horizons = <String>[
      'Today',
      'This Week',
      'This Month',
      'Semester',
    ];
    final List<_PreviewItem> filtered = _items
        .where((_PreviewItem item) => item.horizon == _selectedHorizon)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AsodyaSpacing.xs,
          runSpacing: AsodyaSpacing.xs,
          children: <Widget>[
            for (final String h in horizons)
              AsodyaBadge(
                label: h,
                tone: _selectedHorizon == h
                    ? AsodyaBadgeTone.info
                    : AsodyaBadgeTone.neutral,
                accentEdge:
                    _selectedHorizon == h ? AsodyaAccentEdge.bottom : null,
                onTap: () => setState(() => _selectedHorizon = h),
              ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.md),
        if (filtered.isEmpty)
          Text(
            'No preview tasks in $_selectedHorizon.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.inkMuted,
                ),
          )
        else
          for (final _PreviewItem item in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
              child: Row(
                children: <Widget>[
                  AsodyaIcon(
                    taskStatusIcon(item.status),
                    size: 16,
                    color: taskStatusAccentColor(item.status, tokens),
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  Expanded(
                    child: Text(
                      item.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: tokens.inkPrimary,
                          ),
                    ),
                  ),
                  AsodyaBadge(
                    label: item.role,
                    tone: AsodyaBadgeTone.neutral,
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildKanbanPreview(BuildContext context, AsodyaColorTokens tokens) {
    final List<TaskStatus> columns = <TaskStatus>[
      TaskStatus.todo,
      TaskStatus.inProgress,
      TaskStatus.completed,
    ];
    return Wrap(
      spacing: AsodyaSpacing.sm,
      runSpacing: AsodyaSpacing.sm,
      children: <Widget>[
        for (final TaskStatus col in columns)
          Container(
            width: 196,
            padding: const EdgeInsets.all(AsodyaSpacing.sm),
            decoration: BoxDecoration(
              color: tokens.surfaceL2,
              borderRadius: AsodyaRadius.cardBorder,
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AsodyaBadge(
                  label: taskStatusLabel(col),
                  tone: taskStatusTone(col),
                ),
                const SizedBox(height: AsodyaSpacing.sm),
                for (final _PreviewItem item
                    in _items.where((_PreviewItem i) => i.status == col))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.inkPrimary,
                          ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGoalsPreview(BuildContext context, AsodyaColorTokens tokens) {
    const List<(String, String, double)> sampleGoals = <(String, String, double)>[
      ('Ship Tasks Multi-Platform', 'Worker', 0.80),
      ('Run 600 km This Year', 'Sportsman', 0.65),
      ('Plan Two Family Trips', 'Husband', 0.50),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (String goal, String role, double progress) in sampleGoals)
          Padding(
            padding: const EdgeInsets.only(bottom: AsodyaSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        goal,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: tokens.inkPrimary,
                            ),
                      ),
                    ),
                    AsodyaBadge(label: role, tone: AsodyaBadgeTone.info),
                  ],
                ),
                const SizedBox(height: AsodyaSpacing.xs),
                ClipRRect(
                  borderRadius: AsodyaRadius.tagBorder,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: tokens.surfaceL2,
                    color: tokens.brandPurple,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
