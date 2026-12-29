/// Structured Two-Tier Hierarchy (`Workspace > Projects > Child Lists` +
/// separate `Standalone Lists`), inline Role & Goal bindings, 5-column Kanban
/// Board, and Structured List View.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../domain/models/planning_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/task_structured_filter_bar.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Displays a clean two-tier hierarchy explorer (Standalone Lists + Projects
/// with nested Child Lists), breadcrumb scope header with inline Role & Goal
/// bindings, structured static filters, paginated List View, and horizontally
/// bounded + per-status paginated Kanban Board.
class TasksKanbanView extends StatefulWidget {
  const TasksKanbanView({
    super.key,
    required this.workspaceId,
    required this.workspacesController,
    required this.tasksController,
    required this.onInspectTask,
    this.filterWorkspaceId,
    this.planningController,
    this.searchQuery = '',
  });

  static const Key createProjectButtonKey =
      ValueKey<String>('tasks_kanban_create_project');
  static const Key editProjectButtonKey =
      ValueKey<String>('tasks_kanban_edit_project');
  static const Key deleteProjectButtonKey =
      ValueKey<String>('tasks_kanban_delete_project');
  static const Key createListButtonKey =
      ValueKey<String>('tasks_kanban_create_list');
  static const Key editListButtonKey =
      ValueKey<String>('tasks_kanban_edit_list');
  static const Key deleteListButtonKey =
      ValueKey<String>('tasks_kanban_delete_list');
  static const Key viewModeToggleKey =
      ValueKey<String>('tasks_kanban_view_mode_toggle');
  static const Key browseTreeButtonKey =
      ValueKey<String>('tasks_kanban_browse_tree_button');
  static const Key explorerRailKey =
      ValueKey<String>('tasks_kanban_explorer_rail');
  static const Key breadcrumbKey = ValueKey<String>('tasks_kanban_breadcrumb');
  static const Key columnPrevWindowKey =
      ValueKey<String>('tasks_kanban_columns_prev');
  static const Key columnNextWindowKey =
      ValueKey<String>('tasks_kanban_columns_next');
  static const Key columnWindowModeToggleKey =
      ValueKey<String>('tasks_kanban_columns_mode_toggle');
  static const Key includeSubtasksChipKey =
      ValueKey<String>('tasks_kanban_include_subtasks');
  static const Key toggleFiltersButtonKey =
      ValueKey<String>('tasks_kanban_toggle_filters');

  static Key columnKey(TaskStatus status) =>
      ValueKey<String>('tasks_kanban_column_${status.value}');

  static Key statusJumpChipKey(TaskStatus status) =>
      ValueKey<String>('tasks_kanban_status_jump_${status.value}');

  static Key columnPrevPageKey(TaskStatus status) =>
      ValueKey<String>('tasks_kanban_col_prev_${status.value}');

  static Key columnNextPageKey(TaskStatus status) =>
      ValueKey<String>('tasks_kanban_col_next_${status.value}');

  static Key projectTreeNodeKey(String projectId) =>
      ValueKey<String>('tasks_kanban_project_node_$projectId');

  static Key projectAddListButtonKey(String projectId) =>
      ValueKey<String>('tasks_kanban_project_add_list_$projectId');

  static Key listTreeNodeKey(String listId) =>
      ValueKey<String>('tasks_kanban_list_node_$listId');

  final String workspaceId;
  final String? filterWorkspaceId;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final PlanningController? planningController;
  final String searchQuery;
  final ValueChanged<TaskSummary> onInspectTask;

  @override
  State<TasksKanbanView> createState() => _TasksKanbanViewState();
}

class _TasksKanbanViewState extends State<TasksKanbanView> {
  static const int _columnPageSize = 8;
  static const int _listPageSize = 12;

  String? _selectedProjectId;
  String? _selectedListId;
  bool _boardMode = true;
  bool _explorerCollapsed = false;
  bool _filtersExpanded = false;
  bool _showAllColumns = false;
  int _columnWindowStart = 0;
  int _listPage = 0;
  TaskStatus _mobileActiveColumn = TaskStatus.todo;
  TaskStaticFilter _staticFilter =
      const TaskStaticFilter(includeSubtasks: true);
  final Map<TaskStatus, int> _columnPageByStatus = <TaskStatus, int>{};
  final Set<String> _collapsedProjects = <String>{};

  bool get _isAllWorkspaces =>
      widget.filterWorkspaceId == null &&
      widget.workspacesController.workspaces.length > 1;

  List<Project> _scopedProjects() {
    if (widget.filterWorkspaceId != null) {
      return widget.workspacesController.projectsFor(widget.filterWorkspaceId!);
    }
    return widget.workspacesController.allProjects;
  }

  List<TaskList> _scopedLists() {
    if (widget.filterWorkspaceId != null) {
      return widget.workspacesController.listsFor(widget.filterWorkspaceId!);
    }
    return widget.workspacesController.allLists;
  }

  String _effectiveWriteWorkspaceId(
    Project? selectedProject,
    TaskList? selectedList,
  ) {
    if (selectedList != null) return selectedList.workspaceId;
    if (selectedProject != null) return selectedProject.workspaceId;
    return widget.filterWorkspaceId ?? widget.workspaceId;
  }

