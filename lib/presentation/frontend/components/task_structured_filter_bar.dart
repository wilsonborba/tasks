/// High-craft structured ("static") multi-facet filter bar for Tasks views.
///
/// Distinct from the dynamic free-text search box: supports structured filtering
/// across Status (multi-select including Completed), Due Date presets + custom
/// calendar date, Life Role (including inherited container/parent bindings),
/// Goal (direct + inherited links), Workspace (when All Workspaces is active),
/// Project (including Standalone), List, Priority / Important, and an explicit
/// "Include subtasks" toggle.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/planning_models.dart';
import '../../../domain/models/task_models.dart';
import '../../../domain/models/workspace_models.dart';
import '../../../domain/services/tasks_state_controller.dart';
import '../handlers/tasks_ui_formatters.dart';

/// Structured date filter presets.
enum TaskDateFilterPreset {
  any('Any Date'),
  overdue('Overdue'),
  today('Today'),
  thisWeek('This Week'),
  thisMonth('This Month'),
  upcoming('Upcoming'),
  noDate('No Due Date'),
  customDate('Specific Date');

  const TaskDateFilterPreset(this.label);
  final String label;
}

/// Sentinel values for unassigned / standalone structured filter targets.
abstract final class TaskFilterSentinels {
  static const String standaloneProject = '__standalone__';
  static const String unassignedList = '__no_list__';
  static const String unassignedRole = '__no_role__';
  static const String unassignedGoal = '__no_goal__';
}

/// Immutable structured ("static") filter state shared by All Tasks and Board.
@immutable
class TaskStaticFilter {
  const TaskStaticFilter({
    this.statuses = const <TaskStatus>{},
    this.datePreset = TaskDateFilterPreset.any,
    this.customDateYmd,
    this.workspaceId,
    this.projectId,
    this.listId,
    this.roleId,
    this.goalId,
    this.priority,
    this.importantOnly = false,
    this.includeSubtasks = false,
  });

  final Set<TaskStatus> statuses;
  final TaskDateFilterPreset datePreset;
  final String? customDateYmd;
  final String? workspaceId;
  final String? projectId;
  final String? listId;
  final String? roleId;
  final String? goalId;
  final int? priority;
  final bool importantOnly;
  final bool includeSubtasks;

  int get activeFacetCount {
    int count = 0;
    if (statuses.isNotEmpty) count += 1;
    if (datePreset != TaskDateFilterPreset.any) count += 1;
    if (workspaceId != null && workspaceId!.isNotEmpty) count += 1;
    if (projectId != null && projectId!.isNotEmpty) count += 1;
    if (listId != null && listId!.isNotEmpty) count += 1;
    if (roleId != null && roleId!.isNotEmpty) count += 1;
    if (goalId != null && goalId!.isNotEmpty) count += 1;
    if (priority != null) count += 1;
    if (importantOnly) count += 1;
    return count;
  }

  bool get hasActiveFilters => activeFacetCount > 0;

  TaskStaticFilter copyWith({
    Set<TaskStatus>? statuses,
    TaskDateFilterPreset? datePreset,
    String? customDateYmd,
    bool clearCustomDate = false,
    String? workspaceId,
    bool clearWorkspaceId = false,
    String? projectId,
    bool clearProjectId = false,
    String? listId,
    bool clearListId = false,
    String? roleId,
    bool clearRoleId = false,
    String? goalId,
    bool clearGoalId = false,
    int? priority,
    bool clearPriority = false,
    bool? importantOnly,
    bool? includeSubtasks,
  }) {
    return TaskStaticFilter(
      statuses: statuses ?? this.statuses,
      datePreset: datePreset ?? this.datePreset,
      customDateYmd:
          clearCustomDate ? null : (customDateYmd ?? this.customDateYmd),
      workspaceId:
          clearWorkspaceId ? null : (workspaceId ?? this.workspaceId),
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      listId: clearListId ? null : (listId ?? this.listId),
      roleId: clearRoleId ? null : (roleId ?? this.roleId),
      goalId: clearGoalId ? null : (goalId ?? this.goalId),
      priority: clearPriority ? null : (priority ?? this.priority),
      importantOnly: importantOnly ?? this.importantOnly,
      includeSubtasks: includeSubtasks ?? this.includeSubtasks,
    );
  }

