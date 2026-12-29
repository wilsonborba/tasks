/// Progressive To-Do & Horizon Views (`Today`, `This Week`, `This Month`,
/// `Semester`, `This Year` + Smart Views) powered by `RecurrenceEngine` and
/// `TasksController`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../domain/models/planning_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/task_structured_filter_bar.dart';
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
    this.filterWorkspaceId,
    this.workspacesController,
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
  final String? filterWorkspaceId;
  final WorkspacesController? workspacesController;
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
  TaskStaticFilter _staticFilter = const TaskStaticFilter();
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
    SmartView.all,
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

  @override
  void didUpdateWidget(covariant TasksHorizonListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterWorkspaceId != widget.filterWorkspaceId &&
        widget.filterWorkspaceId != null &&
        _staticFilter.workspaceId != null) {
      _staticFilter = _staticFilter.copyWith(
        clearWorkspaceId: true,
        clearProjectId: true,
        clearListId: true,
      );
      _page = 0;
    }
  }

  String? _containerLabelFor(TaskSummary task) {
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null) return null;
    final Project? proj = task.projectId == null
        ? null
        : wsCtrl.allProjects
            .where((Project p) => p.id == task.projectId)
            .firstOrNull;
    final TaskList? list = task.listId == null
        ? null
        : wsCtrl.allLists
            .where((TaskList l) => l.id == task.listId)
            .firstOrNull;
    if (proj != null && list != null) {
      return '${proj.name} / ${list.name}';
    }
    if (proj != null) return proj.name;
    if (list != null) return list.name;
    return null;
  }

  String? _roleLabelFor(TaskSummary task, Map<String, TaskSummary> allById) {
    final PlanningController? planning = widget.planningController;
    if (planning == null) return null;
    final ({UserRole role, RoleTargetType source})? eff =
        planning.effectiveRoleForTask(task, taskById: allById);
    return eff?.role.name;
  }

  bool _matchesSingleTask(
    TaskSummary t, {
    required Map<String, TaskSummary> allById,
    required String normalizedQuery,
  }) {
    if (widget.filterWorkspaceId != null &&
        t.workspaceId != widget.filterWorkspaceId) {
      return false;
    }
    if (_statusFilter == _HorizonStatusFilter.open && t.isCompleted) {
      return false;
    }
    if (_statusFilter == _HorizonStatusFilter.completed && !t.isCompleted) {
      return false;
    }
    if (!_staticFilter.matches(
      t,
      allTasksById: allById,
      planningController: widget.planningController,
    )) {
      return false;
    }
    if (normalizedQuery.isNotEmpty) {
      final String hay =
          '${t.title} ${t.taskKey ?? ''} ${t.ownerAppId}'.toLowerCase();
      if (!hay.contains(normalizedQuery)) {
        return false;
      }
    }
    return true;
  }

  List<TaskSummary> _applyFilters(
    List<TaskSummary> source,
    TasksController ctrl,
  ) {
    final String q = widget.searchQuery.trim().toLowerCase();
    final Map<String, TaskSummary> allById = ctrl.allTasksById;
    final bool flatSubtasks = _staticFilter.includeSubtasks;
    final List<TaskSummary> loadedPool = ctrl.allLoadedTasks;

    if (flatSubtasks) {
      return loadedPool
          .where(
            (TaskSummary t) => _matchesSingleTask(
              t,
              allById: allById,
              normalizedQuery: q,
            ),
          )
          .toList(growable: false);
    }

    // Grouped mode: evaluate every loaded task (including subtasks) against all
    // structured facets. If a subtask matches while its parent does not (for
    // example, Completed subtask under an Open parent), surface the subtask
    // directly so completed and filtered subtasks are never silently hidden.
    final Set<String> directMatchIds = <String>{};
    for (final TaskSummary t in loadedPool) {
      if (_matchesSingleTask(t, allById: allById, normalizedQuery: q)) {
        directMatchIds.add(t.id);
      }
    }

    final List<TaskSummary> results = <TaskSummary>[];
    final Set<String> includedIds = <String>{};

    // Preserve server order for top-level tasks first.
    for (final TaskSummary t in source) {
      if (widget.filterWorkspaceId != null &&
          t.workspaceId != widget.filterWorkspaceId) {
        continue;
      }
      final bool selfMatches = directMatchIds.contains(t.id);
      final bool childMatchesQuery = q.isNotEmpty &&
          _matchesSingleTask(t, allById: allById, normalizedQuery: '') &&
          ctrl.descendantsOf(t.id).any(
                (TaskSummary sub) =>
                    '${sub.title} ${sub.taskKey ?? ''} ${sub.ownerAppId}'
                        .toLowerCase()
                        .contains(q),
              );
      if ((selfMatches || childMatchesQuery) && includedIds.add(t.id)) {
        results.add(t);
      }
    }

    // Surface matching subtasks whose parent is NOT already included above.
    for (final TaskSummary t in loadedPool) {
      if (includedIds.contains(t.id) || !directMatchIds.contains(t.id)) {
        continue;
      }
      final String? pid = t.parentTaskId;
      if (pid == null || pid.isEmpty) {
        if (includedIds.add(t.id)) {
          results.add(t);
        }
        continue;
      }
      // Walk up ancestors; if any ancestor is already in directMatchIds or
      // includedIds, keep this subtask nested under that visible ancestor.
      bool ancestorVisible = false;
      String? curPid = pid;
      int hops = 0;
      while (curPid != null && curPid.isNotEmpty && hops < 8) {
        if (includedIds.contains(curPid) || directMatchIds.contains(curPid)) {
          ancestorVisible = true;
          break;
        }
        curPid = allById[curPid]?.parentTaskId;
        hops += 1;
      }
      if (!ancestorVisible && includedIds.add(t.id)) {
        results.add(t);
      }
    }

    return results;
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
      workspaceId: task.workspaceId,
    );
  }

  Future<void> _confirmConvertToSubtask(
    TaskSummary dragged,
    TaskSummary target,
  ) async {
    if (dragged.id == target.id ||
        dragged.parentTaskId == target.id ||
        dragged.workspaceId != target.workspaceId) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        key: const ValueKey<String>('tasks_confirm_nest_subtask_dialog'),
        title: const Text('Convert to subtask?'),
        content: Text(
          'Make "${dragged.title}" a subtask of "${target.title}"?',
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AsodyaButton(
            key: const ValueKey<String>('tasks_confirm_nest_subtask_submit'),
            label: 'Make Subtask',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.tasksController.updateTask(
        dragged.id,
        UpdateTaskRequest(
          parentTaskId: PatchValue<String>.value(target.id),
          revision: dragged.revision,
        ),
      );
      await widget.tasksController.loadSubtasks(
        target.id,
        workspaceId: target.workspaceId,
      );
      if (mounted) {
        setState(() => _expandedSubtasks.add(target.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Moved "${dragged.title}" under "${target.title}" as a subtask.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.text)),
        );
      }
    }
  }

  Widget _buildDraggableTaskRow(
    BuildContext context,
    AsodyaColorTokens tokens,
    TasksController ctrl,
    TaskSummary task,
  ) {
    final Widget dragFeedback = Material(
      elevation: 6,
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Opacity(
          opacity: 0.92,
          child: TaskSummaryCard(task: task, compact: true),
        ),
      ),
    );

    final Widget dragHandle = Tooltip(
      message: 'Drag onto another task to make it a subtask',
      child: Draggable<TaskSummary>(
        key: ValueKey<String>('tasks_drag_handle_${task.id}'),
        data: task,
        maxSimultaneousDrags: 1,
        feedback: dragFeedback,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Icon(
            Icons.drag_indicator,
            size: 16,
            color: tokens.inkMuted,
          ),
        ),
      ),
    );

    final Map<String, TaskSummary> allById = ctrl.allTasksById;
    final String? parentTitle =
        (task.parentTaskId != null && task.parentTaskId!.isNotEmpty)
            ? allById[task.parentTaskId!]?.title
            : null;
    final Widget card = TaskSummaryCard(
      task: task,
      selected: ctrl.selectedTask?.id == task.id,
      subtaskCount: ctrl.descendantCountFor(task.id),
      subtasksExpanded: _expandedSubtasks.contains(task.id),
      dragHandle: dragHandle,
      parentTitle: parentTitle,
      roleLabel: _roleLabelFor(task, allById),
      containerLabel: _containerLabelFor(task),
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
    );

    return DragTarget<TaskSummary>(
      key: ValueKey<String>('tasks_drop_target_${task.id}'),
      onWillAcceptWithDetails: (DragTargetDetails<TaskSummary> details) {
        final TaskSummary dragged = details.data;
        return dragged.id != task.id &&
            dragged.parentTaskId != task.id &&
            dragged.workspaceId == task.workspaceId;
      },
      onAcceptWithDetails: (DragTargetDetails<TaskSummary> details) {
        _confirmConvertToSubtask(details.data, task);
      },
      builder: (
        BuildContext context,
        List<TaskSummary?> candidateData,
        List<dynamic> rejectedData,
      ) {
        final bool isDropHover = candidateData.isNotEmpty;
        final Widget decorated = AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: isDropHover
              ? BoxDecoration(
                  borderRadius: AsodyaRadius.cardBorder,
                  border: Border.all(color: tokens.brandPurple, width: 2),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              card,
              if (isDropHover)
                Padding(
                  padding: const EdgeInsets.only(
                    left: AsodyaSpacing.md,
                    bottom: AsodyaSpacing.xs,
                  ),
                  child: Text(
                    'Drop to nest as a subtask of "${task.title}"',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.brandPurple,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
            ],
          ),
        );

        return LongPressDraggable<TaskSummary>(
          key: ValueKey<String>('tasks_draggable_${task.id}'),
          data: task,
          delay: const Duration(milliseconds: 180),
          maxSimultaneousDrags: 1,
          feedback: dragFeedback,
          childWhenDragging: Opacity(opacity: 0.4, child: card),
          child: decorated,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.tasksController,
        if (widget.workspacesController != null) widget.workspacesController!,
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
        final List<TaskSummary> allLoadedInScope = widget.filterWorkspaceId == null
            ? ctrl.allLoadedTasks
            : ctrl.allLoadedTasks
                .where((TaskSummary t) => t.workspaceId == widget.filterWorkspaceId)
                .toList(growable: false);
        final List<TaskSummary> allTasks = widget.filterWorkspaceId == null
            ? ctrl.tasks
            : ctrl.tasks
                .where((TaskSummary t) => t.workspaceId == widget.filterWorkspaceId)
                .toList(growable: false);
        final List<TaskSummary> metricSource = allLoadedInScope;
        final List<TaskSummary> filtered = _applyFilters(allTasks, ctrl);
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
            metricSource.where((TaskSummary t) => !t.isCompleted).length;
        final int completedCount = metricSource.length - openCount;
        final int importantCount =
            metricSource.where((TaskSummary t) => t.isImportant).length;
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
                              workspaceId: widget.filterWorkspaceId,
                            );
                          } else {
                            ctrl.loadSmartView(
                              ctrl.activeSmartView,
                              workspaceId: widget.filterWorkspaceId,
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
                            maxWidth: null,
                            onTap: () => ctrl.loadSmartView(
                              SmartView.important,
                              workspaceId: widget.filterWorkspaceId,
                            ),
                          ),
                          AsodyaMetricTile(
                            label: 'Completed',
                            value: '$completedCount',
                            hint: 'Finished',
                            icon: showIcon ? AsodyaIcons.checkCircle : null,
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
                            workspaceId: widget.filterWorkspaceId,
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
                            workspaceId: widget.filterWorkspaceId,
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
                        count: metricSource.length,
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
                      if (_staticFilter.statuses.isNotEmpty) {
                        _staticFilter = _staticFilter.copyWith(
                          statuses: const <TaskStatus>{},
                        );
                      }
                      _page = 0;
                    }),
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  TaskStructuredFilterBar(
                    filter: _staticFilter,
                    workspacesController: widget.workspacesController,
                    planningController: widget.planningController,
                    showWorkspaceFacet: widget.filterWorkspaceId == null,
                    scopeWorkspaceId: widget.filterWorkspaceId,
                    matchedCount: filtered.length,
                    totalCount: metricSource.length,
                    onChanged: (TaskStaticFilter next) => setState(() {
                      if (next.statuses.isNotEmpty &&
                          _statusFilter != _HorizonStatusFilter.all) {
                        _statusFilter = _HorizonStatusFilter.all;
                      }
                      _staticFilter = next;
                      _page = 0;
                    }),
                  ),

                  SizedBox(
                    height: isMobile ? AsodyaSpacing.sm : AsodyaSpacing.lg,
                  ),

                  // Quick-add bar (bounded intrinsic width).
                  AsodyaCard(
                    maxWidth: 960,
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
                        if (allTasks.isNotEmpty || _staticFilter.hasActiveFilters) {
                          setState(() {
                            _statusFilter = _HorizonStatusFilter.all;
                            _staticFilter = _staticFilter.cleared();
                            _page = 0;
                          });
                        } else if (activeHorizon != null) {
                          ctrl.loadHorizonView(
                            activeHorizon,
                            workspaceId: widget.filterWorkspaceId,
                          );
                        } else {
                          ctrl.loadSmartView(
                            ctrl.activeSmartView,
                            workspaceId: widget.filterWorkspaceId,
                          );
                        }
                      },
                    )
                  else ...<Widget>[
                    for (final TaskSummary task in paged) ...<Widget>[
                      _buildDraggableTaskRow(context, tokens, ctrl, task),
                      if (_expandedSubtasks.contains(task.id) ||
                          (widget.searchQuery.trim().isNotEmpty &&
                              ctrl.subtasksFor(task.id).any(
                                    (TaskSummary sub) => sub.title
                                        .toLowerCase()
                                        .contains(
                                          widget.searchQuery
                                              .trim()
                                              .toLowerCase(),
                                        ),
                                  )))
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
                          onPressed: () => ctrl.loadMore(
                            workspaceId: widget.filterWorkspaceId,
                          ),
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

  Future<void> _addNestedSubtaskDialog(TaskSummary parent) async {
    String raw = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('Add subtask under "${parent.title}"'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: TextFormField(
            decoration: const InputDecoration(labelText: 'Subtask title'),
            autofocus: true,
            onChanged: (String v) => raw = v,
            onFieldSubmitted: (_) => Navigator.of(dialogContext).pop(true),
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AsodyaButton(
            label: 'Add',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    final String title = raw.trim();
    if (ok != true || title.isEmpty || !mounted) {
      return;
    }
    await widget.tasksController.createTask(
      parent.workspaceId,
      CreateTaskRequest(
        title: title,
        parentTaskId: parent.id,
        listId: parent.listId,
        projectId: parent.projectId,
      ),
    );
    await widget.tasksController.loadSubtasks(
      parent.id,
      workspaceId: parent.workspaceId,
    );
    if (mounted) {
      setState(() => _expandedSubtasks.add(parent.id));
    }
  }

  Future<void> _confirmDeleteSubtask(TaskSummary sub) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Delete subtask?'),
        content: Text(
          'Delete "${sub.title}" and any nested subtasks permanently?',
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AsodyaButton(
            label: 'Delete',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.danger,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await widget.tasksController.deleteTask(sub.id);
    if (mounted) {
      setState(() => _expandedSubtasks.remove(sub.id));
    }
  }

  Widget _buildSubtasksPreview(
    BuildContext context,
    AsodyaColorTokens tokens,
    TasksController ctrl,
    List<TaskSummary> subtasks, {
    int depth = 0,
  }) {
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
        for (final TaskSummary sub in subtasks) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TaskSummaryCard(
                    task: sub,
                    compact: true,
                    subtaskCount: ctrl.subtasksFor(sub.id).length,
                    subtasksExpanded: _expandedSubtasks.contains(sub.id),
                    onTap: () => widget.onInspectTask(sub),
                    onToggleComplete: () => ctrl.toggleTaskCompleted(sub),
                    onToggleSubtasks: () => _toggleSubtasks(sub),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: ValueKey<String>('horizon_add_subtask_${sub.id}'),
                  tooltip: 'Add nested subtask',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _addNestedSubtaskDialog(sub),
                  icon: AsodyaIcon(
                    AsodyaIcons.add,
                    size: 15,
                    color: tokens.inkMuted,
                  ),
                ),
                IconButton(
                  key: ValueKey<String>('horizon_delete_subtask_${sub.id}'),
                  tooltip: 'Delete subtask',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _confirmDeleteSubtask(sub),
                  icon: AsodyaIcon(
                    AsodyaIcons.delete,
                    size: 15,
                    color: tokens.semantic.danger.restInk,
                  ),
                ),
              ],
            ),
          ),
          if (_expandedSubtasks.contains(sub.id) && depth < 4)
            Padding(
              padding: const EdgeInsets.only(
                left: AsodyaSpacing.lg,
                bottom: AsodyaSpacing.xs,
              ),
              child: _buildSubtasksPreview(
                context,
                tokens,
                ctrl,
                ctrl.subtasksFor(sub.id),
                depth: depth + 1,
              ),
            ),
        ],
      ],
    );
  }
}