  @override
  void didUpdateWidget(covariant TasksKanbanView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId ||
        oldWidget.filterWorkspaceId != widget.filterWorkspaceId) {
      _selectedProjectId = null;
      _selectedListId = null;
      _columnWindowStart = 0;
      _listPage = 0;
      _columnPageByStatus.clear();
    }
  }

  void _resetPagination() {
    _columnPageByStatus.clear();
    _listPage = 0;
  }

  List<TaskSummary> _scopedTasksPool(TasksController ctrl) {
    final List<TaskSummary> loaded = ctrl.allLoadedTasks;
    final Iterable<TaskSummary> wsFiltered = widget.filterWorkspaceId == null
        ? loaded
        : loaded.where((TaskSummary t) => t.workspaceId == widget.filterWorkspaceId);
    if (_staticFilter.includeSubtasks) {
      return wsFiltered.toList(growable: false);
    }
    final List<TaskSummary> allInWs = wsFiltered.toList(growable: false);
    final Set<String> inWsIds = allInWs.map((TaskSummary t) => t.id).toSet();
    return allInWs
        .where(
          (TaskSummary t) =>
              t.parentTaskId == null ||
              t.parentTaskId!.isEmpty ||
              !inWsIds.contains(t.parentTaskId),
        )
        .toList(growable: false);
  }

  List<TaskSummary> _filteredTasks(
    List<TaskSummary> scopedPool,
    List<TaskList> allLists,
    Map<String, TaskSummary> allById,
  ) {
    final String q = widget.searchQuery.trim().toLowerCase();
    final Set<String> selectedProjectListIds = _selectedProjectId == null
        ? const <String>{}
        : allLists
            .where((TaskList l) => l.projectId == _selectedProjectId)
            .map((TaskList l) => l.id)
            .toSet();

    return scopedPool.where((TaskSummary t) {
      if (_selectedListId != null) {
        if (t.listId != _selectedListId) {
          return false;
        }
      } else if (_selectedProjectId != null) {
        final bool inProjectDirect = t.projectId == _selectedProjectId;
        final bool inProjectChildList =
            t.listId != null && selectedProjectListIds.contains(t.listId);
        if (!inProjectDirect && !inProjectChildList) {
          return false;
        }
      }
      if (!_staticFilter.matches(
        t,
        allTasksById: allById,
        planningController: widget.planningController,
      )) {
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
    }).toList(growable: false);
  }

  int _taskCountForProject(
    Project project,
    List<TaskSummary> scopedPool,
    List<TaskList> lists,
  ) {
    final Set<String> childListIds = lists
        .where((TaskList l) => l.projectId == project.id)
        .map((TaskList l) => l.id)
        .toSet();
    return scopedPool
        .where(
          (TaskSummary t) =>
              t.projectId == project.id ||
              (t.listId != null && childListIds.contains(t.listId)),
        )
        .length;
  }

  int _taskCountForList(TaskList list, List<TaskSummary> scopedPool) {
    return scopedPool.where((TaskSummary t) => t.listId == list.id).length;
  }

  String? _containerLabelFor(
    TaskSummary task,
    List<Project> projects,
    List<TaskList> lists,
  ) {
    if (_selectedListId != null) return null;
    final TaskList? list = task.listId == null
        ? null
        : lists.where((TaskList l) => l.id == task.listId).firstOrNull;
    if (_selectedProjectId != null) {
      return list?.name;
    }
    final Project? proj = task.projectId == null
        ? null
        : projects.where((Project p) => p.id == task.projectId).firstOrNull;
    if (proj != null && list != null) {
      return '${proj.name} / ${list.name}';
    }
    return proj?.name ?? list?.name;
  }

  String? _roleLabelFor(TaskSummary task, Map<String, TaskSummary> allById) {
    final PlanningController? planning = widget.planningController;
    if (planning == null) return null;
    return planning
        .effectiveRoleForTask(task, taskById: allById)
        ?.role
        .name;
  }

  void _selectAll() {
    setState(() {
      _selectedProjectId = null;
      _selectedListId = null;
      _resetPagination();
    });
  }

  void _selectProject(Project project) {
    setState(() {
      _selectedProjectId = project.id;
      _selectedListId = null;
      _collapsedProjects.remove(project.id);
      _resetPagination();
    });
  }

  void _selectList(TaskList list) {
    setState(() {
      final String? pid = list.projectId?.trim();
      _selectedProjectId = (pid == null || pid.isEmpty) ? null : pid;
      _selectedListId = list.id;
      if (_selectedProjectId != null) {
        _collapsedProjects.remove(_selectedProjectId);
      }
      _resetPagination();
    });
  }

  Future<void> _createProjectDialog() async {
    String rawName = '';
    String rawPrefix = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('New Project'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                decoration: const InputDecoration(labelText: 'Project name'),
                autofocus: true,
                onChanged: (String v) => rawName = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Key prefix (optional, e.g. CORE)',
                ),
                onChanged: (String v) => rawPrefix = v,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Create',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String name = rawName.trim();
    final String prefix = rawPrefix.trim().toUpperCase();
    if (ok == true && name.isNotEmpty) {
      final Project created = await widget.workspacesController.createProject(
        CreateProjectRequest(
          name: name,
          keyPrefix: prefix.isEmpty ? null : prefix,
        ),
        workspaceId: widget.filterWorkspaceId ?? widget.workspaceId,
      );
      if (mounted) {
        _selectProject(created);
      }
    }
  }

  Future<void> _createListDialog({String? initialProjectId}) async {
    final List<Project> projects = _scopedProjects();
    String rawName = '';
    String? chosenProjectId = initialProjectId != null &&
            projects.any((Project p) => p.id == initialProjectId)
        ? initialProjectId
        : null;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) => AlertDialog(
          title: Text(
            chosenProjectId == null
                ? 'New Standalone List'
                : 'New Project List',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  decoration: const InputDecoration(labelText: 'List name'),
                  autofocus: true,
                  onChanged: (String v) => rawName = v,
                ),
                const SizedBox(height: AsodyaSpacing.md),
                DropdownButtonFormField<String?>(
                  key: ValueKey<String?>('create_list_parent_$chosenProjectId'),
                  initialValue: chosenProjectId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Location (Parent Project)',
                  ),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Standalone List (Workspace root)'),
                    ),
                    for (final Project p in projects)
                      DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(
                          p.keyPrefix != null
                              ? 'Project: ${p.keyPrefix} · ${p.name}'
                              : 'Project: ${p.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (String? next) =>
                      setDialogState(() => chosenProjectId = next),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            AsodyaButton(
              label: 'Cancel',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AsodyaButton(
              label: 'Create',
              size: AsodyaButtonSize.small,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    final String name = rawName.trim();
    if (ok == true && name.isNotEmpty) {
      final Project? targetProject = chosenProjectId == null
          ? null
          : projects
              .where((Project p) => p.id == chosenProjectId)
              .firstOrNull;
      final String targetWsId = targetProject?.workspaceId ??
          widget.filterWorkspaceId ??
          widget.workspaceId;
      final TaskList created = await widget.workspacesController.createList(
        CreateListRequest(name: name, projectId: chosenProjectId),
        workspaceId: targetWsId,
      );
      if (mounted) {
        _selectList(created);
      }
    }
  }

  Future<void> _editProjectDialog(Project project) async {
    String rawName = project.name;
    String rawPrefix = project.keyPrefix ?? '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Edit Project'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                initialValue: project.name,
                decoration: const InputDecoration(labelText: 'Project name'),
                autofocus: true,
                onChanged: (String v) => rawName = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                initialValue: project.keyPrefix ?? '',
                decoration: const InputDecoration(
                  labelText: 'Key prefix (optional, e.g. CORE)',
                ),
                onChanged: (String v) => rawPrefix = v,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Save',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String name = rawName.trim();
    final String prefix = rawPrefix.trim().toUpperCase();
    if (ok != true || name.isEmpty || !mounted) {
      return;
    }
    try {
      await widget.workspacesController.updateProject(
        project.id,
        UpdateProjectRequest(
          name: name,
          keyPrefix: prefix.isEmpty
              ? const PatchValue<String>.clear()
              : PatchValue<String>.value(prefix),
        ),
        workspaceId: project.workspaceId,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _editListDialog(TaskList list, {required bool isProtected}) async {
    final List<Project> projects =
        widget.workspacesController.projectsFor(list.workspaceId);
    String rawName = list.name;
    String? chosenProjectId = list.projectId != null &&
            projects.any((Project p) => p.id == list.projectId)
        ? list.projectId
        : null;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) => AlertDialog(
          title: const Text('Edit List'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  initialValue: list.name,
                  decoration: const InputDecoration(labelText: 'List name'),
                  autofocus: true,
                  onChanged: (String v) => rawName = v,
                ),
                if (!isProtected) ...<Widget>[
                  const SizedBox(height: AsodyaSpacing.md),
                  DropdownButtonFormField<String?>(
                    key: ValueKey<String?>('edit_list_parent_$chosenProjectId'),
                    initialValue: chosenProjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Location (Parent Project)',
                    ),
                    items: <DropdownMenuItem<String?>>[
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Standalone List (Workspace root)'),
                      ),
                      for (final Project p in projects)
                        DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(
                            p.keyPrefix != null
                                ? 'Project: ${p.keyPrefix} · ${p.name}'
                                : 'Project: ${p.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (String? next) =>
                        setDialogState(() => chosenProjectId = next),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            AsodyaButton(
              label: 'Cancel',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AsodyaButton(
              label: 'Save',
              size: AsodyaButtonSize.small,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    final String name = rawName.trim();
    final bool projectChanged = !isProtected && chosenProjectId != list.projectId;
    if (ok != true ||
        name.isEmpty ||
        (name == list.name && !projectChanged) ||
        !mounted) {
      return;
    }
    try {
      final TaskList updated = await widget.workspacesController.updateList(
        list.id,
        UpdateListRequest(
          name: name,
          projectId: !projectChanged
              ? const PatchValue<String>.absent()
              : (chosenProjectId == null
                  ? const PatchValue<String>.clear()
                  : PatchValue<String>.value(chosenProjectId!)),
        ),
        workspaceId: list.workspaceId,
      );
      if (projectChanged) {
        widget.tasksController.syncListProjectId(
          list.workspaceId,
          updated.id,
          updated.projectId,
        );
      }
      if (mounted && _selectedListId == updated.id) {
        _selectList(updated);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _deleteProjectDialog(Project project) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Delete project "${project.name}"? Child lists inside this project will be removed, while tasks stay safely in the workspace.',
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Delete',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.workspacesController.deleteProject(
        project.id,
        workspaceId: project.workspaceId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (_selectedProjectId == project.id) {
          _selectedProjectId = null;
        }
        if (_selectedListId != null &&
            !_scopedLists().any((TaskList l) => l.id == _selectedListId)) {
          _selectedListId = null;
        }
        _resetPagination();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _deleteListDialog(TaskList list) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete List'),
        content: Text(
          'Delete list "${list.name}"? Tasks inside this list will remain safely in the workspace.',
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Delete',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.workspacesController.deleteList(
        list.id,
        workspaceId: list.workspaceId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (_selectedListId == list.id) {
          _selectedListId = null;
        }
        _resetPagination();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _bindRoleDialog({
    required RoleTargetType targetType,
    required String targetId,
    required String targetLabel,
  }) async {
    final PlanningController? planning = widget.planningController;
    if (planning == null) return;
    final UserRoleBinding? existing =
        planning.directRoleBinding(targetType, targetId);
    final List<UserRole> roles = planning.roles;
    String? chosenRoleId = existing?.userRoleId;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) => AlertDialog(
          title: Text('Life Role for $targetLabel'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: roles.isEmpty
                ? const Text(
                    'Create a Life Role in Goals & Roles first to bind it here.',
                  )
                : DropdownButtonFormField<String?>(
                    initialValue: roles.any((UserRole r) => r.id == chosenRoleId)
                        ? chosenRoleId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Life Role'),
                    items: <DropdownMenuItem<String?>>[
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None (inherit / unassigned)'),
                      ),
                      for (final UserRole r in roles)
                        DropdownMenuItem<String?>(
                          value: r.id,
                          child: Text(r.name),
                        ),
                    ],
                    onChanged: (String? next) =>
                        setDialogState(() => chosenRoleId = next),
                  ),
          ),
          actions: <Widget>[
            AsodyaButton(
              label: 'Cancel',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            if (roles.isNotEmpty)
              AsodyaButton(
                label: 'Save',
                size: AsodyaButtonSize.small,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      if (chosenRoleId == null) {
        await planning.unbindRole(targetType: targetType, targetId: targetId);
      } else {
        await planning.bindRole(
          targetType: targetType,
          targetId: targetId,
          userRoleId: chosenRoleId!,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _linkGoalsDialog({
    required GoalTargetType targetType,
    required String targetId,
    required String targetLabel,
  }) async {
    final PlanningController? planning = widget.planningController;
    if (planning == null) return;
    final List<GoalSummary> goals = planning.goals;
    final Set<String> initialIds = planning
        .goalsLinkedTo(targetType, targetId)
        .map((GoalSummary g) => g.id)
        .toSet();
    final Set<String> selectedIds = Set<String>.from(initialIds);

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialogState) => AlertDialog(
          title: Text('Link Goals to $targetLabel'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 360),
            child: goals.isEmpty
                ? const Text(
                    'Create a Goal in Goals & Roles first to link it here.',
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final GoalSummary goal in goals)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: selectedIds.contains(goal.id),
                            title: Text(goal.title),
                            onChanged: (bool? checked) {
                              setDialogState(() {
                                if (checked == true) {
                                  selectedIds.add(goal.id);
                                } else {
                                  selectedIds.remove(goal.id);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
          ),
          actions: <Widget>[
            AsodyaButton(
              label: 'Cancel',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            if (goals.isNotEmpty)
              AsodyaButton(
                label: 'Apply',
                size: AsodyaButtonSize.small,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      for (final String added in selectedIds.difference(initialIds)) {
        await planning.linkGoalTarget(
          goalId: added,
          targetType: targetType,
          targetId: targetId,
        );
      }
      for (final String removed in initialIds.difference(selectedIds)) {
        await planning.unlinkGoalTarget(
          goalId: removed,
          targetType: targetType,
          targetId: targetId,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _quickAddInStatus(
    TaskStatus status, {
    String? targetWorkspaceId,
  }) async {
    String rawTitle = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Add to ${taskStatusLabel(status)}'),
        content: TextFormField(
          decoration: const InputDecoration(labelText: 'Task title'),
          autofocus: true,
          onChanged: (String v) => rawTitle = v,
          onFieldSubmitted: (_) => Navigator.of(ctx).pop(true),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Cancel',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AsodyaButton(
            label: 'Create',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String title = rawTitle.trim();
    if (ok == true && title.isNotEmpty) {
      await widget.tasksController.createTask(
        targetWorkspaceId ?? widget.filterWorkspaceId ?? widget.workspaceId,
        CreateTaskRequest(
          title: title,
          status: status,
          projectId: _selectedProjectId,
          listId: _selectedListId,
          taskKind: _selectedProjectId != null
              ? TaskKind.workItem
              : TaskKind.todo,
        ),
      );
    }
  }

  Future<void> _moveTaskToStatus(TaskSummary task, TaskStatus next) async {
    if (task.status == next) {
      return;
    }
    await widget.tasksController.updateTask(
      task.id,
      UpdateTaskRequest(status: next, revision: task.revision),
    );
  }

  Future<void> _openMobileTreeSheet(
    BuildContext context,
    Workspace? activeWs,
    List<Project> projects,
    List<TaskList> allLists,
    List<TaskSummary> topLevelTasks,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AsodyaThemeExtension.of(context).colors.surfaceL1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AsodyaRadius.modal),
        ),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.72,
            child: _buildHierarchyTreeContent(
              sheetContext,
              AsodyaThemeExtension.of(sheetContext).colors,
              activeWs: activeWs,
              projects: projects,
              allLists: allLists,
              topLevelTasks: topLevelTasks,
              inBottomSheet: true,
              onCloseSheet: () => Navigator.of(sheetContext).maybePop(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.workspacesController,
        widget.tasksController,
        if (widget.planningController != null) widget.planningController!,
      ]),
      builder: (BuildContext context, Widget? _) {
        final List<Project> projects = _scopedProjects();
        final List<TaskList> lists = _scopedLists();
        final Workspace? activeWs = widget.workspacesController.workspaces
            .where(
              (Workspace w) =>
                  w.id == (widget.filterWorkspaceId ?? widget.workspaceId),
            )
            .firstOrNull;
        final Project? selectedProject = _selectedProjectId == null
            ? null
            : projects
                .where((Project p) => p.id == _selectedProjectId)
                .firstOrNull;
        final TaskList? selectedList = _selectedListId == null
            ? null
            : lists.where((TaskList l) => l.id == _selectedListId).firstOrNull;
        final Workspace? selectedListWs = selectedList == null
            ? activeWs
            : widget.workspacesController.workspaces
                .where((Workspace w) => w.id == selectedList.workspaceId)
                .firstOrNull;
        final bool selectedListProtected = selectedList == null
            ? true
            : selectedList.isProtected(
                workspace: selectedListWs,
                allWorkspaceLists: widget.workspacesController.listsFor(
                  selectedList.workspaceId,
                ),
              );
        final Map<String, TaskSummary> allById =
            widget.tasksController.allTasksById;
        final List<TaskSummary> scopedPool =
            _scopedTasksPool(widget.tasksController);
        final List<TaskSummary> tasks = _filteredTasks(
          scopedPool,
          lists,
          allById,
        );
        final String writeWsId =
            _effectiveWriteWorkspaceId(selectedProject, selectedList);

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final bool isMobile = AsodyaSpacing.isMobile(width);
            final bool showSideRail = width >= 900 && !_explorerCollapsed;
            final double boardCanvasWidth =
                showSideRail ? (width - 264).clamp(320, 4000) : width;

            final Widget canvas = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildScopeHeader(
                  context,
                  tokens,
                  activeWs: activeWs,
                  projects: projects,
                  allLists: lists,
                  topLevelTasks: scopedPool,
                  matchedCount: tasks.length,
                  selectedProject: selectedProject,
                  selectedList: selectedList,
                  selectedListProtected: selectedListProtected,
                  isWide: width >= 900,
                ),
                if (_filtersExpanded)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AsodyaSpacing.md,
                      AsodyaSpacing.sm,
                      AsodyaSpacing.md,
                      0,
                    ),
                    child: TaskStructuredFilterBar(
                      filter: _staticFilter,
                      workspacesController: widget.workspacesController,
                      planningController: widget.planningController,
                      showWorkspaceFacet: _isAllWorkspaces,
                      showContainerFacets: false,
                      showSubtaskToggle: true,
                      scopeWorkspaceId: widget.filterWorkspaceId,
                      matchedCount: tasks.length,
                      totalCount: scopedPool.length,
                      onChanged: (TaskStaticFilter next) => setState(() {
                        _staticFilter = next;
                        _columnWindowStart = 0;
                        _resetPagination();
                      }),
                    ),
                  ),
                Expanded(
                  child: !_boardMode
                      ? _buildStructuredList(
                          context,
                          tasks,
                          projects: projects,
                          lists: lists,
                          allById: allById,
                          writeWsId: writeWsId,
                        )
                      : (isMobile
                          ? _buildMobileStatusView(
                              context,
                              tokens,
                              tasks,
                              projects: projects,
                              lists: lists,
                              allById: allById,
                            )
                          : _buildDesktopKanbanBoard(
                              context,
                              tokens,
                              tasks,
                              boardWidth: boardCanvasWidth,
                              projects: projects,
                              lists: lists,
                              allById: allById,
                              writeWsId: writeWsId,
                            )),
                ),
              ],
            );

            if (!showSideRail) {
              return canvas;
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  key: TasksKanbanView.explorerRailKey,
                  width: 264,
                  decoration: BoxDecoration(
                    color: tokens.surfaceL1,
                    border: Border(right: BorderSide(color: tokens.border)),
                  ),
                  child: _buildHierarchyTreeContent(
                    context,
                    tokens,
                    activeWs: activeWs,
                    projects: projects,
                    allLists: lists,
                    topLevelTasks: scopedPool,
                    inBottomSheet: false,
                  ),
                ),
                Expanded(child: canvas),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildScopeHeader(
    BuildContext context,
    AsodyaColorTokens tokens, {
    required Workspace? activeWs,
    required List<Project> projects,
    required List<TaskList> allLists,
    required List<TaskSummary> topLevelTasks,
    required int matchedCount,
    required Project? selectedProject,
    required TaskList? selectedList,
    required bool selectedListProtected,
    required bool isWide,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String wsName =
        _isAllWorkspaces ? 'All Workspaces' : (activeWs?.name ?? 'Workspace');
    final PlanningController? planning = widget.planningController;

    final RoleTargetType? activeRoleTargetType = selectedList != null
        ? RoleTargetType.list
        : (selectedProject != null ? RoleTargetType.project : null);
    final String? activeRoleTargetId = selectedList?.id ?? selectedProject?.id;
    final GoalTargetType? activeGoalTargetType = selectedList != null
        ? GoalTargetType.list
        : (selectedProject != null ? GoalTargetType.project : null);
    final String? activeTargetLabel = selectedList != null
        ? 'List "${selectedList.name}"'
        : (selectedProject != null ? 'Project "${selectedProject.name}"' : null);

    UserRole? boundRole;
    List<GoalSummary> linkedGoals = const <GoalSummary>[];
    if (planning != null &&
        activeRoleTargetType != null &&
        activeRoleTargetId != null) {
      final UserRoleBinding? rb = planning.directRoleBinding(
        activeRoleTargetType,
        activeRoleTargetId,
      );
      if (rb != null) {
        boundRole = planning.roles
            .where((UserRole r) => r.id == rb.userRoleId)
            .firstOrNull;
      }
      if (activeGoalTargetType != null) {
        linkedGoals = planning.goalsLinkedTo(
          activeGoalTargetType,
          activeRoleTargetId,
        );
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: AsodyaSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceL1,
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Row 1: Explorer toggle / Breadcrumb path + View controls.
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (isWide)
                IconButton(
                  tooltip: _explorerCollapsed
                      ? 'Show Projects & Lists explorer'
                      : 'Hide Projects & Lists explorer',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(
                    () => _explorerCollapsed = !_explorerCollapsed,
                  ),
                  icon: Icon(
                    _explorerCollapsed ? Icons.chevron_right : Icons.chevron_left,
                    size: 18,
                    color: tokens.inkMuted,
                  ),
                )
              else
                AsodyaButton(
                  key: TasksKanbanView.browseTreeButtonKey,
                  label: 'Projects & Lists',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  leading: const AsodyaIcon(AsodyaIcons.list, size: 13),
                  onPressed: () => _openMobileTreeSheet(
                    context,
                    activeWs,
                    projects,
                    allLists,
                    topLevelTasks,
                  ),
                ),

              // Breadcrumb trail.
              KeyedSubtree(
                key: TasksKanbanView.breadcrumbKey,
                child: Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: _selectAll,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        child: Text(
                          wsName,
                          style: textTheme.labelLarge?.copyWith(
                            color: selectedProject == null &&
                                    selectedList == null
                                ? tokens.inkPrimary
                                : tokens.inkMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (selectedProject != null) ...<Widget>[
                      Text(
                        '/',
                        style: textTheme.labelMedium
                            ?.copyWith(color: tokens.inkMuted),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => _selectProject(selectedProject),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Text(
                            selectedProject.keyPrefix != null
                                ? '${selectedProject.keyPrefix}: ${selectedProject.name}'
                                : selectedProject.name,
                            style: textTheme.labelLarge?.copyWith(
                              color: selectedList == null
                                  ? tokens.brandPurple
                                  : tokens.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (selectedList != null) ...<Widget>[
                      Text(
                        '/',
                        style: textTheme.labelMedium
                            ?.copyWith(color: tokens.inkMuted),
                      ),
                      AsodyaBadge(
                        label: selectedProject == null
                            ? 'Standalone: ${selectedList.name}'
                            : 'List: ${selectedList.name}',
                        leading: const AsodyaIcon(AsodyaIcons.list, size: 11),
                        tone: AsodyaBadgeTone.success,
                      ),
                    ],
                    if (selectedProject == null && selectedList == null)
                      AsodyaBadge(
                        label: 'All Workspace Tasks',
                        tone: AsodyaBadgeTone.info,
                      ),
                  ],
                ),
              ),

              if (!isWide || _explorerCollapsed) ...<Widget>[
                AsodyaButton(
                  key: TasksKanbanView.createProjectButtonKey,
                  label: 'Project',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  leading: const AsodyaIcon(AsodyaIcons.add, size: 13),
                  onPressed: _createProjectDialog,
                ),
                AsodyaButton(
                  key: TasksKanbanView.createListButtonKey,
                  label: 'List',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  leading: const AsodyaIcon(AsodyaIcons.add, size: 13),
                  onPressed: () =>
                      _createListDialog(initialProjectId: _selectedProjectId),
                ),
              ],

              if (selectedProject != null && selectedList == null) ...<Widget>[
                AsodyaButton(
                  key: TasksKanbanView.editProjectButtonKey,
                  label: 'Edit Project',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  leading: const AsodyaIcon(AsodyaIcons.edit, size: 13),
                  onPressed: () => _editProjectDialog(selectedProject),
                ),
                AsodyaButton(
                  key: TasksKanbanView.deleteProjectButtonKey,
                  label: 'Delete Project',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.danger,
                  leading: const AsodyaIcon(AsodyaIcons.delete, size: 13),
                  onPressed: () => _deleteProjectDialog(selectedProject),
                ),
              ],

              if (selectedList != null && !selectedListProtected) ...<Widget>[
                AsodyaButton(
                  key: TasksKanbanView.editListButtonKey,
                  label: 'Edit List',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  leading: const AsodyaIcon(AsodyaIcons.edit, size: 13),
                  onPressed: () => _editListDialog(
                    selectedList,
                    isProtected: false,
                  ),
                ),
                AsodyaButton(
                  key: TasksKanbanView.deleteListButtonKey,
                  label: 'Delete List',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.danger,
                  leading: const AsodyaIcon(AsodyaIcons.delete, size: 13),
                  onPressed: () => _deleteListDialog(selectedList),
                ),
              ] else if (selectedList != null && selectedListProtected)
                Tooltip(
                  message:
                      'Default and app-integration lists cannot be deleted',
                  child: AsodyaBadge(
                    label: 'Protected',
                    leading: const AsodyaIcon(AsodyaIcons.shield, size: 11),
                    tone: AsodyaBadgeTone.neutral,
                  ),
                ),

              AsodyaBadge(
                key: TasksKanbanView.includeSubtasksChipKey,
                label: _staticFilter.includeSubtasks
                    ? 'Subtasks: Shown ($matchedCount)'
                    : 'Subtasks: Hidden ($matchedCount)',
                tone: _staticFilter.includeSubtasks
                    ? AsodyaBadgeTone.info
                    : AsodyaBadgeTone.neutral,
                onTap: () => setState(() {
                  _staticFilter = _staticFilter.copyWith(
                    includeSubtasks: !_staticFilter.includeSubtasks,
                  );
                  _resetPagination();
                }),
              ),
              AsodyaButton(
                key: TasksKanbanView.toggleFiltersButtonKey,
                label: _staticFilter.hasActiveFilters
                    ? 'Filters (${_staticFilter.activeFacetCount})'
                    : 'Filters',
                size: AsodyaButtonSize.small,
                variant: _filtersExpanded || _staticFilter.hasActiveFilters
                    ? AsodyaButtonVariant.secondary
                    : AsodyaButtonVariant.ghost,
                leading: const AsodyaIcon(AsodyaIcons.filter, size: 13),
                onPressed: () =>
                    setState(() => _filtersExpanded = !_filtersExpanded),
              ),
              AsodyaButton(
                key: TasksKanbanView.viewModeToggleKey,
                label: _boardMode ? 'List View' : 'Kanban Board',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                leading: AsodyaIcon(
                  _boardMode ? AsodyaIcons.list : AsodyaIcons.kanban,
                  size: 14,
                ),
                onPressed: () => setState(() => _boardMode = !_boardMode),
              ),
            ],
          ),

          // Row 2: Inline Role & Goal binding chips for selected Project/List.
          if (planning != null &&
              activeRoleTargetType != null &&
              activeRoleTargetId != null &&
              activeGoalTargetType != null &&
              activeTargetLabel != null) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.xs),
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AsodyaBadge(
                  key: const ValueKey<String>('tasks_kanban_bind_role_chip'),
                  label: boundRole != null
                      ? 'Role: ${boundRole.name}'
                      : '+ Bind Role',
                  tone: boundRole != null
                      ? AsodyaBadgeTone.info
                      : AsodyaBadgeTone.neutral,
                  onTap: () => _bindRoleDialog(
                    targetType: activeRoleTargetType,
                    targetId: activeRoleTargetId,
                    targetLabel: activeTargetLabel,
                  ),
                ),
                for (final GoalSummary g in linkedGoals)
                  AsodyaBadge(
                    label: 'Goal: ${g.title}',
                    tone: AsodyaBadgeTone.success,
                    onTap: () => _linkGoalsDialog(
                      targetType: activeGoalTargetType,
                      targetId: activeRoleTargetId,
                      targetLabel: activeTargetLabel,
                    ),
                  ),
                AsodyaBadge(
                  key: const ValueKey<String>('tasks_kanban_link_goal_chip'),
                  label: linkedGoals.isEmpty ? '+ Link Goal' : 'Edit Goals',
                  tone: AsodyaBadgeTone.neutral,
                  onTap: () => _linkGoalsDialog(
                    targetType: activeGoalTargetType,
                    targetId: activeRoleTargetId,
                    targetLabel: activeTargetLabel,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHierarchyTreeContent(
    BuildContext context,
    AsodyaColorTokens tokens, {
    required Workspace? activeWs,
    required List<Project> projects,
    required List<TaskList> allLists,
    required List<TaskSummary> topLevelTasks,
    required bool inBottomSheet,
    VoidCallback? onCloseSheet,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<TaskList> standaloneLists = allLists
        .where((TaskList l) => l.projectId == null || l.projectId!.trim().isEmpty)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AsodyaSpacing.md,
            AsodyaSpacing.sm,
            AsodyaSpacing.xs,
            AsodyaSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _isAllWorkspaces
                      ? 'All Workspaces'
                      : (activeWs?.name ?? 'Workspace Explorer'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (inBottomSheet && onCloseSheet != null)
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: onCloseSheet,
                  icon: Icon(Icons.close, size: 18, color: tokens.inkMuted),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: tokens.border),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AsodyaSpacing.sm),
            children: <Widget>[
              // All Workspace Tasks root item.
              _buildTreeItemTile(
                context,
                tokens,
                label: 'All Workspace Tasks',
                count: topLevelTasks.length,
                selected: _selectedProjectId == null && _selectedListId == null,
                leading: AsodyaIcon(
                  AsodyaIcons.kanban,
                  size: 14,
                  color: _selectedProjectId == null && _selectedListId == null
                      ? tokens.brandPurple
                      : tokens.inkMuted,
                ),
                onTap: () {
                  _selectAll();
                  onCloseSheet?.call();
                },
              ),

              const SizedBox(height: AsodyaSpacing.md),

              // Section 1: STANDALONE LISTS (workspace root, projectId == null).
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'STANDALONE LISTS',
                      style: textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  IconButton(
                    key: !inBottomSheet
                        ? TasksKanbanView.createListButtonKey
                        : null,
                    tooltip: 'New standalone list',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      onCloseSheet?.call();
                      _createListDialog(initialProjectId: null);
                    },
                    icon: AsodyaIcon(
                      AsodyaIcons.add,
                      size: 14,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
              if (standaloneLists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AsodyaSpacing.sm,
                    vertical: 4,
                  ),
                  child: Text(
                    'No standalone lists.',
                    style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                )
              else
                for (final TaskList list in standaloneLists)
                  _buildListTreeTile(
                    context,
                    tokens,
                    list: list,
                    activeWs: activeWs,
                    allLists: allLists,
                    count: _taskCountForList(list, topLevelTasks),
                    indent: 0,
                    onSelected: () {
                      _selectList(list);
                      onCloseSheet?.call();
                    },
                  ),

              const SizedBox(height: AsodyaSpacing.md),

              // Section 2: PROJECTS -> nested Child Lists ONLY.
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'PROJECTS',
                      style: textTheme.labelSmall?.copyWith(
                        color: tokens.inkMuted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  IconButton(
                    key: !inBottomSheet
                        ? TasksKanbanView.createProjectButtonKey
                        : null,
                    tooltip: 'New project',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      onCloseSheet?.call();
                      _createProjectDialog();
                    },
                    icon: AsodyaIcon(
                      AsodyaIcons.add,
                      size: 14,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
              if (projects.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AsodyaSpacing.sm,
                    vertical: 4,
                  ),
                  child: Text(
                    'No projects yet. Create one to group child lists.',
                    style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                )
              else
                for (final Project project in projects) ...<Widget>[
                  _buildProjectTreeBranch(
                    context,
                    tokens,
                    project: project,
                    activeWs: activeWs,
                    allLists: allLists,
                    topLevelTasks: topLevelTasks,
                    onCloseSheet: onCloseSheet,
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProjectTreeBranch(
    BuildContext context,
    AsodyaColorTokens tokens, {
    required Project project,
    required Workspace? activeWs,
    required List<TaskList> allLists,
    required List<TaskSummary> topLevelTasks,
    VoidCallback? onCloseSheet,
  }) {
    final bool expanded = !_collapsedProjects.contains(project.id);
    final bool selected =
        _selectedProjectId == project.id && _selectedListId == null;
    final List<TaskList> childLists = allLists
        .where((TaskList l) => l.projectId == project.id)
        .toList(growable: false);
    final int projectCount =
        _taskCountForProject(project, topLevelTasks, allLists);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: TasksKanbanView.projectTreeNodeKey(project.id),
          margin: const EdgeInsets.only(bottom: 2),
          decoration: BoxDecoration(
            color: selected
                ? tokens.brandPurple.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: <Widget>[
              IconButton(
                tooltip: expanded ? 'Collapse project' : 'Expand project',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 28),
                onPressed: () => setState(() {
                  if (expanded) {
                    _collapsedProjects.add(project.id);
                  } else {
                    _collapsedProjects.remove(project.id);
                  }
                }),
                icon: Icon(
                  expanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  size: 16,
                  color: tokens.inkMuted,
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    _selectProject(project);
                    onCloseSheet?.call();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.folder_outlined,
                          size: 14,
                          color: selected ? tokens.brandPurple : tokens.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            project.keyPrefix != null
                                ? '${project.keyPrefix} · ${project.name}'
                                : project.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: selected
                                      ? tokens.brandPurple
                                      : tokens.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        Text(
                          '$projectCount',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: TasksKanbanView.projectAddListButtonKey(project.id),
                tooltip: 'Add list to ${project.name}',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 28),
                onPressed: () {
                  onCloseSheet?.call();
                  _createListDialog(initialProjectId: project.id);
                },
                icon: AsodyaIcon(
                  AsodyaIcons.add,
                  size: 13,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
        ),
        if (expanded) ...<Widget>[
          if (childLists.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 28, top: 2, bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  onCloseSheet?.call();
                  _createListDialog(initialProjectId: project.id);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '+ Add list to ${project.name}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                  ),
                ),
              ),
            )
          else
            for (final TaskList child in childLists)
              _buildListTreeTile(
                context,
                tokens,
                list: child,
                activeWs: activeWs,
                allLists: allLists,
                count: _taskCountForList(child, topLevelTasks),
                indent: 22,
                onSelected: () {
                  _selectList(child);
                  onCloseSheet?.call();
                },
              ),
        ],
      ],
    );
  }

  Widget _buildListTreeTile(
    BuildContext context,
    AsodyaColorTokens tokens, {
    required TaskList list,
    required Workspace? activeWs,
    required List<TaskList> allLists,
    required int count,
    required double indent,
    required VoidCallback onSelected,
  }) {
    final bool selected = _selectedListId == list.id;
    final bool protected = list.isProtected(
      workspace: activeWs,
      allWorkspaceLists: allLists,
    );
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: _buildTreeItemTile(
        context,
        tokens,
        key: TasksKanbanView.listTreeNodeKey(list.id),
        label: list.name,
        count: count,
        selected: selected,
        leading: AsodyaIcon(
          protected ? AsodyaIcons.shield : AsodyaIcons.list,
          size: 13,
          color: selected ? tokens.brandGreen : tokens.inkMuted,
        ),
        onTap: onSelected,
      ),
    );
  }

  Widget _buildTreeItemTile(
    BuildContext context,
    AsodyaColorTokens tokens, {
    Key? key,
    required String label,
    required int count,
    required bool selected,
    required Widget leading,
    required VoidCallback onTap,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: selected
            ? tokens.brandPurple.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: <Widget>[
              leading,
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color:
                            selected ? tokens.brandPurple : tokens.inkPrimary,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStructuredList(
    BuildContext context,
    List<TaskSummary> tasks, {
    required List<Project> projects,
    required List<TaskList> lists,
    required Map<String, TaskSummary> allById,
    required String writeWsId,
  }) {
    if (tasks.isEmpty) {
      return AsodyaEmptyState(
        state: AsodyaVisualState.emptyProjects,
        title: 'No matching items',
        body: 'Create a task or adjust your active project, list, or filters.',
        primaryActionLabel: 'Add Task',
        onPrimaryAction: () =>
            _quickAddInStatus(TaskStatus.todo, targetWorkspaceId: writeWsId),
      );
    }
    final int totalPages = ((tasks.length - 1) ~/ _listPageSize) + 1;
    final int safePage = _listPage.clamp(0, totalPages - 1);
    final int start = safePage * _listPageSize;
    final int end = (start + _listPageSize).clamp(0, tasks.length);
    final List<TaskSummary> pageItems = tasks.sublist(start, end);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(AsodyaSpacing.lg),
            itemCount: pageItems.length,
            separatorBuilder: (BuildContext _, int _) =>
                const SizedBox(height: AsodyaSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final TaskSummary task = pageItems[index];
              final String? parentTitle =
                  (task.parentTaskId != null && task.parentTaskId!.isNotEmpty)
                      ? allById[task.parentTaskId!]?.title
                      : null;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: TaskSummaryCard(
                    task: task,
                    selected:
                        widget.tasksController.selectedTask?.id == task.id,
                    subtaskCount:
                        widget.tasksController.descendantCountFor(task.id),
                    parentTitle: parentTitle,
                    roleLabel: _roleLabelFor(task, allById),
                    containerLabel: _containerLabelFor(task, projects, lists),
                    onTap: () => widget.onInspectTask(task),
                    onToggleComplete: () =>
                        widget.tasksController.toggleTaskCompleted(task),
                  ),
                ),
              );
            },
          ),
        ),
        if (totalPages > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AsodyaSpacing.lg,
              0,
              AsodyaSpacing.lg,
              AsodyaSpacing.md,
            ),
            child: AsodyaPaginationBar(
              page: safePage,
              totalPages: totalPages,
              summaryText:
                  'Showing ${start + 1}-$end of ${tasks.length} tasks',
              onPageChanged: (int next) => setState(() => _listPage = next),
            ),
          ),
      ],
    );
  }

  List<TaskStatus> _activeStatuses() {
    if (_staticFilter.statuses.isEmpty) {
      return TaskStatus.values;
    }
    return TaskStatus.values
        .where(_staticFilter.statuses.contains)
        .toList(growable: false);
  }

  Widget _buildMobileStatusView(
    BuildContext context,
    AsodyaColorTokens tokens,
    List<TaskSummary> tasks, {
    required List<Project> projects,
    required List<TaskList> lists,
    required Map<String, TaskSummary> allById,
  }) {
    final List<TaskStatus> statuses = _activeStatuses();
    final TaskStatus active = statuses.contains(_mobileActiveColumn)
        ? _mobileActiveColumn
        : statuses.first;
    final List<TaskSummary> columnItems =
        tasks.where((TaskSummary t) => t.status == active).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AsodyaSpacing.md),
          child: Row(
            children: <Widget>[
              for (final TaskStatus s in statuses) ...<Widget>[
                AsodyaButton(
                  key: TasksKanbanView.statusJumpChipKey(s),
                  label:
                      '${taskStatusLabel(s)} (${tasks.where((TaskSummary t) => t.status == s).length})',
                  size: AsodyaButtonSize.small,
                  variant: active == s
                      ? AsodyaButtonVariant.primary
                      : AsodyaButtonVariant.secondary,
                  onPressed: () => setState(() => _mobileActiveColumn = s),
                ),
                const SizedBox(width: AsodyaSpacing.xs),
              ],
            ],
          ),
        ),
        Expanded(
          child: _buildColumnBody(
            context,
            tokens,
            active,
            columnItems,
            projects: projects,
            lists: lists,
            allById: allById,
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopKanbanBoard(
    BuildContext context,
    AsodyaColorTokens tokens,
    List<TaskSummary> tasks, {
    required double boardWidth,
    required List<Project> projects,
    required List<TaskList> lists,
    required Map<String, TaskSummary> allById,
    required String writeWsId,
  }) {
    final List<TaskStatus> allStatuses = _activeStatuses();
    final int maxVisibleCols = boardWidth >= 740 ? 3 : 2;
    final bool needsHorizontalPaging = allStatuses.length > maxVisibleCols;
    final int maxStart = needsHorizontalPaging
        ? allStatuses.length - maxVisibleCols
        : 0;
    final int safeStart = _columnWindowStart.clamp(0, maxStart);
    final List<TaskStatus> visibleStatuses =
        (!_showAllColumns && needsHorizontalPaging)
            ? allStatuses.sublist(safeStart, safeStart + maxVisibleCols)
            : allStatuses;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Horizontal column navigation + status quick-jump strip.
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AsodyaSpacing.md,
            vertical: AsodyaSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: tokens.surfaceL2,
            border: Border(bottom: BorderSide(color: tokens.border)),
          ),
          child: Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Wrap(
                spacing: AsodyaSpacing.xs,
                runSpacing: AsodyaSpacing.xs,
                children: <Widget>[
                  for (int i = 0; i < allStatuses.length; i++) ...<Widget>[
                    Builder(
                      builder: (BuildContext context) {
                        final TaskStatus s = allStatuses[i];
                        final int count = tasks
                            .where((TaskSummary t) => t.status == s)
                            .length;
                        final bool isVisible = visibleStatuses.contains(s);
                        return InkWell(
                          key: TasksKanbanView.statusJumpChipKey(s),
                          borderRadius: AsodyaRadius.controlBorder,
                          onTap: () {
                            if (_showAllColumns || !needsHorizontalPaging) {
                              return;
                            }
                            setState(() {
                              if (i < safeStart) {
                                _columnWindowStart = i;
                              } else if (i >= safeStart + maxVisibleCols) {
                                _columnWindowStart =
                                    (i - maxVisibleCols + 1).clamp(0, maxStart);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isVisible
                                  ? tokens.brandPurple.withValues(alpha: 0.12)
                                  : tokens.surfaceL1,
                              borderRadius: AsodyaRadius.controlBorder,
                              border: Border.all(
                                color: isVisible
                                    ? tokens.brandPurple
                                    : tokens.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: taskStatusAccentColor(s, tokens),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${taskStatusLabel(s)} ($count)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: isVisible
                                            ? tokens.brandPurple
                                            : tokens.inkMuted,
                                        fontWeight: isVisible
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
              if (needsHorizontalPaging)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (!_showAllColumns) ...<Widget>[
                      IconButton(
                        key: TasksKanbanView.columnPrevWindowKey,
                        tooltip: 'Previous status columns',
                        visualDensity: VisualDensity.compact,
                        onPressed: safeStart > 0
                            ? () => setState(
                                  () => _columnWindowStart = safeStart - 1,
                                )
                            : null,
                        icon: const Icon(Icons.chevron_left, size: 18),
                      ),
                      Text(
                        'Columns ${safeStart + 1}-${safeStart + visibleStatuses.length} of ${allStatuses.length}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: tokens.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      IconButton(
                        key: TasksKanbanView.columnNextWindowKey,
                        tooltip: 'Next status columns',
                        visualDensity: VisualDensity.compact,
                        onPressed: safeStart < maxStart
                            ? () => setState(
                                  () => _columnWindowStart = safeStart + 1,
                                )
                            : null,
                        icon: const Icon(Icons.chevron_right, size: 18),
                      ),
                    ],
                    AsodyaButton(
                      key: TasksKanbanView.columnWindowModeToggleKey,
                      label: _showAllColumns
                          ? 'Limit $maxVisibleCols'
                          : 'All ${allStatuses.length}',
                      size: AsodyaButtonSize.small,
                      variant: AsodyaButtonVariant.ghost,
                      onPressed: () =>
                          setState(() => _showAllColumns = !_showAllColumns),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Expanded(
          child: (!_showAllColumns || !needsHorizontalPaging)
              ? Padding(
                  padding: const EdgeInsets.all(AsodyaSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (int i = 0; i < visibleStatuses.length; i++) ...<Widget>[
                        Expanded(
                          child: _buildKanbanColumn(
                            context,
                            tokens,
                            visibleStatuses[i],
                            tasks
                                .where(
                                  (TaskSummary t) =>
                                      t.status == visibleStatuses[i],
                                )
                                .toList(),
                            projects: projects,
                            lists: lists,
                            allById: allById,
                            writeWsId: writeWsId,
                          ),
                        ),
                        if (i + 1 < visibleStatuses.length)
                          const SizedBox(width: AsodyaSpacing.md),
                      ],
                    ],
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(AsodyaSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final TaskStatus status in visibleStatuses) ...<Widget>[
                        SizedBox(
                          width: 296,
                          child: _buildKanbanColumn(
                            context,
                            tokens,
                            status,
                            tasks
                                .where((TaskSummary t) => t.status == status)
                                .toList(),
                            projects: projects,
                            lists: lists,
                            allById: allById,
                            writeWsId: writeWsId,
                          ),
                        ),
                        const SizedBox(width: AsodyaSpacing.md),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildKanbanColumn(
    BuildContext context,
    AsodyaColorTokens tokens,
    TaskStatus status,
    List<TaskSummary> items, {
    required List<Project> projects,
    required List<TaskList> lists,
    required Map<String, TaskSummary> allById,
    required String writeWsId,
  }) {
    return DragTarget<TaskSummary>(
      onWillAcceptWithDetails: (DragTargetDetails<TaskSummary> d) =>
          d.data.status != status,
      onAcceptWithDetails: (DragTargetDetails<TaskSummary> d) =>
          _moveTaskToStatus(d.data, status),
      builder: (
        BuildContext context,
        List<TaskSummary?> candidateData,
        List<dynamic> rejectedData,
      ) {
        final bool hovering = candidateData.isNotEmpty;
        return Container(
          key: TasksKanbanView.columnKey(status),
          decoration: BoxDecoration(
            color: tokens.surfaceL1,
            borderRadius: AsodyaRadius.forAccentEdge(
              AsodyaAccentEdge.top,
              baseRadius: AsodyaRadius.card,
            ),
            border: Border.all(
              color: hovering ? tokens.brandPurple : tokens.border,
              width: hovering ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                height: AsodyaRadius.accentStripeThickness,
                color: taskStatusAccentColor(status, tokens),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AsodyaSpacing.md,
                  vertical: AsodyaSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    AsodyaIcon(
                      taskStatusIcon(status),
                      size: 15,
                      color: taskStatusAccentColor(status, tokens),
                    ),
                    const SizedBox(width: AsodyaSpacing.xs),
                    Expanded(
                      child: Text(
                        taskStatusLabel(status),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: tokens.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    AsodyaBadge(
                      label: '${items.length}',
                      tone: AsodyaBadgeTone.neutral,
                    ),
                    const SizedBox(width: AsodyaSpacing.xs),
                    IconButton(
                      tooltip: 'Add task to ${taskStatusLabel(status)}',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _quickAddInStatus(
                        status,
                        targetWorkspaceId: writeWsId,
                      ),
                      icon: AsodyaIcon(
                        AsodyaIcons.add,
                        size: 14,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: tokens.border),
              Expanded(
                child: _buildColumnBody(
                  context,
                  tokens,
                  status,
                  items,
                  projects: projects,
                  lists: lists,
                  allById: allById,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildColumnBody(
    BuildContext context,
    AsodyaColorTokens tokens,
    TaskStatus status,
    List<TaskSummary> items, {
    required List<Project> projects,
    required List<TaskList> lists,
    required Map<String, TaskSummary> allById,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AsodyaSpacing.lg),
          child: Text(
            'Drop a task here or add one.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.inkMuted,
                ),
          ),
        ),
      );
    }

    final int totalPages = ((items.length - 1) ~/ _columnPageSize) + 1;
    final int safePage =
        (_columnPageByStatus[status] ?? 0).clamp(0, totalPages - 1);
    final int start = safePage * _columnPageSize;
    final int end = (start + _columnPageSize).clamp(0, items.length);
    final List<TaskSummary> pageItems = items.sublist(start, end);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(AsodyaSpacing.sm),
            itemCount: pageItems.length,
            separatorBuilder: (BuildContext _, int _) =>
                const SizedBox(height: AsodyaSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final TaskSummary task = pageItems[index];
              final String? parentTitle =
                  (task.parentTaskId != null && task.parentTaskId!.isNotEmpty)
                      ? allById[task.parentTaskId!]?.title
                      : null;
              final Widget card = TaskSummaryCard(
                task: task,
                compact: true,
                selected: widget.tasksController.selectedTask?.id == task.id,
                subtaskCount:
                    widget.tasksController.descendantCountFor(task.id),
                parentTitle: parentTitle,
                roleLabel: _roleLabelFor(task, allById),
                containerLabel: _containerLabelFor(task, projects, lists),
                onTap: () => widget.onInspectTask(task),
                onToggleComplete: () =>
                    widget.tasksController.toggleTaskCompleted(task),
              );

              return Draggable<TaskSummary>(
                data: task,
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(width: 280, child: card),
                ),
                childWhenDragging: Opacity(opacity: 0.4, child: card),
                child: card,
              );
            },
          ),
        ),
        if (totalPages > 1) ...<Widget>[
          Divider(height: 1, color: tokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AsodyaSpacing.sm,
              vertical: 4,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${start + 1}-$end of ${items.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                  ),
                ),
                IconButton(
                  key: TasksKanbanView.columnPrevPageKey(status),
                  tooltip: 'Previous page in ${taskStatusLabel(status)}',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: safePage > 0
                      ? () => setState(
                            () => _columnPageByStatus[status] = safePage - 1,
                          )
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 16),
                ),
                Text(
                  '${safePage + 1}/$totalPages',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: tokens.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                IconButton(
                  key: TasksKanbanView.columnNextPageKey(status),
                  tooltip: 'Next page in ${taskStatusLabel(status)}',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: safePage + 1 < totalPages
                      ? () => setState(
                            () => _columnPageByStatus[status] = safePage + 1,
                          )
                      : null,
                  icon: const Icon(Icons.chevron_right, size: 16),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