  TaskStaticFilter cleared({bool preserveIncludeSubtasks = true}) {
    return TaskStaticFilter(
      includeSubtasks: preserveIncludeSubtasks ? includeSubtasks : false,
    );
  }

  /// Evaluates whether [task] matches every active structured filter facet.
  bool matches(
    TaskSummary task, {
    required Map<String, TaskSummary> allTasksById,
    PlanningController? planningController,
    DateTime? nowLocal,
  }) {
    if (statuses.isNotEmpty && !statuses.contains(task.status)) {
      return false;
    }

    if (workspaceId != null &&
        workspaceId!.isNotEmpty &&
        task.workspaceId != workspaceId) {
      return false;
    }

    if (projectId != null && projectId!.isNotEmpty) {
      if (projectId == TaskFilterSentinels.standaloneProject) {
        if (task.projectId != null && task.projectId!.isNotEmpty) {
          return false;
        }
      } else if (task.projectId != projectId) {
        return false;
      }
    }

    if (listId != null && listId!.isNotEmpty) {
      if (listId == TaskFilterSentinels.unassignedList) {
        if (task.listId != null && task.listId!.isNotEmpty) {
          return false;
        }
      } else if (task.listId != listId) {
        return false;
      }
    }

    if (priority != null && task.priority != priority) {
      return false;
    }

    if (importantOnly && !task.isImportant) {
      return false;
    }

    if (datePreset != TaskDateFilterPreset.any) {
      if (!_matchesDate(task, nowLocal ?? DateTime.now())) {
        return false;
      }
    }

    if (roleId != null && roleId!.isNotEmpty && planningController != null) {
      final ({UserRole role, RoleTargetType source})? effRole =
          planningController.effectiveRoleForTask(
        task,
        taskById: allTasksById,
      );
      if (roleId == TaskFilterSentinels.unassignedRole) {
        if (effRole != null) {
          return false;
        }
      } else if (effRole?.role.id != roleId) {
        return false;
      }
    }

    if (goalId != null && goalId!.isNotEmpty && planningController != null) {
      final List<GoalSummary> effGoals =
          planningController.effectiveGoalsForTask(task);
      if (goalId == TaskFilterSentinels.unassignedGoal) {
        if (effGoals.isNotEmpty) {
          return false;
        }
      } else if (!effGoals.any((GoalSummary g) => g.id == goalId)) {
        return false;
      }
    }

    return true;
  }

  bool _matchesDate(TaskSummary task, DateTime now) {
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime? due = _parseDateOnly(task.dueDate ?? task.nextDueAt);

    switch (datePreset) {
      case TaskDateFilterPreset.any:
        return true;
      case TaskDateFilterPreset.noDate:
        return due == null;
      case TaskDateFilterPreset.overdue:
        return due != null &&
            due.isBefore(today) &&
            task.status != TaskStatus.completed &&
            task.status != TaskStatus.cancelled;
      case TaskDateFilterPreset.today:
        return due != null && due == today;
      case TaskDateFilterPreset.thisWeek:
        if (due == null) return false;
        final DateTime weekStart =
            today.subtract(Duration(days: today.weekday - 1));
        final DateTime weekEnd = weekStart.add(const Duration(days: 6));
        return !due.isBefore(weekStart) && !due.isAfter(weekEnd);
      case TaskDateFilterPreset.thisMonth:
        return due != null && due.year == today.year && due.month == today.month;
      case TaskDateFilterPreset.upcoming:
        return due != null && !due.isBefore(today);
      case TaskDateFilterPreset.customDate:
        if (customDateYmd == null || customDateYmd!.isEmpty || due == null) {
          return false;
        }
        final DateTime? target = _parseDateOnly(customDateYmd);
        return target != null && due == target;
    }
  }

