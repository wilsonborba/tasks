/// Full authenticated multi-platform workspace wired to `AsodyaWorkspaceShell`.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/tasks_strings.dart';
import '../../../../core/settings.dart';
import '../../../../core/version_info.dart';
import '../../../../domain/models/auth_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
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
    this.desktopUpdater,
    this.isWebOverride,
    this.targetPlatformOverride,
    this.initialTaskId,
    this.initialDraftId,
    this.initialSectionId,
  });

  static const Key workspaceSwitcherKey =
      ValueKey<String>('tasks_workspace_switcher');
  static const Key createWorkspaceButtonKey =
      ValueKey<String>('tasks_create_workspace_button');
  static const Key renameWorkspaceButtonKey =
      ValueKey<String>('tasks_rename_workspace_button');
  static const Key deleteWorkspaceButtonKey =
      ValueKey<String>('tasks_delete_workspace_button');
  static const Key checkForUpdatesButtonKey =
      ValueKey<String>('tasks_check_for_updates_button');
  static const Key updateDialogKey =
      ValueKey<String>('tasks_update_dialog');
  static const Key updateDownloadButtonKey =
      ValueKey<String>('tasks_update_download_button');
  static const String allWorkspacesFilterValue = '__all_workspaces__';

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
  final AsodyaDesktopUpdater? desktopUpdater;
  final bool? isWebOverride;
  final TargetPlatform? targetPlatformOverride;
  final String? initialTaskId;
  final String? initialDraftId;
  final String? initialSectionId;

  @override
  State<TasksWorkspaceView> createState() => _TasksWorkspaceViewState();
}

