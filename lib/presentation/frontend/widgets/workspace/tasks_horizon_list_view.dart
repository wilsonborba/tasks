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

/// Main daily To-Do and planning horizons view inside `AsodyaWorkspaceShell`
/// upgraded to `AS3.DASHBOARD.v2` (`AsodyaWorkspaceHeader`, `AsodyaMetricStrip`,
/// `AsodyaFilterBar`, `AsodyaWorkspaceCard`, and `AsodyaPaginationBar`).
enum _HorizonStatusFilter { all, open, completed }

class TasksHorizonListView extends StatefulWidget {
  const TasksHorizonListView({
    super.key,
    required this.workspaceId,
    required this.tasksController,
    required this.onInspectTask,
    this.planningController,
    this.searchQuery = '',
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
  final PlanningController? planningController;
  final String searchQuery;
  final ValueChanged<TaskSummary> onInspectTask;

  @override
  State<TasksHorizonListView> createState() => _TasksHorizonListViewState();
}

class _TasksHorizonListViewState extends State<TasksHorizonListView> {
  static const int _pageSize = 10;

  final TextEditingController _quickAddController = TextEditingController();
  final Set<String> _expandedSubtasks = <String>{};
  _HorizonStatusFilter _statusFilter = _HorizonStatusFilter.all;
  int _page = 0;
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

  List<TaskSummary> _applyFilters(List<TaskSummary> source) {
    final String q = widget.searchQuery.trim().toLowerCase();
    return source
        .where((TaskSummary t) {
          if (_statusFilter == _HorizonStatusFilter.open && t.isCompleted) {
            return false;
          }
          if (_statusFilter == _HorizonStatusFilter.completed &&
              !t.isCompleted) {
            return false;
          }
          if (q.isNotEmpty) {
            final String hay =
                '${t.title} ${t.taskKey ?? ''} ${t.ownerAppId}'.toLowerCase();
            if (!hay.contains(q)) {
              return false;
            }
          }
          return true;
        })
        .toList(growable: false);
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
      listenable: Listenable.merge(<Listenable>[
        widget.tasksController,
        if (widget.planningController != null) widget.planningController!,
      ]),
      builder: (BuildContext context, Widget? _) {
        final TasksController ctrl = widget.tasksController;
        final TaskHorizon? activeHorizon = ctrl.activeHorizon;
        final HorizonDateRange? horizonRange = activeHorizon == null
            ? null
            : RecurrenceEngine.dateRangeForHorizon(
                activeHorizon,
                DateTime.now().toUtc(),
              );
        final List<TaskSummary> allTasks = ctrl.tasks;
        final List<TaskSummary> filtered = _applyFilters(allTasks);
        final int totalPages =
            filtered.isEmpty ? 1 : ((filtered.length - 1) ~/ _pageSize) + 1;
        final int safePage = _page.clamp(0, totalPages - 1);
        final int startIndex = safePage * _pageSize;
        final int endIndex =
            (startIndex + _pageSize) > filtered.length
                ? filtered.length
                : startIndex + _pageSize;
        final List<TaskSummary> paged =
            filtered.isEmpty
                ? const <TaskSummary>[]
                : filtered.sublist(startIndex, endIndex);

        final int openCount =
            allTasks.where((TaskSummary t) => !t.isCompleted).length;
        final int completedCount = allTasks.length - openCount;
        final int importantCount =
            allTasks.where((TaskSummary t) => t.isImportant).length;
        final int goalsCount = widget.planningController?.goals.length ?? 0;

        final String headingTitle =
            activeHorizon != null
                ? '${taskHorizonLabel(activeHorizon)} Horizon'
                : smartViewLabel(ctrl.activeSmartView);
        final String headingSubtitle =
            horizonRange != null
                ? '${horizonRange.horizonKey}: ${formatUtcDateYmd(horizonRange.start)} to ${formatUtcDateYmd(horizonRange.end)}'
                : 'Capture daily checklists fast or step cleanly into Horizons and Projects.';
        final double viewportWidth = MediaQuery.sizeOf(context).width;
        final bool isMobile = AsodyaSpacing.isMobile(viewportWidth);

        return SingleChildScrollView(
          padding: EdgeInsets.all(
            isMobile ? AsodyaSpacing.md : AsodyaSpacing.lg,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AsodyaWorkspaceHeader(
                    title: headingTitle,
                    subtitle: isMobile ? null : headingSubtitle,
                    countLabel: '${filtered.length} tasks',
                    countTone: AsodyaBadgeTone.info,
                    bottomSpacing:
                        isMobile ? AsodyaSpacing.sm : AsodyaSpacing.md,
                    actions: <Widget>[
                      AsodyaButton(
                        label: 'Refresh',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.secondary,
                        leading: const AsodyaIcon(AsodyaIcons.refresh, size: 14),
                        onPressed: () {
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
                      ),
                    ],
                  ),

                  // Metric strip (compactBreakpoint 920 + width >= 920 icon guard).
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints box) {
                      final bool showIcon = box.maxWidth >= 920;
                      return AsodyaMetricStrip(
                        compactBreakpoint: 920.0,
                        tiles: <AsodyaMetricTile>[
                          AsodyaMetricTile(
                            label: 'Open',
                            value: '$openCount',
                            hint: 'Active items',
                            icon: showIcon ? AsodyaIcons.target : null,
                            accentEdge: AsodyaAccentEdge.left,
                            accentColor: tokens.brandCyan,
                            maxWidth: null,
                            onTap: () => setState(() {
                              _statusFilter = _HorizonStatusFilter.open;
                              _page = 0;
                            }),
                          ),
                          AsodyaMetricTile(
                            label: 'Important',
                            value: '$importantCount',
                            hint: 'Starred priority',
                            icon: showIcon ? AsodyaIcons.starFilled : null,
                            accentEdge: AsodyaAccentEdge.left,
                            accentColor: tokens.brandPurple,
                            maxWidth: null,
                            onTap: () => ctrl.loadSmartView(
                              SmartView.important,
                              workspaceId: widget.workspaceId,
                            ),
                          ),
                          AsodyaMetricTile(
                            label: 'Completed',
                            value: '$completedCount',
                            hint: 'Finished',
                            icon: showIcon ? AsodyaIcons.checkCircle : null,
                            accentEdge: AsodyaAccentEdge.left,
                            accentColor: tokens.brandGreen,
                            maxWidth: null,
                            onTap: () => setState(() {
                              _statusFilter = _HorizonStatusFilter.completed;
                              _page = 0;
                            }),
                          ),
                          AsodyaMetricTile(
                            label: 'Goals',
                            value: '$goalsCount',
                            hint: 'Linked targets',
                            icon: showIcon ? AsodyaIcons.target : null,
                            accentEdge: AsodyaAccentEdge.left,
                            accentColor: tokens.brandPurple,
                            maxWidth: null,
                          ),
                        ],
                      );
                    },
                  ),

                  SizedBox(
                    height: isMobile ? AsodyaSpacing.sm : AsodyaSpacing.md,
                  ),

                  // Horizon & Smart View filters + Annotations status filter bar.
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
                  const SizedBox(height: AsodyaSpacing.sm),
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
                  const SizedBox(height: AsodyaSpacing.sm),
                  AsodyaFilterBar<_HorizonStatusFilter>(
                    options: <AsodyaFilterOption<_HorizonStatusFilter>>[
                      AsodyaFilterOption<_HorizonStatusFilter>(
                        value: _HorizonStatusFilter.all,
                        label: 'All',
                        count: allTasks.length,
                      ),
                      AsodyaFilterOption<_HorizonStatusFilter>(
                        value: _HorizonStatusFilter.open,
                        label: 'Open',
                        count: openCount,
                      ),
                      AsodyaFilterOption<_HorizonStatusFilter>(
                        value: _HorizonStatusFilter.completed,
                        label: 'Completed',
                        count: completedCount,
                      ),
                    ],
                    selectedValue: _statusFilter,
                    onSelected: (_HorizonStatusFilter next) => setState(() {
                      _statusFilter = next;
                      _page = 0;
                    }),
                  ),

                  SizedBox(
                    height: isMobile ? AsodyaSpacing.sm : AsodyaSpacing.lg,
                  ),

                  // Quick-add bar (bounded intrinsic width).
                  AsodyaCard(
                    maxWidth: 960,
                    accentEdge: AsodyaAccentEdge.left,
                    accentColor: tokens.brandPurple,
                    padding: EdgeInsets.all(
                      isMobile ? AsodyaSpacing.sm : AsodyaSpacing.md,
                    ),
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

                  SizedBox(
                    height: isMobile ? AsodyaSpacing.sm : AsodyaSpacing.lg,
                  ),

                  if (ctrl.errorMessage != null) ...<Widget>[
                    AsodyaBadge(
                      label: ctrl.errorMessage!,
                      tone: AsodyaBadgeTone.danger,
                      accentEdge: AsodyaAccentEdge.left,
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                  ],

                  if (ctrl.isLoading && allTasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (filtered.isEmpty)
                    AsodyaEmptyState(
                      state: allTasks.isNotEmpty
                          ? AsodyaVisualState.emptySearch
                          : AsodyaVisualState.emptyTasks,
                      title: allTasks.isNotEmpty
                          ? 'No matching tasks'
                          : 'No tasks in this view yet',
                      body: allTasks.isNotEmpty
                          ? 'Clear your active status or search filters.'
                          : 'Add your first task above or switch to another horizon filter.',
                      primaryActionLabel:
                          allTasks.isNotEmpty ? 'Reset Filter' : 'Refresh Tasks',
                      onPrimaryAction: () {
                        if (allTasks.isNotEmpty) {
                          setState(() {
                            _statusFilter = _HorizonStatusFilter.all;
                            _page = 0;
                          });
                        } else if (activeHorizon != null) {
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
                    for (final TaskSummary task in paged) ...<Widget>[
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
                    const SizedBox(height: AsodyaSpacing.sm),
                    AsodyaPaginationBar(
                      page: safePage,
                      totalPages: totalPages,
                      summaryText:
                          'Showing ${startIndex + 1}-$endIndex of ${filtered.length} tasks',
                      onPageChanged: (int next) => setState(() => _page = next),
                    ),
                    if (ctrl.hasMore) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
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