  static DateTime? _parseDateOnly(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final String clean = raw.trim();
    final String prefix = clean.length >= 10 ? clean.substring(0, 10) : clean;
    final DateTime? parsed = DateTime.tryParse(prefix);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}

/// Crisp, responsive static filter bar widget for structured task queries.
class TaskStructuredFilterBar extends StatelessWidget {
  const TaskStructuredFilterBar({
    super.key,
    required this.filter,
    required this.onChanged,
    this.workspacesController,
    this.planningController,
    this.showWorkspaceFacet = false,
    this.showContainerFacets = true,
    this.showSubtaskToggle = true,
    this.matchedCount,
    this.totalCount,
    this.scopeWorkspaceId,
  });

  static const Key barKey = ValueKey<String>('task_structured_filter_bar');
  static const Key statusFacetKey = ValueKey<String>('task_filter_status');
  static const Key dateFacetKey = ValueKey<String>('task_filter_date');
  static const Key roleFacetKey = ValueKey<String>('task_filter_role');
  static const Key goalFacetKey = ValueKey<String>('task_filter_goal');
  static const Key workspaceFacetKey = ValueKey<String>('task_filter_workspace');
  static const Key projectFacetKey = ValueKey<String>('task_filter_project');
  static const Key listFacetKey = ValueKey<String>('task_filter_list');
  static const Key priorityFacetKey = ValueKey<String>('task_filter_priority');
  static const Key includeSubtasksToggleKey =
      ValueKey<String>('task_filter_include_subtasks');
  static const Key clearAllButtonKey =
      ValueKey<String>('task_filter_clear_all');

  final TaskStaticFilter filter;
  final ValueChanged<TaskStaticFilter> onChanged;
  final WorkspacesController? workspacesController;
  final PlanningController? planningController;
  final bool showWorkspaceFacet;
  final bool showContainerFacets;
  final bool showSubtaskToggle;
  final int? matchedCount;
  final int? totalCount;
  final String? scopeWorkspaceId;

  String? get _effectiveWorkspaceId => filter.workspaceId ?? scopeWorkspaceId;

  List<Project> _availableProjects() {
    final WorkspacesController? wsCtrl = workspacesController;
    if (wsCtrl == null) return const <Project>[];
    final String? wsId = _effectiveWorkspaceId;
    if (wsId != null && wsId.isNotEmpty) {
      return wsCtrl.projectsFor(wsId);
    }
    return wsCtrl.allProjects;
  }

  List<TaskList> _availableLists() {
    final WorkspacesController? wsCtrl = workspacesController;
    if (wsCtrl == null) return const <TaskList>[];
    final String? wsId = _effectiveWorkspaceId;
    final List<TaskList> pool = (wsId != null && wsId.isNotEmpty)
        ? wsCtrl.listsFor(wsId)
        : wsCtrl.allLists;
    if (filter.projectId == TaskFilterSentinels.standaloneProject) {
      return pool
          .where((TaskList l) => l.projectId == null || l.projectId!.isEmpty)
          .toList(growable: false);
    }
    if (filter.projectId != null && filter.projectId!.isNotEmpty) {
      return pool
          .where((TaskList l) => l.projectId == filter.projectId)
          .toList(growable: false);
    }
    return pool;
  }

  String _statusLabel() {
    if (filter.statuses.isEmpty) return 'Status';
    if (filter.statuses.length == 1) {
      return 'Status: ${taskStatusLabel(filter.statuses.first)}';
    }
    final bool isOpenPreset = filter.statuses.length == 3 &&
        filter.statuses.contains(TaskStatus.idea) &&
        filter.statuses.contains(TaskStatus.todo) &&
        filter.statuses.contains(TaskStatus.inProgress);
    if (isOpenPreset) return 'Status: Open';
    return 'Status (${filter.statuses.length})';
  }

  String _dateLabel() {
    if (filter.datePreset == TaskDateFilterPreset.any) return 'Date';
    if (filter.datePreset == TaskDateFilterPreset.customDate &&
        filter.customDateYmd != null) {
      return 'Date: ${filter.customDateYmd}';
    }
    return 'Date: ${filter.datePreset.label}';
  }

  String _workspaceLabel() {
    if (filter.workspaceId == null) return 'Workspace';
    final Workspace? ws = workspacesController?.workspaces
        .where((Workspace w) => w.id == filter.workspaceId)
        .firstOrNull;
    return 'Workspace: ${ws?.name ?? filter.workspaceId}';
  }

