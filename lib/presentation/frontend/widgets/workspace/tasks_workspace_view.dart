/// Full authenticated multi-platform workspace wired to `AsodyaWorkspaceShell`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../core/version_info.dart';
import '../../../../domain/models/auth_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../handlers/preferences_controller.dart';
import '../../handlers/tasks_ui_formatters.dart';
import 'ai_drafts_view.dart';
import 'goals_roles_view.dart';
import 'task_detail_inspector.dart';
import 'tasks_horizon_list_view.dart';
import 'tasks_kanban_view.dart';

/// Main authenticated workspace shell coordinating Personal/Team/App workspaces,
/// Horizons, Kanban Board, Goals & Life Roles, AI Drafts Inbox, and responsive
/// Task Detail Inspector.
class TasksWorkspaceView extends StatefulWidget {
  const TasksWorkspaceView({
    super.key,
    required this.settings,
    required this.versionInfo,
    required this.user,
    required this.preferences,
    required this.authController,
    required this.workspacesController,
    required this.tasksController,
    required this.planningController,
    required this.draftsController,
    required this.onOpenUri,
    required this.onNavigateRoute,
    required this.onSignOut,
    this.avatarImageProviderOverride,
  });

  static const Key workspaceSwitcherKey =
      ValueKey<String>('tasks_workspace_switcher');
  static const Key createWorkspaceButtonKey =
      ValueKey<String>('tasks_create_workspace_button');

  final AppSettings settings;
  final AppVersionInfo versionInfo;
  final AuthSessionUser user;
  final PreferencesController preferences;
  final AuthStateController authController;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final PlanningController planningController;
  final DraftsController draftsController;
  final ValueChanged<Uri> onOpenUri;
  final ValueChanged<String> onNavigateRoute;
  final VoidCallback onSignOut;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<TasksWorkspaceView> createState() => _TasksWorkspaceViewState();
}