class _TasksWorkspaceViewState extends State<TasksWorkspaceView> {
  late String _activeSectionId;
  String? _workspaceFilterId;
  String _searchQuery = '';
  String? _openedDeepLinkTaskSheetId;
  final TextEditingController _searchController = TextEditingController();
  bool _inspectorExpanded = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialDraftId != null &&
        widget.initialDraftId!.trim().isNotEmpty) {
      _activeSectionId = 'drafts';
    } else if (widget.initialSectionId != null &&
        widget.initialSectionId!.trim().isNotEmpty) {
      _activeSectionId = widget.initialSectionId!.trim();
    } else {
      _activeSectionId = 'all';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapWorkspace());
  }

  @override
  void didUpdateWidget(covariant TasksWorkspaceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? nextDraftId = widget.initialDraftId?.trim();
    final String? nextTaskId = widget.initialTaskId?.trim();
    if (nextDraftId != null &&
        nextDraftId.isNotEmpty &&
        nextDraftId != oldWidget.initialDraftId?.trim()) {
      setState(() => _activeSectionId = 'drafts');
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openDeepLinkedDraft(nextDraftId),
      );
    } else if (widget.initialSectionId != oldWidget.initialSectionId &&
        widget.initialSectionId != null &&
        widget.initialSectionId!.trim().isNotEmpty) {
      setState(() => _activeSectionId = widget.initialSectionId!.trim());
    }
    if (nextTaskId != null &&
        nextTaskId.isNotEmpty &&
        nextTaskId != oldWidget.initialTaskId?.trim()) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openDeepLinkedTask(nextTaskId),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _bootstrapWorkspace() async {
    final bool hasExplicitDeepLink =
        (widget.initialTaskId?.trim().isNotEmpty ?? false) ||
            (widget.initialDraftId?.trim().isNotEmpty ?? false) ||
            (widget.initialSectionId?.trim().isNotEmpty ?? false);

    String? restoredTaskId;
    String? restoredDraftId;
    if (!hasExplicitDeepLink) {
      final saved = await widget.preferences.readWorkspaceState();
      if (!mounted) {
        return;
      }
      const Set<String> validSections = <String>{
        'all',
        'today',
        'week',
        'horizons',
        'drafts',
        'board',
        'goals',
      };
      final String? savedSection = saved.sectionId?.trim();
      final String? savedWorkspace = saved.workspaceFilterId?.trim();
      final String savedSearch = saved.searchQuery ?? '';
      restoredTaskId = saved.selectedTaskId?.trim();
      restoredDraftId = saved.selectedDraftId?.trim();
      if ((savedSection != null &&
              validSections.contains(savedSection) &&
              savedSection != _activeSectionId) ||
          savedWorkspace != _workspaceFilterId ||
          savedSearch != _searchQuery) {
        setState(() {
          if (savedSection != null && validSections.contains(savedSection)) {
            _activeSectionId = savedSection;
          }
          _workspaceFilterId =
              (savedWorkspace != null && savedWorkspace.isNotEmpty)
                  ? savedWorkspace
                  : null;
          _searchQuery = savedSearch;
          _searchController.text = savedSearch;
        });
      }
    }

    await widget.workspacesController.loadWorkspaces();
    if (!mounted) {
      return;
    }

    if (_workspaceFilterId != null &&
        !widget.workspacesController.workspaces
            .any((Workspace ws) => ws.id == _workspaceFilterId)) {
      setState(() => _workspaceFilterId = null);
      widget.preferences.saveWorkspaceState(
        workspaceFilterId: null,
        updateWorkspaceFilter: true,
      );
    } else if (_workspaceFilterId != null &&
        widget.workspacesController.activeWorkspaceId != _workspaceFilterId) {
      await widget.workspacesController.selectWorkspace(_workspaceFilterId!);
      if (!mounted) {
        return;
      }
    }

    final String? targetTaskId =
        (widget.initialTaskId?.trim().isNotEmpty ?? false)
            ? widget.initialTaskId!.trim()
            : restoredTaskId;
    final String? targetDraftId =
        (widget.initialDraftId?.trim().isNotEmpty ?? false)
            ? widget.initialDraftId!.trim()
            : restoredDraftId;

    await Future.wait<void>(<Future<void>>[
      _loadSectionTasks(_activeSectionId, workspaceFilterId: _workspaceFilterId),
      widget.planningController.loadAll(workspaceId: _workspaceFilterId),
      widget.draftsController.loadDrafts(),
    ]);
    if (!mounted) {
      return;
    }

    if (targetTaskId != null && targetTaskId.isNotEmpty) {
      await _openDeepLinkedTask(targetTaskId);
      if (!mounted) {
        return;
      }
    }

    if (targetDraftId != null && targetDraftId.isNotEmpty) {
      await _openDeepLinkedDraft(targetDraftId);
    }
  }

  Future<void> _openDeepLinkedTask(String taskId) async {
    try {
      final TaskDetail detail = await widget.tasksController.selectTask(taskId);
      if (!mounted) {
        return;
      }
      final String targetWsId = detail.summary.workspaceId;
      if (targetWsId.isNotEmpty &&
          widget.workspacesController.activeWorkspaceId != targetWsId &&
          widget.workspacesController.workspaces
              .any((Workspace ws) => ws.id == targetWsId)) {
        await widget.workspacesController.selectWorkspace(targetWsId);
        if (!mounted) {
          return;
        }
      }
      final bool isDesktop =
          AsodyaSpacing.isDesktop(MediaQuery.sizeOf(context).width);
      if (!isDesktop && _openedDeepLinkTaskSheetId != detail.id) {
        _openedDeepLinkTaskSheetId = detail.id;
        await _showTaskInspectorSheet(detail);
      }
    } catch (_) {
      // Missing or unauthorized task deep links fall back cleanly to the workspace.
    }
  }

  Future<void> _openDeepLinkedDraft(String draftId) async {
    if (_activeSectionId != 'drafts' && mounted) {
      setState(() => _activeSectionId = 'drafts');
    }
    try {
      await widget.draftsController.openDraft(draftId);
    } catch (_) {
      // Missing draft falls back cleanly to the Drafts inbox.
    }
  }

  Future<void> _loadSectionTasks(
    String sectionId, {
    required String? workspaceFilterId,
  }) async {
    if (sectionId == 'all') {
      await widget.tasksController.loadSmartView(
        SmartView.all,
        workspaceId: workspaceFilterId,
      );
    } else if (sectionId == 'today') {
      await widget.tasksController.loadSmartView(
        SmartView.myDay,
        workspaceId: workspaceFilterId,
        referenceDate: DateTime.now().toUtc(),
      );
    } else if (sectionId == 'week') {
      await widget.tasksController.loadHorizonView(
        TaskHorizon.week,
        workspaceId: workspaceFilterId,
      );
    } else if (sectionId == 'horizons') {
      await widget.tasksController.loadHorizonView(
        TaskHorizon.month,
        workspaceId: workspaceFilterId,
      );
    } else if (sectionId == 'board') {
      await widget.tasksController.loadSmartView(
        SmartView.all,
        workspaceId: workspaceFilterId,
      );
    }
  }

  Future<void> _switchWorkspace(String selection) async {
    widget.tasksController.clearSelectedTask();
    if (selection == TasksWorkspaceView.allWorkspacesFilterValue) {
      setState(() {
        _workspaceFilterId = null;
        _inspectorExpanded = false;
      });
      widget.preferences.saveWorkspaceState(
        workspaceFilterId: null,
        updateWorkspaceFilter: true,
        selectedTaskId: null,
        updateSelectedTask: true,
      );
      await Future.wait<void>(<Future<void>>[
        _loadSectionTasks(_activeSectionId, workspaceFilterId: null),
        widget.planningController.loadAll(workspaceId: null),
      ]);
      return;
    }

    setState(() {
      _workspaceFilterId = selection;
      _inspectorExpanded = false;
    });
    widget.preferences.saveWorkspaceState(
      workspaceFilterId: selection,
      updateWorkspaceFilter: true,
      selectedTaskId: null,
      updateSelectedTask: true,
    );
    await widget.workspacesController.selectWorkspace(selection);
    if (!mounted) {
      return;
    }
    await Future.wait<void>(<Future<void>>[
      _loadSectionTasks(_activeSectionId, workspaceFilterId: selection),
      widget.planningController.loadAll(workspaceId: selection),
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

  Future<void> _renameWorkspaceDialog(Workspace workspace) async {
    if (!workspace.canDelete) {
      return;
    }
    String rawName = workspace.name;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Rename Workspace'),
        content: TextFormField(
          initialValue: workspace.name,
          decoration: const InputDecoration(labelText: 'Workspace name'),
          autofocus: true,
          onChanged: (String v) => rawName = v,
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
    if (confirmed != true || name.isEmpty || name == workspace.name || !mounted) {
      return;
    }
    try {
      await widget.workspacesController.updateWorkspace(
        workspace.id,
        UpdateWorkspaceRequest(name: name),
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

  Future<void> _deleteWorkspaceDialog(Workspace workspace) async {
    if (!workspace.canDelete) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Workspace'),
        content: Text(
          'Delete workspace "${workspace.name}"? All projects, lists, and tasks inside this workspace will be permanently removed.',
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
      await widget.workspacesController.deleteWorkspace(workspace.id);
      if (!mounted) {
        return;
      }
      final List<Workspace> remaining = widget.workspacesController.workspaces;
      final String nextFilter = remaining.length > 1
          ? TasksWorkspaceView.allWorkspacesFilterValue
          : (remaining.isEmpty ? '' : remaining.first.id);
      if (nextFilter.isNotEmpty) {
        await _switchWorkspace(nextFilter);
      } else {
        setState(() => _workspaceFilterId = null);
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

  Future<void> _showTaskInspectorSheet(TaskDetail detail) async {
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
              child: ListenableBuilder(
                listenable: widget.tasksController,
                builder: (BuildContext _, Widget? _) {
                  final TaskDetail currentDetail =
                      widget.tasksController.selectedTask ?? detail;
                  return TaskDetailInspector(
                    task: currentDetail,
                    settings: widget.settings,
                    tasksController: widget.tasksController,
                    workspacesController: widget.workspacesController,
                    planningController: widget.planningController,
                    workspaceAllowsPublicSharing:
                        ws?.allowPublicTaskSharing ?? true,
                    onInspectTask: (TaskSummary target) async {
                      final TaskDetail next =
                          await widget.tasksController.selectTask(target.id);
                      widget.preferences.saveWorkspaceState(
                        selectedTaskId: next.id,
                        updateSelectedTask: true,
                      );
                    },
                    onOpenUri: widget.onOpenUri,
                    onClose: () {
                      widget.tasksController.clearSelectedTask();
                      widget.preferences.saveWorkspaceState(
                        selectedTaskId: null,
                        updateSelectedTask: true,
                      );
                      Navigator.of(sheetContext).maybePop();
                    },
                    onOpenPublicRoute: widget.onNavigateRoute,
                  );
                },
              ),
            ),
          ),
        );
      },
    );
    if (mounted) {
      widget.tasksController.clearSelectedTask();
      widget.preferences.saveWorkspaceState(
        selectedTaskId: null,
        updateSelectedTask: true,
      );
    }
  }

  Future<void> _inspectTask(TaskSummary task, bool isDesktop) async {
    try {
      final TaskDetail detail = await widget.tasksController.selectTask(task.id);
      if (!mounted) {
        return;
      }
      widget.preferences.saveWorkspaceState(
        selectedTaskId: detail.id,
        updateSelectedTask: true,
      );
      if (!isDesktop) {
        await _showTaskInspectorSheet(detail);
      }
    } catch (_) {
      // Error surfaced on tasksController.
    }
  }

  void _selectSection(String id) {
    setState(() {
      _activeSectionId = id;
      _inspectorExpanded = false;
    });
    widget.preferences.saveWorkspaceState(
      sectionId: id,
      selectedTaskId: null,
      updateSelectedTask: true,
    );
    _loadSectionTasks(id, workspaceFilterId: _workspaceFilterId);
  }

  String _sectionTitle(TasksStrings copy) {
    switch (_activeSectionId) {
      case 'all':
        return copy.headerAllTasks;
      case 'week':
        return copy.headerWeek;
      case 'horizons':
        return copy.headerHorizons;
      case 'board':
        return copy.headerBoard;
      case 'goals':
        return copy.headerGoals;
      case 'drafts':
        return copy.headerDrafts;
      default:
        return copy.headerToday;
    }
  }

  DownloadPlatform? get _desktopUpdatePlatform {
    final bool isWeb = widget.isWebOverride ?? kIsWeb;
    if (isWeb) {
      return null;
    }
    final TargetPlatform platform =
        widget.targetPlatformOverride ?? defaultTargetPlatform;
    if (platform == TargetPlatform.macOS) {
      return DownloadPlatform.macos;
    }
    if (platform == TargetPlatform.linux) {
      return DownloadPlatform.linux;
    }
    return null;
  }

  Future<void> _showUpdateCheckDialog(
    DownloadPlatform platform,
    TasksStrings copy,
  ) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => _TasksUpdateDialog(
        platform: platform,
        settings: widget.settings,
        versionInfo: widget.versionInfo,
        authController: widget.authController,
        strings: copy,
        desktopUpdater: widget.desktopUpdater ?? AsodyaDesktopUpdater(),
        onOpenUri: widget.onOpenUri,
      ),
    );
  }

  Widget _buildCheckUpdatesButton(
    TasksStrings copy,
    DownloadPlatform platform, {
    required bool closeDrawer,
  }) {
    return AsodyaButton(
      key: TasksWorkspaceView.checkForUpdatesButtonKey,
      label: copy.checkForUpdatesLabel,
      size: AsodyaButtonSize.small,
      variant: AsodyaButtonVariant.secondary,
      expand: true,
      leading: const AsodyaIcon(AsodyaIcons.download, size: 14),
      onPressed: () {
        if (closeDrawer) {
          Navigator.of(context).maybePop();
        }
        _showUpdateCheckDialog(platform, copy);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Brightness brightness = Theme.of(context).brightness;
    final DownloadPlatform? updatePlatform = _desktopUpdatePlatform;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.preferences,
        widget.workspacesController,
        widget.tasksController,
        widget.planningController,
        widget.draftsController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final String languageCode = widget.preferences.preferences.localeCode;
        final TasksStrings copy = TasksStrings.forCode(languageCode);
        final Workspace? activeWs = widget.workspacesController.activeWorkspace;
        final String workspaceId = activeWs?.id ?? 'personal';
        final bool showingAllWorkspaces =
            _workspaceFilterId == null &&
            widget.workspacesController.workspaces.length > 1;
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
                title: copy.sectionPlanning,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'all',
                    label: copy.navAllTasks,
                    icon: AsodyaIcons.list,
                    badgeLabel: openTaskCount > 0 ? '$openTaskCount' : null,
                    showInMobileBottomBar: true,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'today',
                    label: copy.navToday,
                    icon: AsodyaIcons.calendar,
                    showInMobileBottomBar: false,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'week',
                    label: copy.navWeek,
                    icon: AsodyaIcons.clock,
                    showInMobileBottomBar: false,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'horizons',
                    label: copy.navMonthHorizons,
                    icon: AsodyaIcons.filter,
                    showInMobileBottomBar: false,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'drafts',
                    label: copy.navDrafts,
                    icon: AsodyaIcons.spark,
                    badgeLabel: pendingDrafts > 0 ? '$pendingDrafts' : null,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
              AsodyaSidebarSection(
                id: 'workspaces',
                title: copy.sectionWorkspaces,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'board',
                    label: copy.navBoard,
                    icon: AsodyaIcons.kanban,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
              AsodyaSidebarSection(
                id: 'roles_goals',
                title: copy.sectionRolesGoals,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'goals',
                    label: copy.navGoals,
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
          title: showingAllWorkspaces
              ? copy.allWorkspacesLabel
              : (activeWs?.name ?? copy.personalLabel),
          subtitle:
              syncError != null
                  ? copy.syncAttentionLabel
                  : (syncBusy
                      ? copy.syncingTasksLabel
                      : copy.syncedTasksCount(
                        widget.tasksController.tasks.length,
                      )),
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
              activeLanguageCode: languageCode,
              languageOptions: AsodyaLanguageOption.defaults,
              onSelectLanguage: (String code) =>
                  widget.preferences.setLocale(Locale(code)),
              sidebarSections: sidebarSections,
              sidebarStatusCard: statusCard,
              activeItemId: _activeSectionId,
              title: _sectionTitle(copy),
              version: widget.versionInfo.version,
              deployedAt: widget.versionInfo.deployedAt,
              user: profile,
              accessLevel: widget.user.accessLevel,
              apiBaseUrl: widget.settings.apiBaseUrl,
              avatarUrlOverride: avatarOverride,
              avatarImageProviderOverride: widget.avatarImageProviderOverride,
              sidebarHeaderExtra: _buildWorkspaceSwitcher(context, copy),
              sidebarPreferencesExtra: updatePlatform == null
                  ? null
                  : _buildCheckUpdatesButton(
                      copy,
                      updatePlatform,
                      closeDrawer: false,
                    ),
              drawerPreferencesExtra: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (updatePlatform != null) ...<Widget>[
                    _buildCheckUpdatesButton(
                      copy,
                      updatePlatform,
                      closeDrawer: true,
                    ),
                    const SizedBox(height: AsodyaSpacing.sm),
                  ],
                  _buildWorkspaceSwitcher(context, copy),
                ],
              ),
              searchController: _searchController,
              searchHint: isDesktop
                  ? copy.searchDesktopHint
                  : copy.searchMobileHint,
              searchShortcutBadge: isDesktop ? 'Ctrl + K' : null,
              onSearchChanged: (String value) =>
                  setState(() => _searchQuery = value),
              onSearchClear: () => setState(() {
                _searchController.clear();
                _searchQuery = '';
              }),
              primaryAction: AsodyaButton(
                key: const ValueKey<String>('tasks_topbar_new_task_button'),
                label: copy.newTaskLabel,
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.primary,
                leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
                onPressed: () => _createTaskQuickDialog(workspaceId),
              ),
              secondaryPaneWidth: 380,
              secondaryPane: isDesktop &&
                      selectedTask != null &&
                      !_inspectorExpanded
                  ? TaskDetailInspector(
                      task: selectedTask,
                      settings: widget.settings,
                      tasksController: widget.tasksController,
                      workspacesController: widget.workspacesController,
                      planningController: widget.planningController,
                      workspaceAllowsPublicSharing:
                          activeWs?.allowPublicTaskSharing ?? true,
                      expanded: false,
                      onToggleExpand: () =>
                          setState(() => _inspectorExpanded = true),
                      onInspectTask: (TaskSummary t) =>
                          _inspectTask(t, isDesktop),
                      onOpenUri: widget.onOpenUri,
                      onClose: () {
                        setState(() => _inspectorExpanded = false);
                        widget.tasksController.clearSelectedTask();
                      },
                      onOpenPublicRoute: widget.onNavigateRoute,
                    )
                  : null,
              onSelectItem: (AsodyaWorkspaceNavItem item) =>
                  _selectSection(item.id),
              onLogoTap: () => widget.onNavigateRoute('/'),
              onOpenUri: widget.onOpenUri,
              onToggleTheme: () =>
                  widget.preferences.toggleLightDark(brightness),
              onSignOut: widget.onSignOut,
              body: isDesktop && selectedTask != null && _inspectorExpanded
                  ? TaskDetailInspector(
                      task: selectedTask,
                      settings: widget.settings,
                      tasksController: widget.tasksController,
                      workspacesController: widget.workspacesController,
                      planningController: widget.planningController,
                      workspaceAllowsPublicSharing:
                          activeWs?.allowPublicTaskSharing ?? true,
                      expanded: true,
                      onToggleExpand: () =>
                          setState(() => _inspectorExpanded = false),
                      onInspectTask: (TaskSummary t) =>
                          _inspectTask(t, isDesktop),
                      onOpenUri: widget.onOpenUri,
                      onClose: () {
                        setState(() => _inspectorExpanded = false);
                        widget.tasksController.clearSelectedTask();
                      },
                      onOpenPublicRoute: widget.onNavigateRoute,
                    )
                  : _buildSectionBody(workspaceId, isDesktop),
            );
          },
        );
      },
    );
  }

  Widget _buildWorkspaceSwitcher(BuildContext context, TasksStrings copy) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final List<Workspace> workspaces = widget.workspacesController.workspaces;
    final bool hasMultiple = workspaces.length > 1;
    final String selectedValue = _workspaceFilterId != null &&
            workspaces.any((Workspace w) => w.id == _workspaceFilterId)
        ? _workspaceFilterId!
        : (hasMultiple
            ? TasksWorkspaceView.allWorkspacesFilterValue
            : (workspaces.isEmpty ? '' : workspaces.first.id));

    final Workspace? selectedWorkspace = _workspaceFilterId == null
        ? null
        : workspaces
            .where((Workspace w) => w.id == _workspaceFilterId)
            .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                copy.workspaceLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            if (selectedWorkspace != null && selectedWorkspace.canDelete) ...<Widget>[
              IconButton(
                key: TasksWorkspaceView.renameWorkspaceButtonKey,
                tooltip: 'Rename workspace',
                visualDensity: VisualDensity.compact,
                onPressed: () => _renameWorkspaceDialog(selectedWorkspace),
                icon: AsodyaIcon(
                  AsodyaIcons.edit,
                  size: 14,
                  color: tokens.inkMuted,
                ),
              ),
              IconButton(
                key: TasksWorkspaceView.deleteWorkspaceButtonKey,
                tooltip: 'Delete workspace',
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteWorkspaceDialog(selectedWorkspace),
                icon: AsodyaIcon(
                  AsodyaIcons.delete,
                  size: 14,
                  color: tokens.semantic.danger.restInk,
                ),
              ),
            ]
            else if (selectedWorkspace != null &&
                selectedWorkspace.isIntegrationProtected)
              Tooltip(
                message: 'Integration and personal workspaces cannot be deleted',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: AsodyaIcon(
                    AsodyaIcons.shield,
                    size: 13,
                    color: tokens.inkMuted,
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
          AsodyaBadge(label: copy.personalLabel, tone: AsodyaBadgeTone.neutral)
        else
          DropdownButtonFormField<String>(
            key: TasksWorkspaceView.workspaceSwitcherKey,
            initialValue: selectedValue,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: AsodyaSpacing.sm,
                vertical: AsodyaSpacing.xs,
              ),
            ),
            items: <DropdownMenuItem<String>>[
              if (hasMultiple)
                DropdownMenuItem<String>(
                  value: TasksWorkspaceView.allWorkspacesFilterValue,
                  child: Text(
                    copy.allWorkspacesLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              for (final Workspace ws in workspaces)
                DropdownMenuItem<String>(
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
            ],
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
          filterWorkspaceId: _workspaceFilterId,
          workspacesController: widget.workspacesController,
          tasksController: widget.tasksController,
          planningController: widget.planningController,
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
          workspacesController: widget.workspacesController,
          planningController: widget.planningController,
          tasksController: widget.tasksController,
          searchQuery: _searchQuery,
          initialDraftId: widget.initialDraftId,
          onDraftApplied: () => _loadSectionTasks(
            _activeSectionId,
            workspaceFilterId: _workspaceFilterId,
          ),
        );
      default:
        return TasksHorizonListView(
          workspaceId: workspaceId,
          filterWorkspaceId: _workspaceFilterId,
          workspacesController: widget.workspacesController,
          tasksController: widget.tasksController,
          planningController: widget.planningController,
          searchQuery: _searchQuery,
          onInspectTask: (TaskSummary t) => _inspectTask(t, isDesktop),
        );
    }
  }
}

