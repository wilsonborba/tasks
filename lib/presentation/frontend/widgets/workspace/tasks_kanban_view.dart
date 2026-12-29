/// Structured Hierarchy & Kanban/ClickUp Board view with Projects, Lists,
/// Workflow Flags, 5 fixed status columns, and responsive mobile tab switching.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Displays Projects, Lists, List View, and 5-column Kanban Board.
class TasksKanbanView extends StatefulWidget {
  const TasksKanbanView({
    super.key,
    required this.workspaceId,
    required this.workspacesController,
    required this.tasksController,
    required this.onInspectTask,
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

  static Key columnKey(TaskStatus status) =>
      ValueKey<String>('tasks_kanban_column_${status.value}');

  final String workspaceId;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final String searchQuery;
  final ValueChanged<TaskSummary> onInspectTask;

  @override
  State<TasksKanbanView> createState() => _TasksKanbanViewState();
}

class _TasksKanbanViewState extends State<TasksKanbanView> {
  String? _selectedProjectId;
  String? _selectedListId;
  bool _boardMode = true;
  TaskStatus _mobileActiveColumn = TaskStatus.todo;

  List<TaskSummary> _filteredTasks(List<TaskSummary> source) {
    final String q = widget.searchQuery.trim().toLowerCase();
    return source.where((TaskSummary t) {
      if (t.parentTaskId != null && t.parentTaskId!.isNotEmpty) {
        return false;
      }
      if (_selectedProjectId != null && t.projectId != _selectedProjectId) {
        return false;
      }
      if (_selectedListId != null && t.listId != _selectedListId) {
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
    }).toList();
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
      await widget.workspacesController.createProject(
        CreateProjectRequest(
          name: name,
          keyPrefix: prefix.isEmpty ? null : prefix,
        ),
      );
    }
  }

  Future<void> _createListDialog() async {
    String rawName = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('New List'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextFormField(
            decoration: const InputDecoration(labelText: 'List name'),
            autofocus: true,
            onChanged: (String v) => rawName = v,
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
    if (ok == true && name.isNotEmpty) {
      await widget.workspacesController.createList(
        CreateListRequest(name: name, projectId: _selectedProjectId),
      );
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
        workspaceId: widget.workspaceId,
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

  Future<void> _editListDialog(TaskList list) async {
    String rawName = list.name;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Rename List'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextFormField(
            initialValue: list.name,
            decoration: const InputDecoration(labelText: 'List name'),
            autofocus: true,
            onChanged: (String v) => rawName = v,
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
    if (ok != true || name.isEmpty || name == list.name || !mounted) {
      return;
    }
    try {
      await widget.workspacesController.updateList(
        list.id,
        UpdateListRequest(name: name),
        workspaceId: widget.workspaceId,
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

  Future<void> _deleteProjectDialog(Project project) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Delete project "${project.name}"? Lists inside this project will be removed, while tasks stay in the workspace.',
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
        workspaceId: widget.workspaceId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (_selectedProjectId == project.id) {
          _selectedProjectId = null;
        }
        if (_selectedListId != null &&
            !widget.workspacesController.lists
                .any((TaskList l) => l.id == _selectedListId)) {
          _selectedListId = null;
        }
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
        workspaceId: widget.workspaceId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (_selectedListId == list.id) {
          _selectedListId = null;
        }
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

  Future<void> _quickAddInStatus(TaskStatus status) async {
    String rawTitle = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Add to ${taskStatusLabel(status)}'),
        content: TextFormField(
          decoration: const InputDecoration(labelText: 'Task title'),
          autofocus: true,
          onChanged: (String v) => rawTitle = v,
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
        widget.workspaceId,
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

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.workspacesController,
        widget.tasksController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final List<Project> projects = widget.workspacesController.projects;
        final List<TaskList> lists = widget.workspacesController.lists;
        final Workspace? activeWs = widget.workspacesController.workspaces
            .where((Workspace w) => w.id == widget.workspaceId)
            .firstOrNull;
        final Project? selectedProject = _selectedProjectId == null
            ? null
            : projects
                .where((Project p) => p.id == _selectedProjectId)
                .firstOrNull;
        final TaskList? selectedList = _selectedListId == null
            ? null
            : lists.where((TaskList l) => l.id == _selectedListId).firstOrNull;
        final bool selectedListProtected = selectedList?.isProtected(
              workspace: activeWs,
              allWorkspaceLists: lists,
            ) ??
            true;
        final List<TaskSummary> tasks = _filteredTasks(
          widget.tasksController.tasks,
        );

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isMobile = AsodyaSpacing.isMobile(
              constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Hierarchy filter bar.
                Container(
                  padding: const EdgeInsets.all(AsodyaSpacing.md),
                  decoration: BoxDecoration(
                    color: tokens.surfaceL1,
                    border: Border(bottom: BorderSide(color: tokens.border)),
                  ),
                  child: Wrap(
                    spacing: AsodyaSpacing.sm,
                    runSpacing: AsodyaSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      AsodyaBadge(
                        label: 'All Projects',
                        tone: _selectedProjectId == null
                            ? AsodyaBadgeTone.info
                            : AsodyaBadgeTone.neutral,
                        onTap: () => setState(() => _selectedProjectId = null),
                      ),
                      for (final Project project in projects)
                        AsodyaBadge(
                          label: project.keyPrefix != null
                              ? '${project.keyPrefix}: ${project.name}'
                              : project.name,
                          tone: _selectedProjectId == project.id
                              ? AsodyaBadgeTone.info
                              : AsodyaBadgeTone.neutral,
                          onTap: () =>
                              setState(() => _selectedProjectId = project.id),
                        ),
                      for (final TaskList list in lists)
                        AsodyaBadge(
                          label: list.name,
                          leading: const AsodyaIcon(AsodyaIcons.list, size: 11),
                          tone: _selectedListId == list.id
                              ? AsodyaBadgeTone.success
                              : AsodyaBadgeTone.neutral,
                          onTap: () => setState(
                            () => _selectedListId =
                                _selectedListId == list.id ? null : list.id,
                          ),
                        ),
                      AsodyaButton(
                        key: TasksKanbanView.createProjectButtonKey,
                        label: 'Project',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.secondary,
                        leading: const AsodyaIcon(AsodyaIcons.add, size: 13),
                        onPressed: _createProjectDialog,
                      ),
                      if (selectedProject != null) ...<Widget>[
                        AsodyaButton(
                          key: TasksKanbanView.editProjectButtonKey,
                          label: 'Edit Project',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.secondary,
                          leading:
                              const AsodyaIcon(AsodyaIcons.edit, size: 13),
                          onPressed: () => _editProjectDialog(selectedProject),
                        ),
                        AsodyaButton(
                          key: TasksKanbanView.deleteProjectButtonKey,
                          label: 'Delete Project',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.danger,
                          leading:
                              const AsodyaIcon(AsodyaIcons.delete, size: 13),
                          onPressed: () =>
                              _deleteProjectDialog(selectedProject),
                        ),
                      ],
                      AsodyaButton(
                        key: TasksKanbanView.createListButtonKey,
                        label: 'List',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.secondary,
                        leading: const AsodyaIcon(AsodyaIcons.add, size: 13),
                        onPressed: _createListDialog,
                      ),
                      if (selectedList != null && !selectedListProtected) ...<Widget>[
                        AsodyaButton(
                          key: TasksKanbanView.editListButtonKey,
                          label: 'Edit List',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.secondary,
                          leading:
                              const AsodyaIcon(AsodyaIcons.edit, size: 13),
                          onPressed: () => _editListDialog(selectedList),
                        ),
                        AsodyaButton(
                          key: TasksKanbanView.deleteListButtonKey,
                          label: 'Delete List',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.danger,
                          leading:
                              const AsodyaIcon(AsodyaIcons.delete, size: 13),
                          onPressed: () => _deleteListDialog(selectedList),
                        ),
                      ]
                      else if (selectedList != null && selectedListProtected)
                        Tooltip(
                          message:
                              'Default and app-integration lists cannot be deleted',
                          child: AsodyaBadge(
                            label: 'Protected',
                            leading:
                                const AsodyaIcon(AsodyaIcons.shield, size: 11),
                            tone: AsodyaBadgeTone.neutral,
                          ),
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
                        onPressed: () =>
                            setState(() => _boardMode = !_boardMode),
                      ),
                    ],
                  ),
                ),

                // Main content.
                Expanded(
                  child: !_boardMode
                      ? _buildStructuredList(context, tasks)
                      : (isMobile
                          ? _buildMobileStatusView(context, tokens, tasks)
                          : _buildDesktopKanbanBoard(context, tokens, tasks)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStructuredList(BuildContext context, List<TaskSummary> tasks) {
    if (tasks.isEmpty) {
      return AsodyaEmptyState(
        state: AsodyaVisualState.emptyProjects,
        title: 'No matching items',
        body: 'Create a task or clear the active project and list filters.',
        primaryActionLabel: 'Add Task',
        onPrimaryAction: () => _quickAddInStatus(TaskStatus.todo),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      itemCount: tasks.length,
      separatorBuilder: (BuildContext _, int _) =>
          const SizedBox(height: AsodyaSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final TaskSummary task = tasks[index];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: TaskSummaryCard(
              task: task,
              selected: widget.tasksController.selectedTask?.id == task.id,
              onTap: () => widget.onInspectTask(task),
              onToggleComplete: () =>
                  widget.tasksController.toggleTaskCompleted(task),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileStatusView(
    BuildContext context,
    AsodyaColorTokens tokens,
    List<TaskSummary> tasks,
  ) {
    final List<TaskSummary> columnItems = tasks
        .where((TaskSummary t) => t.status == _mobileActiveColumn)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AsodyaSpacing.md),
          child: Row(
            children: <Widget>[
              for (final TaskStatus s in TaskStatus.values) ...<Widget>[
                AsodyaButton(
                  label:
                      '${taskStatusLabel(s)} (${tasks.where((TaskSummary t) => t.status == s).length})',
                  size: AsodyaButtonSize.small,
                  variant: _mobileActiveColumn == s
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
            _mobileActiveColumn,
            columnItems,
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopKanbanBoard(
    BuildContext context,
    AsodyaColorTokens tokens,
    List<TaskSummary> tasks,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final TaskStatus status in TaskStatus.values) ...<Widget>[
            _buildKanbanColumn(
              context,
              tokens,
              status,
              tasks.where((TaskSummary t) => t.status == status).toList(),
            ),
            const SizedBox(width: AsodyaSpacing.md),
          ],
        ],
      ),
    );
  }

  Widget _buildKanbanColumn(
    BuildContext context,
    AsodyaColorTokens tokens,
    TaskStatus status,
    List<TaskSummary> items,
  ) {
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
          width: 296,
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
                      onPressed: () => _quickAddInStatus(status),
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
                child: _buildColumnBody(context, tokens, status, items),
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
    List<TaskSummary> items,
  ) {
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

    return ListView.separated(
      padding: const EdgeInsets.all(AsodyaSpacing.sm),
      itemCount: items.length,
      separatorBuilder: (BuildContext _, int _) =>
          const SizedBox(height: AsodyaSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final TaskSummary task = items[index];
        final Widget card = TaskSummaryCard(
          task: task,
          compact: true,
          selected: widget.tasksController.selectedTask?.id == task.id,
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
    );
  }
}