  String _projectLabel() {
    if (filter.projectId == null) return 'Project';
    if (filter.projectId == TaskFilterSentinels.standaloneProject) {
      return 'Project: Standalone';
    }
    final Project? proj = _availableProjects()
        .where((Project p) => p.id == filter.projectId)
        .firstOrNull;
    return 'Project: ${proj?.name ?? filter.projectId}';
  }

  String _listLabel() {
    if (filter.listId == null) return 'List';
    if (filter.listId == TaskFilterSentinels.unassignedList) {
      return 'List: None';
    }
    final TaskList? list = _availableLists()
        .where((TaskList l) => l.id == filter.listId)
        .firstOrNull;
    return 'List: ${list?.name ?? filter.listId}';
  }

  String _roleLabel() {
    if (filter.roleId == null) return 'Role';
    if (filter.roleId == TaskFilterSentinels.unassignedRole) {
      return 'Role: Unassigned';
    }
    final UserRole? role = planningController?.roleById(filter.roleId);
    return 'Role: ${role?.name ?? filter.roleId}';
  }

  String _goalLabel() {
    if (filter.goalId == null) return 'Goal';
    if (filter.goalId == TaskFilterSentinels.unassignedGoal) {
      return 'Goal: Unlinked';
    }
    final GoalSummary? goal = planningController?.goals
        .where((GoalSummary g) => g.id == filter.goalId)
        .firstOrNull;
    return 'Goal: ${goal?.title ?? filter.goalId}';
  }

  String _priorityLabel() {
    if (filter.priority != null && filter.importantOnly) {
      return 'P${filter.priority} + Important';
    }
    if (filter.priority != null) {
      return 'Priority: P${filter.priority}';
    }
    if (filter.importantOnly) {
      return 'Important';
    }
    return 'Priority';
  }