class _TasksWorkspaceViewState extends State<TasksWorkspaceView> {
  String _activeSectionId = 'today';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapWorkspace());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _bootstrapWorkspace() async {
    await widget.workspacesController.loadWorkspaces();
    final String? wsId = widget.workspacesController.activeWorkspaceId;
    if (!mounted) {
      return;
    }
    await Future.wait<void>(<Future<void>>[
      widget.tasksController.loadSmartView(
        SmartView.myDay,
        workspaceId: wsId,
        referenceDate: DateTime.now().toUtc(),
      ),
      widget.planningController.loadAll(workspaceId: wsId),
      widget.draftsController.loadDrafts(),
    ]);
  }

  Future<void> _switchWorkspace(String workspaceId) async {
    widget.tasksController.clearSelectedTask();
    await widget.workspacesController.selectWorkspace(workspaceId);
    if (!mounted) {
      return;
    }
    await Future.wait<void>(<Future<void>>[
      widget.tasksController.loadSmartView(
        widget.tasksController.activeSmartView,
        workspaceId: workspaceId,
      ),
      widget.planningController.loadAll(workspaceId: workspaceId),
    ]);
  }

  Future<void> _createTaskQuickDialog(String workspaceId) async {
    String rawTitle = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('New Task'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextFormField(
            key: const ValueKey<String>('tasks_quick_create_dialog_input'),
            decoration: const InputDecoration(labelText: 'Task title'),
            autofocus: true,
            onChanged: (String v) => rawTitle = v,
            onFieldSubmitted: (_) => Navigator.of(ctx).pop(true),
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
            key: const ValueKey<String>('tasks_quick_create_dialog_submit'),
            label: 'Create Task',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String clean = rawTitle.trim();
    if (ok == true && clean.isNotEmpty) {
      await widget.tasksController.createTask(
        workspaceId,
        CreateTaskRequest(
          title: clean,
          horizon: widget.tasksController.activeHorizon,
          horizonKey: widget.tasksController.activeHorizonKey,
        ),
      );
    }
  }

  Future<void> _createWorkspaceDialog() async {
    String rawName = '';
    WorkspaceKind kind = WorkspaceKind.team;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext innerCtx, StateSetter setDialogState) =>
            AlertDialog(
          title: const Text('New Workspace'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  decoration:
                      const InputDecoration(labelText: 'Workspace name'),
                  autofocus: true,
                  onChanged: (String v) => rawName = v,
                ),
                const SizedBox(height: AsodyaSpacing.md),
                DropdownButtonFormField<WorkspaceKind>(
                  initialValue: kind,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kind'),
                  items: WorkspaceKind.values
                      .map(
                        (WorkspaceKind k) => DropdownMenuItem<WorkspaceKind>(
                          value: k,
                          child: Text(workspaceKindLabel(k)),
                        ),
                      )
                      .toList(),
                  onChanged: (WorkspaceKind? next) {
                    if (next != null) {
                      setDialogState(() => kind = next);
                    }
                  },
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
      final Workspace created =
          await widget.workspacesController.createWorkspace(
        CreateWorkspaceRequest(name: name, kind: kind),
      );
      if (mounted) {
        await _switchWorkspace(created.id);
      }
    }
  }

  Future<void> _inspectTask(TaskSummary task, bool isDesktop) async {
    try {
      final TaskDetail detail = await widget.tasksController.selectTask(task.id);
      if (!mounted) {
        return;
      }
      if (!isDesktop) {
        final Workspace? ws = widget.workspacesController.activeWorkspace;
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
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.sizeOf(sheetContext).height * 0.85,
                  child: TaskDetailInspector(
                    task: detail,
                    settings: widget.settings,
                    tasksController: widget.tasksController,
                    workspaceAllowsPublicSharing:
                        ws?.allowPublicTaskSharing ?? true,
                    onClose: () {
                      widget.tasksController.clearSelectedTask();
                      Navigator.of(sheetContext).maybePop();
                    },
                    onOpenPublicRoute: widget.onNavigateRoute,
                  ),
                ),
              ),
            );
          },
        );
      }
    } catch (_) {
      // Error surfaced on tasksController.
    }
  }

  void _selectSection(String id, String workspaceId) {
    setState(() => _activeSectionId = id);
    if (id == 'today') {
      widget.tasksController.loadSmartView(
        SmartView.myDay,
        workspaceId: workspaceId,
        referenceDate: DateTime.now().toUtc(),
      );
    } else if (id == 'week') {
      widget.tasksController.loadHorizonView(
        TaskHorizon.week,
        workspaceId: workspaceId,
      );
    } else if (id == 'horizons') {
      widget.tasksController.loadHorizonView(
        TaskHorizon.month,
        workspaceId: workspaceId,
      );
    }
  }

  String _sectionTitle() {
    switch (_activeSectionId) {
      case 'week':
        return 'This Week';
      case 'horizons':
        return 'Month and Horizons';
      case 'board':
        return 'Projects and Board';
      case 'goals':
        return 'Roles and Goals';
      case 'drafts':
        return 'AI Drafts Inbox';
      default:
        return 'Today and Horizons';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Brightness brightness = Theme.of(context).brightness;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.workspacesController,
        widget.tasksController,
        widget.planningController,
        widget.draftsController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final Workspace? activeWs = widget.workspacesController.activeWorkspace;
        final String workspaceId = activeWs?.id ?? 'personal';
        final int pendingDrafts = widget.draftsController.pendingDrafts.length;
        final int openTaskCount =
            widget.tasksController.tasks
                .where((TaskSummary t) => !t.isCompleted)
                .length;
        final TaskDetail? selectedTask = widget.tasksController.selectedTask;

        final List<AsodyaSidebarSection> sidebarSections =
            <AsodyaSidebarSection>[
              AsodyaSidebarSection(
                id: 'planning',
                title: 'Planning',
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'today',
                    label: 'Today',
                    icon: AsodyaIcons.calendar,
                    badgeLabel: openTaskCount > 0 ? '$openTaskCount' : null,
                    showInMobileBottomBar: true,
                  ),
                  const AsodyaWorkspaceNavItem(
                    id: 'week',
                    label: 'Week',
                    icon: AsodyaIcons.clock,
                    showInMobileBottomBar: false,
                  ),
                  const AsodyaWorkspaceNavItem(
                    id: 'horizons',
                    label: 'Month & Horizons',
                    icon: AsodyaIcons.filter,
                    showInMobileBottomBar: false,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'drafts',
                    label: 'Inbox / Drafts',
                    icon: AsodyaIcons.spark,
                    badgeLabel: pendingDrafts > 0 ? '$pendingDrafts' : null,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
              const AsodyaSidebarSection(
                id: 'workspaces',
                title: 'Workspaces & Projects',
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'board',
                    label: 'Board & Lists',
                    icon: AsodyaIcons.kanban,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
              const AsodyaSidebarSection(
                id: 'roles_goals',
                title: 'Roles & Goals',
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'goals',
                    label: 'Goals & Roles',
                    icon: AsodyaIcons.target,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
            ];

        final String? avatarOverride = widget.authController.avatarUrl;
        final AsodyaUserProfile profile = toAsodyaUserProfile(
          widget.user,
          avatarUrlOverride: avatarOverride,
        );

        final bool syncBusy =
            widget.workspacesController.isLoading ||
            widget.tasksController.isLoading;
        final String? syncError = widget.tasksController.errorMessage;
        final AsodyaSidebarStatusCard statusCard = AsodyaSidebarStatusCard(
          title: activeWs?.name ?? 'Personal',
          subtitle:
              syncError != null
                  ? 'Sync attention needed'
                  : (syncBusy
                      ? 'Syncing tasks...'
                      : '${widget.tasksController.tasks.length} task(s) synced'),
          tone:
              syncError != null
                  ? AsodyaSemanticTone.warning
                  : (syncBusy
                      ? AsodyaSemanticTone.info
                      : AsodyaSemanticTone.success),
          onTap: _bootstrapWorkspace,
        );

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isDesktop = AsodyaSpacing.isDesktop(
              constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width,
            );

            return AsodyaWorkspaceShell(
              app: AsodyaAppId.tasks,
              proportionalSidebar: true,
              useEndDrawer: true,
              showThemeToggle: true,
              sidebarSections: sidebarSections,
              sidebarStatusCard: statusCard,
              activeItemId: _activeSectionId,
              title: _sectionTitle(),
              version: widget.versionInfo.version,
              deployedAt: widget.versionInfo.deployedAt,
              user: profile,
              accessLevel: widget.user.accessLevel,
              apiBaseUrl: widget.settings.apiBaseUrl,
              avatarUrlOverride: avatarOverride,
              avatarImageProviderOverride: widget.avatarImageProviderOverride,
              sidebarHeaderExtra: _buildWorkspaceSwitcher(context),
              searchController: _searchController,
              searchHint: isDesktop
                  ? 'Search tasks, goals, or drafts...'
                  : 'Search tasks...',
              searchShortcutBadge: isDesktop ? 'Ctrl + K' : null,
              onSearchChanged: (String value) =>
                  setState(() => _searchQuery = value),
              onSearchClear: () => setState(() {
                _searchController.clear();
                _searchQuery = '';
              }),
              primaryAction: AsodyaButton(
                key: const ValueKey<String>('tasks_topbar_new_task_button'),
                label: 'New Task',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.primary,
                leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
                onPressed: () => _createTaskQuickDialog(workspaceId),
              ),
              secondaryPaneWidth: 380,
              secondaryPane: isDesktop && selectedTask != null
                  ? TaskDetailInspector(
                      task: selectedTask,
                      settings: widget.settings,
                      tasksController: widget.tasksController,
                      workspaceAllowsPublicSharing:
                          activeWs?.allowPublicTaskSharing ?? true,
                      onClose: widget.tasksController.clearSelectedTask,
                      onOpenPublicRoute: widget.onNavigateRoute,
                    )
                  : null,
              onSelectItem: (AsodyaWorkspaceNavItem item) =>
                  _selectSection(item.id, workspaceId),
              onLogoTap: () => widget.onNavigateRoute('/'),
              onOpenUri: widget.onOpenUri,
              onToggleTheme: () =>
                  widget.preferences.toggleLightDark(brightness),
              onSignOut: widget.onSignOut,
              body: _buildSectionBody(workspaceId, isDesktop),
            );
          },
        );
      },
    );
  }

  Widget _buildWorkspaceSwitcher(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final List<Workspace> workspaces = widget.workspacesController.workspaces;
    final String? activeId = widget.workspacesController.activeWorkspaceId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Workspace',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            IconButton(
              key: TasksWorkspaceView.createWorkspaceButtonKey,
              tooltip: 'Create workspace',
              visualDensity: VisualDensity.compact,
              onPressed: _createWorkspaceDialog,
              icon: AsodyaIcon(
                AsodyaIcons.add,
                size: 14,
                color: tokens.inkMuted,
              ),
            ),
          ],
        ),
        if (workspaces.isEmpty)
          const AsodyaBadge(label: 'Personal', tone: AsodyaBadgeTone.neutral)
        else
          DropdownButtonFormField<String>(
            key: TasksWorkspaceView.workspaceSwitcherKey,
            initialValue: workspaces.any((Workspace w) => w.id == activeId)
                ? activeId
                : workspaces.first.id,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: AsodyaSpacing.sm,
                vertical: AsodyaSpacing.xs,
              ),
            ),
            items: workspaces
                .map(
                  (Workspace ws) => DropdownMenuItem<String>(
                    value: ws.id,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            ws.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AsodyaSpacing.xs),
                        Text(
                          workspaceKindLabel(ws.kind),
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: tokens.inkMuted),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (String? next) {
              if (next != null) {
                _switchWorkspace(next);
              }
            },
          ),
      ],
    );
  }

  Widget _buildSectionBody(String workspaceId, bool isDesktop) {
    switch (_activeSectionId) {
      case 'board':
        return TasksKanbanView(
          workspaceId: workspaceId,
          workspacesController: widget.workspacesController,
          tasksController: widget.tasksController,
          searchQuery: _searchQuery,
          onInspectTask: (TaskSummary t) => _inspectTask(t, isDesktop),
        );
      case 'goals':
        return GoalsRolesView(
          workspaceId: workspaceId,
          planningController: widget.planningController,
          workspacesController: widget.workspacesController,
          tasksController: widget.tasksController,
          searchQuery: _searchQuery,
        );
      case 'drafts':
        return AiDraftsView(
          workspaceId: workspaceId,
          draftsController: widget.draftsController,
          searchQuery: _searchQuery,
          onDraftApplied: () => widget.tasksController.loadSmartView(
            widget.tasksController.activeSmartView,
            workspaceId: workspaceId,
          ),
        );
      default:
        return TasksHorizonListView(
          workspaceId: workspaceId,
          tasksController: widget.tasksController,
          planningController: widget.planningController,
          searchQuery: _searchQuery,
          onInspectTask: (TaskSummary t) => _inspectTask(t, isDesktop),
        );
    }
  }
}
