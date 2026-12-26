/// Progressive To-Do & Horizon Views (`Today`, `This Week`, `This Month`,
/// `Semester`, `This Year` + Smart Views) powered by `RecurrenceEngine` and
/// `TasksController`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/task_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Main daily To-Do and planning horizons view inside `AsodyaWorkspaceShell`.
class TasksHorizonListView extends StatefulWidget {
  const TasksHorizonListView({
    super.key,
    required this.workspaceId,
    required this.tasksController,
    required this.onInspectTask,
  });

  static const Key quickAddInputKey =
      ValueKey<String>('tasks_workspace_quick_add_input');
  static const Key quickAddButtonKey =
      ValueKey<String>('tasks_workspace_quick_add_button');

  static Key horizonChipKey(TaskHorizon horizon) =>
      ValueKey<String>('tasks_horizon_${horizon.value}');

  static Key smartViewChipKey(SmartView view) =>
      ValueKey<String>('tasks_smart_view_${view.value}');

  final String workspaceId;
  final TasksController tasksController;
  final ValueChanged<TaskSummary> onInspectTask;

  @override
  State<TasksHorizonListView> createState() => _TasksHorizonListViewState();
}

class _TasksHorizonListViewState extends State<TasksHorizonListView> {
  final TextEditingController _quickAddController = TextEditingController();
  final Set<String> _expandedSubtasks = <String>{};
  bool _creating = false;

  static const List<TaskHorizon> _primaryHorizons = <TaskHorizon>[
    TaskHorizon.day,
    TaskHorizon.week,
    TaskHorizon.month,
    TaskHorizon.semester,
    TaskHorizon.year,
  ];

  static const List<SmartView> _primarySmartViews = <SmartView>[
    SmartView.myDay,
    SmartView.important,
    SmartView.planned,
    SmartView.inbox,
    SmartView.completed,
  ];