  Future<void> _openStatusDialog(BuildContext context) async {
    final Set<TaskStatus> chosen = Set<TaskStatus>.from(filter.statuses);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          return AlertDialog(
            title: const Text('Filter by Status'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: AsodyaSpacing.xs,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      ActionChip(
                        label: const Text('All Statuses'),
                        onPressed: () => setLocal(chosen.clear),
                      ),
                      ActionChip(
                        label: const Text('Open Only'),
                        onPressed: () => setLocal(() {
                          chosen
                            ..clear()
                            ..addAll(const <TaskStatus>[
                              TaskStatus.idea,
                              TaskStatus.todo,
                              TaskStatus.inProgress,
                            ]);
                        }),
                      ),
                      ActionChip(
                        label: const Text('Completed Only'),
                        onPressed: () => setLocal(() {
                          chosen
                            ..clear()
                            ..add(TaskStatus.completed);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  for (final TaskStatus s in TaskStatus.values)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: chosen.contains(s),
                      title: Text(taskStatusLabel(s)),
                      onChanged: (bool? v) {
                        setLocal(() {
                          if (v == true) {
                            chosen.add(s);
                          } else {
                            chosen.remove(s);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
            actions: <Widget>[
              AsodyaButton(
                label: 'Reset',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: () {
                  chosen.clear();
                  Navigator.of(ctx).pop(true);
                },
              ),
              AsodyaButton(
                label: 'Cancel',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              AsodyaButton(
                label: 'Apply',
                size: AsodyaButtonSize.small,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true) {
      onChanged(filter.copyWith(statuses: Set<TaskStatus>.unmodifiable(chosen)));
    }
  }

  Future<void> _openDateDialog(BuildContext context) async {
    final TaskDateFilterPreset? picked = await showDialog<TaskDateFilterPreset>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: const Text('Filter by Due Date'),
        children: <Widget>[
          for (final TaskDateFilterPreset preset in TaskDateFilterPreset.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(preset),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(preset.label)),
                  if (filter.datePreset == preset)
                    const Icon(Icons.check, size: 16),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    if (picked == TaskDateFilterPreset.customDate) {
      if (!context.mounted) return;
      final DateTime now = DateTime.now();
      final DateTime? date = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
      );
      if (date == null) return;
      final String ymd =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      onChanged(
        filter.copyWith(
          datePreset: TaskDateFilterPreset.customDate,
          customDateYmd: ymd,
        ),
      );
      return;
    }
    onChanged(filter.copyWith(datePreset: picked, clearCustomDate: true));
  }

  Future<void> _openSingleSelectDialog(
    BuildContext context, {
    required String title,
    required String? currentValue,
    required List<({String? value, String label, String? subtitle})> options,
    required ValueChanged<String?> onSelected,
  }) async {
    final ({bool picked, String? value})? res =
        await showDialog<({bool picked, String? value})>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final ({String? value, String label, String? subtitle}) opt
                    in options)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(opt.label),
                    subtitle:
                        opt.subtitle != null ? Text(opt.subtitle!) : null,
                    trailing: currentValue == opt.value
                        ? const Icon(Icons.check, size: 16)
                        : null,
                    onTap: () => Navigator.of(ctx).pop((
                      picked: true,
                      value: opt.value,
                    )),
                  ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Close',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(null),
          ),
        ],
      ),
    );
    if (res != null && res.picked) {
      onSelected(res.value);
    }
  }

  Future<void> _openPriorityDialog(BuildContext context) async {
    int? chosenPriority = filter.priority;
    bool important = filter.importantOnly;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Filter by Priority'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Important (starred) only'),
                  value: important,
                  onChanged: (bool v) => setLocal(() => important = v),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Any priority'),
                  trailing: chosenPriority == null
                      ? const Icon(Icons.check, size: 16)
                      : null,
                  onTap: () => setLocal(() => chosenPriority = null),
                ),
                for (final int p in const <int>[1, 2, 3, 4])
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('P$p · ${taskPriorityLabel(p)}'),
                    trailing: chosenPriority == p
                        ? const Icon(Icons.check, size: 16)
                        : null,
                    onTap: () => setLocal(() => chosenPriority = p),
                  ),
              ],
            ),
          ),
          actions: <Widget>[
            AsodyaButton(
              label: 'Reset',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.ghost,
              onPressed: () {
                chosenPriority = null;
                important = false;
                Navigator.of(ctx).pop(true);
              },
            ),
            AsodyaButton(
              label: 'Apply',
              size: AsodyaButtonSize.small,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      onChanged(
        filter.copyWith(
          priority: chosenPriority,
          clearPriority: chosenPriority == null,
          importantOnly: important,
        ),
      );
    }
  }

  Widget _facetPill(
    BuildContext context,
    AsodyaColorTokens tokens, {
    required Key key,
    required String label,
    required bool active,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return Material(
      color: active
          ? tokens.brandPurple.withValues(alpha: 0.12)
          : tokens.surfaceL2,
      borderRadius: AsodyaRadius.controlBorder,
      child: InkWell(
        key: key,
        borderRadius: AsodyaRadius.controlBorder,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AsodyaSpacing.sm,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: AsodyaRadius.controlBorder,
            border: Border.all(
              color: active ? tokens.brandPurple : tokens.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 14,
                color: active ? tokens.brandPurple : tokens.inkMuted,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: active ? tokens.brandPurple : tokens.inkPrimary,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ),
              const SizedBox(width: 4),
              if (active && onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: Icon(
                    Icons.close,
                    size: 13,
                    color: tokens.brandPurple,
                  ),
                )
              else
                Icon(
                  Icons.keyboard_arrow_down,
                  size: 14,
                  color: tokens.inkMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Workspace> workspaces =
        workspacesController?.workspaces ?? const <Workspace>[];
    final List<Project> projects = _availableProjects();
    final List<TaskList> lists = _availableLists();
    final List<UserRole> roles =
        planningController?.roles ?? const <UserRole>[];
    final List<GoalSummary> goals =
        planningController?.goals ?? const <GoalSummary>[];

    return Container(
      key: TaskStructuredFilterBar.barKey,
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.sm,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceL1,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(
          color: filter.hasActiveFilters
              ? tokens.brandPurple.withValues(alpha: 0.45)
              : tokens.border,
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AsodyaIcon(
              AsodyaIcons.filter,
              size: 14,
              color: filter.hasActiveFilters
                  ? tokens.brandPurple
                  : tokens.inkMuted,
            ),
            const SizedBox(width: 6),
            Text(
              filter.hasActiveFilters
                  ? 'Filters (${filter.activeFacetCount})'
                  : 'Filters',
              style: textTheme.labelMedium?.copyWith(
                color: filter.hasActiveFilters
                    ? tokens.brandPurple
                    : tokens.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (matchedCount != null && totalCount != null) ...<Widget>[
              const SizedBox(width: 6),
              Text(
                '$matchedCount/$totalCount',
                style: textTheme.labelSmall?.copyWith(
                  color: tokens.inkMuted,
                ),
              ),
            ],
            if (filter.hasActiveFilters) ...<Widget>[
              const SizedBox(width: 6),
              AsodyaButton(
                key: TaskStructuredFilterBar.clearAllButtonKey,
                label: 'Clear',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: () => onChanged(filter.cleared()),
              ),
            ],
            const SizedBox(width: AsodyaSpacing.sm),
            _facetPill(
              context,
              tokens,
              key: TaskStructuredFilterBar.statusFacetKey,
              label: _statusLabel(),
              active: filter.statuses.isNotEmpty,
              icon: Icons.check_circle_outline,
              onTap: () => _openStatusDialog(context),
              onClear: () =>
                  onChanged(filter.copyWith(statuses: const <TaskStatus>{})),
            ),
            const SizedBox(width: 6),
            _facetPill(
              context,
              tokens,
              key: TaskStructuredFilterBar.dateFacetKey,
              label: _dateLabel(),
              active: filter.datePreset != TaskDateFilterPreset.any,
              icon: Icons.calendar_today_outlined,
              onTap: () => _openDateDialog(context),
              onClear: () => onChanged(
                filter.copyWith(
                  datePreset: TaskDateFilterPreset.any,
                  clearCustomDate: true,
                ),
              ),
            ),
            if (planningController != null) ...<Widget>[
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.roleFacetKey,
                label: _roleLabel(),
                active: filter.roleId != null,
                icon: Icons.badge_outlined,
                onTap: () => _openSingleSelectDialog(
                  context,
                  title: 'Filter by Life Role',
                  currentValue: filter.roleId,
                  options: <({String? value, String label, String? subtitle})>[
                    const (value: null, label: 'All Roles', subtitle: null),
                    const (
                      value: TaskFilterSentinels.unassignedRole,
                      label: 'No Role Assigned',
                      subtitle: null,
                    ),
                    for (final UserRole r in roles)
                      (
                        value: r.id,
                        label: r.name,
                        subtitle: r.description,
                      ),
                  ],
                  onSelected: (String? next) => onChanged(
                    filter.copyWith(
                      roleId: next,
                      clearRoleId: next == null,
                    ),
                  ),
                ),
                onClear: () => onChanged(filter.copyWith(clearRoleId: true)),
              ),
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.goalFacetKey,
                label: _goalLabel(),
                active: filter.goalId != null,
                icon: Icons.flag_outlined,
                onTap: () => _openSingleSelectDialog(
                  context,
                  title: 'Filter by Goal',
                  currentValue: filter.goalId,
                  options: <({String? value, String label, String? subtitle})>[
                    const (value: null, label: 'All Goals', subtitle: null),
                    const (
                      value: TaskFilterSentinels.unassignedGoal,
                      label: 'No Goal Linked',
                      subtitle: null,
                    ),
                    for (final GoalSummary g in goals)
                      (
                        value: g.id,
                        label: g.title,
                        subtitle: g.horizon != null
                            ? taskHorizonLabel(g.horizon!)
                            : null,
                      ),
                  ],
                  onSelected: (String? next) => onChanged(
                    filter.copyWith(
                      goalId: next,
                      clearGoalId: next == null,
                    ),
                  ),
                ),
                onClear: () => onChanged(filter.copyWith(clearGoalId: true)),
              ),
            ],
            if (showWorkspaceFacet && workspaces.length > 1) ...<Widget>[
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.workspaceFacetKey,
                label: _workspaceLabel(),
                active: filter.workspaceId != null,
                icon: Icons.workspaces_outlined,
                onTap: () => _openSingleSelectDialog(
                  context,
                  title: 'Filter by Workspace',
                  currentValue: filter.workspaceId,
                  options: <({String? value, String label, String? subtitle})>[
                    const (
                      value: null,
                      label: 'All Workspaces',
                      subtitle: null,
                    ),
                    for (final Workspace w in workspaces)
                      (
                        value: w.id,
                        label: w.name,
                        subtitle: workspaceKindLabel(w.kind),
                      ),
                  ],
                  onSelected: (String? next) => onChanged(
                    filter.copyWith(
                      workspaceId: next,
                      clearWorkspaceId: next == null,
                      clearProjectId: true,
                      clearListId: true,
                    ),
                  ),
                ),
                onClear: () => onChanged(
                  filter.copyWith(
                    clearWorkspaceId: true,
                    clearProjectId: true,
                    clearListId: true,
                  ),
                ),
              ),
            ],
            if (showContainerFacets && workspacesController != null) ...<Widget>[
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.projectFacetKey,
                label: _projectLabel(),
                active: filter.projectId != null,
                icon: Icons.folder_outlined,
                onTap: () => _openSingleSelectDialog(
                  context,
                  title: 'Filter by Project',
                  currentValue: filter.projectId,
                  options: <({String? value, String label, String? subtitle})>[
                    const (
                      value: null,
                      label: 'All Projects',
                      subtitle: null,
                    ),
                    const (
                      value: TaskFilterSentinels.standaloneProject,
                      label: 'Standalone (No Project)',
                      subtitle: 'Tasks not linked to a project',
                    ),
                    for (final Project p in projects)
                      (
                        value: p.id,
                        label: p.name,
                        subtitle: p.keyPrefix,
                      ),
                  ],
                  onSelected: (String? next) => onChanged(
                    filter.copyWith(
                      projectId: next,
                      clearProjectId: next == null,
                      clearListId: true,
                    ),
                  ),
                ),
                onClear: () => onChanged(
                  filter.copyWith(
                    clearProjectId: true,
                    clearListId: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.listFacetKey,
                label: _listLabel(),
                active: filter.listId != null,
                icon: Icons.list_alt_outlined,
                onTap: () => _openSingleSelectDialog(
                  context,
                  title: 'Filter by List',
                  currentValue: filter.listId,
                  options: <({String? value, String label, String? subtitle})>[
                    const (value: null, label: 'All Lists', subtitle: null),
                    const (
                      value: TaskFilterSentinels.unassignedList,
                      label: 'No List (Project Root)',
                      subtitle: null,
                    ),
                    for (final TaskList l in lists)
                      (
                        value: l.id,
                        label: l.name,
                        subtitle: l.projectId == null
                            ? 'Standalone'
                            : (projects
                                    .where((Project p) => p.id == l.projectId)
                                    .firstOrNull
                                    ?.name ??
                                'Project list'),
                      ),
                  ],
                  onSelected: (String? next) => onChanged(
                    filter.copyWith(
                      listId: next,
                      clearListId: next == null,
                    ),
                  ),
                ),
                onClear: () => onChanged(filter.copyWith(clearListId: true)),
              ),
            ],
            const SizedBox(width: 6),
            _facetPill(
              context,
              tokens,
              key: TaskStructuredFilterBar.priorityFacetKey,
              label: _priorityLabel(),
              active: filter.priority != null || filter.importantOnly,
              icon: Icons.low_priority_outlined,
              onTap: () => _openPriorityDialog(context),
              onClear: () => onChanged(
                filter.copyWith(
                  clearPriority: true,
                  importantOnly: false,
                ),
              ),
            ),
            if (showSubtaskToggle) ...<Widget>[
              const SizedBox(width: 6),
              _facetPill(
                context,
                tokens,
                key: TaskStructuredFilterBar.includeSubtasksToggleKey,
                label: filter.includeSubtasks ? 'Subtasks: On' : 'Subtasks',
                active: filter.includeSubtasks,
                icon: Icons.subdirectory_arrow_right,
                onTap: () => onChanged(
                  filter.copyWith(includeSubtasks: !filter.includeSubtasks),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