class _TasksUpdateDialog extends StatefulWidget {
  const _TasksUpdateDialog({
    required this.platform,
    required this.settings,
    required this.versionInfo,
    required this.authController,
    required this.strings,
    required this.desktopUpdater,
    required this.onOpenUri,
  });

  final DownloadPlatform platform;
  final AppSettings settings;
  final AppVersionInfo versionInfo;
  final AuthStateController authController;
  final TasksStrings strings;
  final AsodyaDesktopUpdater desktopUpdater;
  final ValueChanged<Uri> onOpenUri;

  @override
  State<_TasksUpdateDialog> createState() => _TasksUpdateDialogState();
}

class _TasksUpdateDialogState extends State<_TasksUpdateDialog> {
  static const AsodyaDesktopUpdateConfig _updateConfig =
      AsodyaDesktopUpdateConfig(
        appSlug: 'tasks',
        linuxExecutableName: 'tasks',
        macosBundleId: 'com.asodya.tasks',
        macosAppBundleName: 'Tasks.app',
      );

  bool _checking = true;
  bool _installing = false;
  AsodyaDesktopUpdateProgress? _progress;
  String? _installError;
  PlatformReleaseLookup? _lookup;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _installError = null;
    });
    final PlatformReleaseLookup result =
        await widget.authController.checkDesktopUpdate(widget.platform);
    if (mounted) {
      setState(() {
        _lookup = result;
        _checking = false;
      });
    }
  }

  String _stageLabel(AsodyaDesktopUpdateProgress p) {
    switch (p.stage) {
      case AsodyaDesktopUpdateStage.downloading:
        if (p.totalBytes != null && p.totalBytes! > 0) {
          final String rx = (p.receivedBytes / (1024 * 1024)).toStringAsFixed(1);
          final String tot = (p.totalBytes! / (1024 * 1024)).toStringAsFixed(1);
          return 'Downloading update ($rx / $tot MB)...';
        }
        return 'Downloading update...';
      case AsodyaDesktopUpdateStage.verifying:
        return 'Verifying SHA-256 checksum...';
      case AsodyaDesktopUpdateStage.extracting:
        return 'Extracting verified package...';
      case AsodyaDesktopUpdateStage.installing:
        return 'Installing update...';
      case AsodyaDesktopUpdateStage.restarting:
        return 'Restarting Tasks...';
    }
  }

  Future<void> _applyUpdate(ReleaseAssetMetadata asset) async {
    final AsodyaDesktopPlatform targetPlatform =
        widget.platform == DownloadPlatform.macos
            ? AsodyaDesktopPlatform.macos
            : AsodyaDesktopPlatform.linux;
    final String? sha = asset.sha256?.trim().toLowerCase();
    final int sizeBytes = asset.sizeBytes;

    if (!widget.desktopUpdater.supported ||
        sha == null ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha) ||
        sizeBytes <= 0) {
      widget.onOpenUri(asset.downloadUrl);
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    setState(() {
      _installing = true;
      _installError = null;
      _progress = const AsodyaDesktopUpdateProgress(
        AsodyaDesktopUpdateStage.downloading,
      );
    });
    try {
      final AsodyaDesktopInstallOutcome outcome = await widget.desktopUpdater
          .installAndRestart(
            config: _updateConfig,
            release: AsodyaDesktopRelease(
              platform: targetPlatform,
              version: asset.version,
              filename: asset.filename,
              downloadUrl: asset.downloadUrl,
              sha256: sha,
              sizeBytes: sizeBytes,
            ),
            onProgress: (AsodyaDesktopUpdateProgress p) {
              if (mounted) {
                setState(() => _progress = p);
              }
            },
          );
      if (mounted &&
          outcome ==
              AsodyaDesktopInstallOutcome.openedVerifiedInstallerFallback) {
        Navigator.of(context).pop();
      } else if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _installing = false;
          _installError = 'Could not complete in-place update. You can retry or download the installer directly.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TasksStrings copy = widget.strings;
    final ReleaseAssetMetadata? asset = _lookup?.asset;
    final bool available =
        _lookup?.status == ReleaseLookupStatus.available && asset != null;
    final bool hasNewer = available &&
        isRemoteVersionNewer(
          currentVersion: widget.versionInfo.version,
          latestVersion: asset.version,
        );

    return PopScope(
      canPop: !_installing,
      child: AlertDialog(
        key: TasksWorkspaceView.updateDialogKey,
        title: Text(copy.updateDialogTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  copy.currentVersionLine(widget.versionInfo.version),
                  style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                ),
                const SizedBox(height: AsodyaSpacing.md),
                if (_installing && _progress != null) ...<Widget>[
                  Text(
                    _stageLabel(_progress!),
                    style: textTheme.bodyMedium?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  LinearProgressIndicator(value: _progress!.fraction),
                ] else if (_checking)
                  Row(
                    children: <Widget>[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: AsodyaSpacing.sm),
                      Expanded(child: Text(copy.checkingForUpdatesLabel)),
                    ],
                  )
                else if (!available)
                  Text(
                    copy.updateCheckFailedLabel,
                    style: textTheme.bodyMedium?.copyWith(
                      color: tokens.semantic.warning.accent,
                    ),
                  )
                else if (hasNewer) ...<Widget>[
                  AsodyaBadge(
                    label: copy.updateAvailableLabel(asset.version),
                    tone: AsodyaBadgeTone.info,
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  Wrap(
                    spacing: AsodyaSpacing.xs,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      AsodyaBadge(
                        label: asset.filename,
                        tone: AsodyaBadgeTone.neutral,
                      ),
                      AsodyaBadge(
                        label: formatByteSize(asset.sizeBytes),
                        tone: AsodyaBadgeTone.neutral,
                      ),
                    ],
                  ),
                  if (_installError != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.sm),
                    Text(
                      _installError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.semantic.warning.accent,
                      ),
                    ),
                  ],
                  if (asset.sha256 != null &&
                      asset.sha256!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    CommandCopyBox(
                      label: 'SHA-256 checksum',
                      value: asset.sha256!,
                      copyMessage: 'SHA-256 checksum copied.',
                    ),
                  ],
                  if (widget.platform == DownloadPlatform.linux) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    CommandCopyBox(
                      label: 'Terminal install command',
                      value: asset.installCommand ??
                          widget.settings.linuxInstallCommand,
                      copyMessage: 'Linux install command copied.',
                    ),
                  ],
                ] else ...<Widget>[
                  AsodyaBadge(
                    label: copy.updateUpToDateLabel,
                    tone: AsodyaBadgeTone.success,
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  Text(
                    '${asset.filename} (v${asset.version})',
                    style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                  if (asset.sha256 != null &&
                      asset.sha256!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    CommandCopyBox(
                      label: 'SHA-256 checksum',
                      value: asset.sha256!,
                      copyMessage: 'SHA-256 checksum copied.',
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        actions: <Widget>[
          if (!_installing && !_checking && !available)
            AsodyaButton(
              label: copy.retryLabel,
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: _check,
            ),
          if (!_installing && !_checking && hasNewer && _installError != null)
            AsodyaButton(
              label: 'Download manually',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () {
                widget.onOpenUri(asset.downloadUrl);
                Navigator.of(context).pop();
              },
            ),
          if (!_installing && !_checking && hasNewer)
            AsodyaButton(
              key: TasksWorkspaceView.updateDownloadButtonKey,
              label: copy.updateNowLabel,
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.primary,
              leading: const AsodyaIcon(AsodyaIcons.download, size: 14),
              onPressed: () => _applyUpdate(asset),
            ),
          AsodyaButton(
            label: copy.closeLabel,
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: _installing ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