  @override
  void dispose() {
    _quickAddController.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd() async {
    final String title = _quickAddController.text.trim();
    if (title.isEmpty || _creating) {
      return;
    }
    setState(() => _creating = true);
    try {
      final TaskHorizon? activeHorizon = widget.tasksController.activeHorizon;
      final String? horizonKey = widget.tasksController.activeHorizonKey;
      final SmartView smartView = widget.tasksController.activeSmartView;
      final DateTime nowUtc = DateTime.now().toUtc();

      await widget.tasksController.createTask(
        widget.workspaceId,
        CreateTaskRequest(
          title: title,
          isImportant: smartView == SmartView.important ? true : null,
          myDayDate: smartView == SmartView.myDay
              ? RecurrenceEngine.horizonKeyFor(TaskHorizon.day, nowUtc)
              : null,
          horizon: activeHorizon,
          horizonKey: horizonKey,
        ),
      );
      if (mounted) {
        _quickAddController.clear();
      }
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  Future<void> _toggleSubtasks(TaskSummary task) async {
    if (_expandedSubtasks.contains(task.id)) {
      setState(() => _expandedSubtasks.remove(task.id));
      return;
    }
    setState(() => _expandedSubtasks.add(task.id));
    await widget.tasksController.loadSubtasks(
      task.id,
      workspaceId: widget.workspaceId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.tasksController,
      builder: (BuildContext context, Widget? _) {
        final TasksController ctrl = widget.tasksController;
        final TaskHorizon? activeHorizon = ctrl.activeHorizon;
        final HorizonDateRange? horizonRange = activeHorizon == null
            ? null
            : RecurrenceEngine.dateRangeForHorizon(
                activeHorizon,
                DateTime.now().toUtc(),
              );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AsodyaSpacing.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Horizon & Smart View filters.
                  Text(
                    'Planning Horizons',
                    style: textTheme.labelMedium?.copyWith(
                      color: tokens.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.xs),
                  Wrap(
                    spacing: AsodyaSpacing.xs,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      for (final TaskHorizon h in _primaryHorizons)
                        AsodyaButton(
                          key: TasksHorizonListView.horizonChipKey(h),
                          label: taskHorizonLabel(h),
                          size: AsodyaButtonSize.small,
                          variant: activeHorizon == h
                              ? AsodyaButtonVariant.primary
                              : AsodyaButtonVariant.secondary,
                          onPressed: () => ctrl.loadHorizonView(
                            h,
                            workspaceId: widget.workspaceId,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  Wrap(
                    spacing: AsodyaSpacing.xs,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      for (final SmartView sv in _primarySmartViews)
                        AsodyaBadge(
                          key: TasksHorizonListView.smartViewChipKey(sv),
                          label: smartViewLabel(sv),
                          tone: activeHorizon == null &&
                                  ctrl.activeSmartView == sv
                              ? AsodyaBadgeTone.info
                              : AsodyaBadgeTone.neutral,
                          accentEdge: activeHorizon == null &&
                                  ctrl.activeSmartView == sv
                              ? AsodyaAccentEdge.bottom
                              : null,
                          onTap: () => ctrl.loadSmartView(
                            sv,
                            workspaceId: widget.workspaceId,
                            referenceDate: DateTime.now().toUtc(),
                          ),
                        ),
                    ],
                  ),
                  if (horizonRange != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    Wrap(
                      spacing: AsodyaSpacing.sm,
                      runSpacing: AsodyaSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        AsodyaBadge(
                          label: horizonRange.horizonKey,
                          tone: AsodyaBadgeTone.info,
                        ),
                        Text(
                          '${formatUtcDateYmd(horizonRange.start)} to ${formatUtcDateYmd(horizonRange.end)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: AsodyaSpacing.lg),

                  // Quick-add bar (bounded intrinsic width).
                  AsodyaCard(
                    maxWidth: 880,
                    accentEdge: AsodyaAccentEdge.left,
                    accentColor: tokens.brandPurple,
                    padding: const EdgeInsets.all(AsodyaSpacing.md),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: TasksHorizonListView.quickAddInputKey,
                            controller: _quickAddController,
                            decoration: const InputDecoration(
                              hintText: 'Add a task quickly...',
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            onSubmitted: (_) => _submitQuickAdd(),
                          ),
                        ),
                        const SizedBox(width: AsodyaSpacing.sm),
                        AsodyaButton(
                          key: TasksHorizonListView.quickAddButtonKey,
                          label: 'Add Task',
                          size: AsodyaButtonSize.small,
                          loading: _creating,
                          leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
                          onPressed: _submitQuickAdd,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AsodyaSpacing.lg),

                  if (ctrl.errorMessage != null) ...<Widget>[
                    AsodyaBadge(
                      label: ctrl.errorMessage!,
                      tone: AsodyaBadgeTone.danger,
                      accentEdge: AsodyaAccentEdge.left,
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                  ],

                  if (ctrl.isLoading && ctrl.tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (ctrl.tasks.isEmpty)
                    AsodyaEmptyState(
                      state: AsodyaVisualState.emptyTasks,
                      title: 'No tasks in this view yet',
                      body:
                          'Add your first task above or switch to another horizon filter.',
                      primaryActionLabel: 'Refresh Tasks',
                      onPrimaryAction: () {
                        if (activeHorizon != null) {
                          ctrl.loadHorizonView(
                            activeHorizon,
                            workspaceId: widget.workspaceId,
                          );
                        } else {
                          ctrl.loadSmartView(
                            ctrl.activeSmartView,
                            workspaceId: widget.workspaceId,
                          );
                        }
                      },
                    )
                  else ...<Widget>[
                    for (final TaskSummary task in ctrl.tasks) ...<Widget>[
                      TaskSummaryCard(
                        task: task,
                        selected: ctrl.selectedTask?.id == task.id,
                        subtaskCount: ctrl.subtasksFor(task.id).length,
                        subtasksExpanded: _expandedSubtasks.contains(task.id),
                        onTap: () => widget.onInspectTask(task),
                        onToggleComplete: () => ctrl.toggleTaskCompleted(task),
                        onToggleImportant: () => ctrl.updateTask(
                          task.id,
                          UpdateTaskRequest(
                            isImportant: !task.isImportant,
                            revision: task.revision,
                          ),
                        ),
                        onToggleSubtasks: () => _toggleSubtasks(task),
                      ),
                      if (_expandedSubtasks.contains(task.id))
                        Padding(
                          padding: const EdgeInsets.only(
                            left: AsodyaSpacing.xl,
                            top: AsodyaSpacing.xs,
                            bottom: AsodyaSpacing.sm,
                          ),
                          child: _buildSubtasksPreview(
                            context,
                            tokens,
                            ctrl,
                            ctrl.subtasksFor(task.id),
                          ),
                        ),
                      const SizedBox(height: AsodyaSpacing.sm),
                    ],
                    if (ctrl.hasMore)
                      Center(
                        child: AsodyaButton(
                          label: 'Load More',
                          variant: AsodyaButtonVariant.secondary,
                          onPressed: () =>
                              ctrl.loadMore(workspaceId: widget.workspaceId),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubtasksPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TasksController ctrl,
    List<TaskSummary> subtasks,
  ) {
    if (subtasks.isEmpty) {
      return Text(
        'No subtasks yet. Open the task inspector to add subtasks.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.inkMuted,
            ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final TaskSummary sub in subtasks)
          Padding(
            padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
            child: TaskSummaryCard(
              task: sub,
              compact: true,
              onTap: () => widget.onInspectTask(sub),
              onToggleComplete: () => ctrl.toggleTaskCompleted(sub),
            ),
          ),
      ],
    );
  }
}
