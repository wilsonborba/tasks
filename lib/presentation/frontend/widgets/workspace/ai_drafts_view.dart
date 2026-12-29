/// AI Drafts Inbox (`ai_task_drafts`) with Carbon `AI OUTPUT` provenance badge,
/// deterministic closed-catalog semantic candidate chips (Option 1A + 4B),
/// sticky bulk allocation bar, inline 1-level subtask editor (Option 3A),
/// on-demand parent task picker, selective apply, and discard.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/draft_models.dart';
import '../../../../domain/models/planning_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/parent_task_picker_sheet.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Item-level triage filter pills inside an open AI draft.
enum _DraftItemTriageFilter {
  all,
  needsAllocation,
  autoMatched,
}

/// Displays synchronized AI-extracted task drafts for fast bulk triage & apply.
class AiDraftsView extends StatefulWidget {
  const AiDraftsView({
    super.key,
    required this.workspaceId,
    required this.draftsController,
    required this.onDraftApplied,
    this.workspacesController,
    this.planningController,
    this.tasksController,
    this.searchQuery = '',
    this.initialDraftId,
  });

  static const Key applyDraftButtonKey =
      ValueKey<String>('ai_drafts_apply_button');
  static const Key discardDraftButtonKey =
      ValueKey<String>('ai_drafts_discard_button');
  static const Key editItemButtonKey =
      ValueKey<String>('ai_drafts_edit_item_button');
  static const Key bulkAllocationBarKey =
      ValueKey<String>('ai_drafts_bulk_allocation_bar');
  static const Key bulkDestinationButtonKey =
      ValueKey<String>('ai_drafts_bulk_destination_button');
  static const Key bulkParentButtonKey =
      ValueKey<String>('ai_drafts_bulk_parent_button');
  static const Key bulkRoleButtonKey =
      ValueKey<String>('ai_drafts_bulk_role_button');
  static const Key bulkGoalButtonKey =
      ValueKey<String>('ai_drafts_bulk_goal_button');
  static const Key bulkPriorityButtonKey =
      ValueKey<String>('ai_drafts_bulk_priority_button');
  static const Key bulkDueDateButtonKey =
      ValueKey<String>('ai_drafts_bulk_due_date_button');
  static const Key bulkRemoveButtonKey =
      ValueKey<String>('ai_drafts_bulk_remove_button');

  final String workspaceId;
  final DraftsController draftsController;
  final WorkspacesController? workspacesController;
  final PlanningController? planningController;
  final TasksController? tasksController;
  final String searchQuery;
  final VoidCallback onDraftApplied;
  final String? initialDraftId;

  @override
  State<AiDraftsView> createState() => _AiDraftsViewState();
}

class _AiDraftsViewState extends State<AiDraftsView> {
  DraftStatus? _filterStatus = DraftStatus.pendingReview;
  _DraftItemTriageFilter _triageFilter = _DraftItemTriageFilter.all;
  final Set<int> _selectedIndices = <int>{};
  final Set<int> _collapsedSubtasks = <int>{};
  final Map<String, String> _knownParentTitles = <String, String>{};
  String? _loadedDetailId;
  String? _autoSyncedDraftId;
  bool _busy = false;
  String? _banner;
  bool _bannerIsError = false;

  @override
  void initState() {
    super.initState();
    _syncSelectedDetailFromController();
    _preloadWorkspacesCatalog();
  }

  @override
  void didUpdateWidget(covariant AiDraftsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDraftId != widget.initialDraftId) {
      _autoSyncedDraftId = null;
      _syncSelectedDetailFromController();
    }
  }

  Future<void> _preloadWorkspacesCatalog() async {
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null) {
      return;
    }
    for (final Workspace ws in wsCtrl.workspaces) {
      await wsCtrl.ensureWorkspaceLoaded(ws.id);
    }
  }

  void _syncSelectedDetailFromController() {
    final AiDraftDetail? detail = widget.draftsController.selectedDraft;
    final String? targetId = widget.initialDraftId?.trim();
    if (detail != null &&
        targetId != null &&
        targetId.isNotEmpty &&
        detail.summary.id == targetId &&
        _autoSyncedDraftId != targetId) {
      _autoSyncedDraftId = targetId;
      _loadedDetailId = detail.summary.id;
      _triageFilter = _DraftItemTriageFilter.all;
      _collapsedSubtasks.clear();
      _selectedIndices
        ..clear()
        ..addAll(List<int>.generate(detail.items.length, (int i) => i));
    }
  }

  Future<void> _openDraft(AiDraftSummary draft) async {
    setState(() {
      _busy = true;
      _banner = null;
      _bannerIsError = false;
    });
    try {
      await _preloadWorkspacesCatalog();
      final AiDraftDetail detail =
          await widget.draftsController.openDraft(draft.id);
      if (mounted) {
        setState(() {
          _loadedDetailId = detail.summary.id;
          _triageFilter = _DraftItemTriageFilter.all;
          _collapsedSubtasks.clear();
          _selectedIndices
            ..clear()
            ..addAll(List<int>.generate(detail.items.length, (int i) => i));
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not load draft details.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _persistItems(
    AiDraftDetail detail,
    List<DraftTaskItem> nextItems, {
    String? feedback,
  }) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _banner = null;
      _bannerIsError = false;
    });
    try {
      await widget.draftsController.updateDraft(
        detail.summary.id,
        UpdateDraftRequest(items: nextItems),
      );
      if (mounted) {
        setState(() {
          _selectedIndices.removeWhere((int idx) => idx >= nextItems.length);
          _busy = false;
          if (feedback != null) {
            _banner = feedback;
            _bannerIsError = false;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not save draft changes.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _updateItemsAt(
    AiDraftDetail detail,
    Iterable<int> indices,
    DraftTaskItem Function(DraftTaskItem current) transform, {
    String? feedback,
  }) async {
    final Set<int> targets = indices.toSet();
    if (targets.isEmpty) {
      return;
    }
    final List<DraftTaskItem> updated = List<DraftTaskItem>.generate(
      detail.items.length,
      (int i) => targets.contains(i) ? transform(detail.items[i]) : detail.items[i],
    );
    await _persistItems(detail, updated, feedback: feedback);
  }

  // ---------------------------------------------------------------------------
  // Label lookups for closed-catalog IDs
  // ---------------------------------------------------------------------------

  String _workspaceName(String? workspaceId) {
    if (workspaceId == null || workspaceId.isEmpty) {
      return '';
    }
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null) {
      return workspaceId;
    }
    return wsCtrl.workspaces
            .where((Workspace w) => w.id == workspaceId)
            .firstOrNull
            ?.name ??
        workspaceId;
  }

  String _projectName(String? workspaceId, String? projectId) {
    if (projectId == null || projectId.isEmpty) {
      return '';
    }
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null) {
      return projectId;
    }
    final Iterable<Project> pool = workspaceId != null
        ? wsCtrl.projectsFor(workspaceId)
        : wsCtrl.allProjects;
    return pool.where((Project p) => p.id == projectId).firstOrNull?.name ??
        wsCtrl.allProjects
            .where((Project p) => p.id == projectId)
            .firstOrNull
            ?.name ??
        projectId;
  }

  String _listName(String? workspaceId, String? listId) {
    if (listId == null || listId.isEmpty) {
      return '';
    }
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null) {
      return listId;
    }
    final Iterable<TaskList> pool = workspaceId != null
        ? wsCtrl.listsFor(workspaceId)
        : wsCtrl.allLists;
    return pool.where((TaskList l) => l.id == listId).firstOrNull?.name ??
        wsCtrl.allLists
            .where((TaskList l) => l.id == listId)
            .firstOrNull
            ?.name ??
        listId;
  }

  String _destinationSummary(DraftTaskItem item) {
    final List<String> parts = <String>[
      if (item.targetWorkspaceId != null)
        _workspaceName(item.targetWorkspaceId),
      if (item.targetProjectId != null)
        _projectName(item.targetWorkspaceId, item.targetProjectId),
      if (item.targetListId != null)
        _listName(item.targetWorkspaceId, item.targetListId),
    ].where((String s) => s.trim().isNotEmpty).toList(growable: false);
    if (parts.isEmpty) {
      return 'Unassigned';
    }
    return parts.join(' / ');
  }

  String _parentTaskLabel(DraftTaskItem item) {
    final String? pid = item.targetParentTaskId;
    if (pid == null || pid.isEmpty) {
      return '';
    }
    final String? cached = _knownParentTitles[pid];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final TaskSummary? loaded = widget.tasksController?.allLoadedTasks
        .where((TaskSummary t) => t.id == pid)
        .firstOrNull;
    if (loaded != null) {
      return loaded.title;
    }
    final DraftLinkCandidate? cand = item.parentTaskCandidates
        .where((DraftLinkCandidate c) => c.entityId == pid)
        .firstOrNull;
    if (cand != null && cand.label.isNotEmpty) {
      return cand.label;
    }
    return 'Parent linked';
  }

  String _roleLabel(String roleId) {
    return widget.planningController?.roles
            .where((UserRole r) => r.id == roleId)
            .firstOrNull
            ?.name ??
        roleId;
  }

  String _goalLabel(String goalId) {
    return widget.planningController?.goals
            .where((GoalSummary g) => g.id == goalId)
            .firstOrNull
            ?.title ??
        goalId;
  }

  // ---------------------------------------------------------------------------
  // Pickers (used by BOTH Sticky Bulk Allocation Bar AND per-row inline chips)
  // ---------------------------------------------------------------------------

  Future<void> _pickDestinationFor(
    AiDraftDetail detail,
    Iterable<int> indices, {
    String? initialWorkspaceId,
    String? initialProjectId,
    String? initialListId,
  }) async {
    final WorkspacesController? wsCtrl = widget.workspacesController;
    if (wsCtrl == null || wsCtrl.workspaces.isEmpty) {
      return;
    }
    await _preloadWorkspacesCatalog();
    if (!mounted) {
      return;
    }

    String? wsId = initialWorkspaceId ?? wsCtrl.activeWorkspaceId ?? wsCtrl.workspaces.first.id;
    String? projId = initialProjectId;
    String? listId = initialListId;

    final ({bool cleared, String? workspaceId, String? projectId, String? listId})?
        picked = await showDialog<
            ({bool cleared, String? workspaceId, String? projectId, String? listId})>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(void Function()) setLocal) {
            final List<Workspace> workspaces = wsCtrl.workspaces;
            final String? validWs =
                workspaces.any((Workspace w) => w.id == wsId) ? wsId : null;
            final List<Project> projects =
                validWs == null ? const <Project>[] : wsCtrl.projectsFor(validWs);
            final String? validProj =
                projId != null && projects.any((Project p) => p.id == projId)
                    ? projId
                    : null;
            final List<TaskList> allWsLists =
                validWs == null ? const <TaskList>[] : wsCtrl.listsFor(validWs);
            final List<TaskList> filteredLists = validProj == null
                ? allWsLists
                : allWsLists
                    .where((TaskList l) => l.projectId == validProj)
                    .toList(growable: false);
            final String? validList =
                listId != null && filteredLists.any((TaskList l) => l.id == listId)
                    ? listId
                    : null;

            return AlertDialog(
              title: Text(
                indices.length > 1
                    ? 'Assign Destination (${indices.length} items)'
                    : 'Assign Destination',
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>('draft_dest_ws_$validWs'),
                      initialValue: validWs,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Workspace'),
                      items: workspaces
                          .map(
                            (Workspace w) => DropdownMenuItem<String>(
                              value: w.id,
                              child: Text(
                                w.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? next) async {
                        if (next == null) return;
                        await wsCtrl.ensureWorkspaceLoaded(next);
                        setLocal(() {
                          wsId = next;
                          projId = null;
                          listId = null;
                        });
                      },
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    DropdownButtonFormField<String?>(
                      key: ValueKey<String>(
                        'draft_dest_proj_${validWs}_$validProj',
                      ),
                      initialValue: validProj,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Project (optional)',
                      ),
                      items: <DropdownMenuItem<String?>>[
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None (Standalone workspace)'),
                        ),
                        for (final Project p in projects)
                          DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (String? next) {
                        setLocal(() {
                          projId = next;
                          if (next != null &&
                              listId != null &&
                              !allWsLists.any(
                                (TaskList l) =>
                                    l.id == listId && l.projectId == next,
                              )) {
                            listId = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    DropdownButtonFormField<String?>(
                      key: ValueKey<String>(
                        'draft_dest_list_${validWs}_${validProj}_$validList',
                      ),
                      initialValue: validList,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'List (optional)',
                      ),
                      items: <DropdownMenuItem<String?>>[
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None'),
                        ),
                        for (final TaskList l in filteredLists)
                          DropdownMenuItem<String?>(
                            value: l.id,
                            child: Text(
                              l.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (String? next) {
                        setLocal(() {
                          listId = next;
                          if (next != null) {
                            final TaskList? chosen = allWsLists
                                .where((TaskList l) => l.id == next)
                                .firstOrNull;
                            if (chosen?.projectId != null) {
                              projId = chosen!.projectId;
                            }
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                AsodyaButton(
                  label: 'Clear',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.ghost,
                  onPressed: () => Navigator.of(ctx).pop((
                    cleared: true,
                    workspaceId: null,
                    projectId: null,
                    listId: null,
                  )),
                ),
                AsodyaButton(
                  label: 'Cancel',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  onPressed: () => Navigator.of(ctx).pop(null),
                ),
                AsodyaButton(
                  label: 'Apply',
                  size: AsodyaButtonSize.small,
                  onPressed: () => Navigator.of(ctx).pop((
                    cleared: false,
                    workspaceId: validWs,
                    projectId: validProj,
                    listId: validList,
                  )),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked == null || !mounted) {
      return;
    }

    await _updateItemsAt(
      detail,
      indices,
      (DraftTaskItem current) {
        if (picked.cleared) {
          return current.copyWith(
            clearTargetWorkspaceId: true,
            clearTargetProjectId: true,
            clearTargetListId: true,
            clearTargetListGroupId: true,
            clearTargetParentTaskId: true,
            clearLinkConfidence: true,
            clearLinkReason: true,
          );
        }
        final bool wsChanged = picked.workspaceId != current.targetWorkspaceId;
        return current.copyWith(
          targetWorkspaceId: picked.workspaceId,
          targetProjectId: picked.projectId,
          clearTargetProjectId: picked.projectId == null,
          targetListId: picked.listId,
          clearTargetListId: picked.listId == null,
          clearTargetListGroupId: true,
          clearTargetParentTaskId: wsChanged,
          linkReason: 'Assigned manually',
        );
      },
      feedback: picked.cleared
          ? 'Cleared destination for ${indices.length} item${indices.length == 1 ? '' : 's'}.'
          : 'Updated destination for ${indices.length} item${indices.length == 1 ? '' : 's'}.',
    );
  }

  Future<void> _pickParentFor(
    AiDraftDetail detail,
    Iterable<int> indices, {
    String? initialWorkspaceId,
    String? selectedParentId,
    List<DraftLinkCandidate> suggestedParents = const <DraftLinkCandidate>[],
  }) async {
    final TasksController? tasksCtrl = widget.tasksController;
    if (tasksCtrl == null) {
      return;
    }
    final ParentTaskPickerResult? result = await showParentTaskPicker(
      context,
      tasksController: tasksCtrl,
      workspacesController: widget.workspacesController,
      initialWorkspaceId: initialWorkspaceId,
      selectedParentId: selectedParentId,
      suggestedParents: suggestedParents,
      title: indices.length > 1
          ? 'Attach Parent Task (${indices.length} items)'
          : 'Attach Parent Task',
    );
    if (result == null || !mounted) {
      return;
    }
    if (result.cleared) {
      await _updateItemsAt(
        detail,
        indices,
        (DraftTaskItem current) =>
            current.copyWith(clearTargetParentTaskId: true),
        feedback: 'Cleared parent task link.',
      );
      return;
    }
    final ParentTaskSelection? picked = result.selection;
    if (picked == null) {
      return;
    }
    _knownParentTitles[picked.taskId] = picked.title;
    await _updateItemsAt(
      detail,
      indices,
      (DraftTaskItem current) => current.copyWith(
        targetParentTaskId: picked.taskId,
        targetWorkspaceId: picked.workspaceId.isNotEmpty
            ? picked.workspaceId
            : current.targetWorkspaceId,
        targetProjectId: picked.projectId,
        clearTargetProjectId: picked.projectId == null,
        targetListId: picked.listId,
        clearTargetListId: picked.listId == null,
        linkReason: 'Attached under "${picked.title}"',
      ),
      feedback: 'Attached under "${picked.title}".',
    );
  }

  Future<void> _pickRolesFor(
    AiDraftDetail detail,
    Iterable<int> indices, {
    List<String> initialRoleIds = const <String>[],
  }) async {
    final List<UserRole> roles =
        widget.planningController?.roles ?? const <UserRole>[];
    if (roles.isEmpty) {
      return;
    }
    final Set<String> chosen = Set<String>.from(initialRoleIds);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          return AlertDialog(
            title: Text(
              indices.length > 1
                  ? 'Assign Roles (${indices.length} items)'
                  : 'Assign Roles',
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400, maxHeight: 360),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final UserRole role in roles)
                      CheckboxListTile(
                        dense: true,
                        value: chosen.contains(role.id),
                        title: Text(role.name),
                        subtitle: role.description != null &&
                                role.description!.isNotEmpty
                            ? Text(role.description!)
                            : null,
                        onChanged: (bool? checked) {
                          setLocal(() {
                            if (checked == true) {
                              chosen.add(role.id);
                            } else {
                              chosen.remove(role.id);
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
                label: 'Clear',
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
    if (ok == true && mounted) {
      final List<String> nextRoles = List<String>.unmodifiable(chosen);
      await _updateItemsAt(
        detail,
        indices,
        (DraftTaskItem current) => current.copyWith(roleIds: nextRoles),
        feedback: 'Updated roles for ${indices.length} item${indices.length == 1 ? '' : 's'}.',
      );
    }
  }

  Future<void> _pickGoalsFor(
    AiDraftDetail detail,
    Iterable<int> indices, {
    List<String> initialGoalIds = const <String>[],
  }) async {
    final List<GoalSummary> goals =
        widget.planningController?.goals ?? const <GoalSummary>[];
    if (goals.isEmpty) {
      return;
    }
    final Set<String> chosen = Set<String>.from(initialGoalIds);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          return AlertDialog(
            title: Text(
              indices.length > 1
                  ? 'Link Goals (${indices.length} items)'
                  : 'Link Goals',
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420, maxHeight: 360),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final GoalSummary goal in goals)
                      CheckboxListTile(
                        dense: true,
                        value: chosen.contains(goal.id),
                        title: Text(goal.title),
                        subtitle: Text(
                          goal.horizon != null
                              ? '${taskHorizonLabel(goal.horizon!)} · ${goal.progress.progressPercent.round()}%'
                              : '${goal.progress.progressPercent.round()}% complete',
                        ),
                        onChanged: (bool? checked) {
                          setLocal(() {
                            if (checked == true) {
                              chosen.add(goal.id);
                            } else {
                              chosen.remove(goal.id);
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
                label: 'Clear',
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
    if (ok == true && mounted) {
      final List<String> nextGoals = List<String>.unmodifiable(chosen);
      await _updateItemsAt(
        detail,
        indices,
        (DraftTaskItem current) => current.copyWith(goalIds: nextGoals),
        feedback: 'Updated goals for ${indices.length} item${indices.length == 1 ? '' : 's'}.',
      );
    }
  }

  Future<void> _pickPriorityFor(
    AiDraftDetail detail,
    Iterable<int> indices,
  ) async {
    final int? picked = await showDialog<int>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: Text(
          indices.length > 1
              ? 'Set Priority (${indices.length} items)'
              : 'Set Priority',
        ),
        children: <Widget>[
          for (final int p in const <int>[1, 2, 3, 4])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(p),
              child: Text('P$p · ${taskPriorityLabel(p)}'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(0),
            child: const Text('Clear priority'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    await _updateItemsAt(
      detail,
      indices,
      (DraftTaskItem current) => picked == 0
          ? current.copyWith(clearPriority: true)
          : current.copyWith(priority: picked),
      feedback: picked == 0
          ? 'Cleared priority.'
          : 'Set priority P$picked for ${indices.length} item${indices.length == 1 ? '' : 's'}.',
    );
  }

  String _isoDateOnly(DateTime d) {
    final String y = d.year.toString().padLeft(4, '0');
    final String m = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _pickDueDateFor(
    AiDraftDetail detail,
    Iterable<int> indices,
  ) async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime tomorrow = today.add(const Duration(days: 1));
    final DateTime nextWeek = today.add(const Duration(days: 7));

    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: Text(
          indices.length > 1
              ? 'Set Due Date (${indices.length} items)'
              : 'Set Due Date',
        ),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_isoDateOnly(today)),
            child: Text('Today (${_isoDateOnly(today)})'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_isoDateOnly(tomorrow)),
            child: Text('Tomorrow (${_isoDateOnly(tomorrow)})'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_isoDateOnly(nextWeek)),
            child: Text('Next week (${_isoDateOnly(nextWeek)})'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('__calendar__'),
            child: const Text('Choose calendar date...'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('__clear__'),
            child: const Text('Clear due date'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    String? resolvedDate;
    bool clear = false;
    if (choice == '__clear__') {
      clear = true;
    } else if (choice == '__calendar__') {
      final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: today,
        firstDate: today.subtract(const Duration(days: 365)),
        lastDate: today.add(const Duration(days: 365 * 5)),
      );
      if (picked == null || !mounted) {
        return;
      }
      resolvedDate = _isoDateOnly(picked);
    } else {
      resolvedDate = choice;
    }

    await _updateItemsAt(
      detail,
      indices,
      (DraftTaskItem current) => clear
          ? current.copyWith(clearSuggestedDueDate: true)
          : current.copyWith(suggestedDueDate: resolvedDate),
      feedback: clear ? 'Cleared due date.' : 'Set due date to $resolvedDate.',
    );
  }

  Future<void> _removeSelectedItems(AiDraftDetail detail) async {
    if (_selectedIndices.isEmpty) {
      return;
    }
    if (_selectedIndices.length >= detail.items.length) {
      setState(() {
        _banner = 'Keep at least one item or use Discard Draft instead.';
        _bannerIsError = true;
      });
      return;
    }
    final List<DraftTaskItem> remaining = <DraftTaskItem>[
      for (int i = 0; i < detail.items.length; i++)
        if (!_selectedIndices.contains(i)) detail.items[i],
    ];
    final int removedCount = detail.items.length - remaining.length;
    await _persistItems(
      detail,
      remaining,
      feedback:
          'Removed $removedCount item${removedCount == 1 ? '' : 's'} from draft.',
    );
  }

  /// Applies a 1-click semantic candidate chip (`Option 1A` and `Option 4B`).
  Future<void> _applyCandidateChip(
    AiDraftDetail detail,
    int index,
    DraftLinkCandidate cand,
  ) async {
    await _updateItemsAt(
      detail,
      <int>[index],
      (DraftTaskItem current) {
        switch (cand.entityType) {
          case 'list':
            return current.copyWith(
              targetWorkspaceId: cand.workspaceId ?? current.targetWorkspaceId,
              targetProjectId: cand.projectId,
              clearTargetProjectId: cand.projectId == null,
              targetListId: cand.entityId,
              targetListGroupId: cand.listGroupId,
              clearTargetListGroupId: cand.listGroupId == null,
              linkConfidence: cand.score,
              linkReason: 'Selected list "${cand.label}" (${cand.scorePercent}%)',
            );
          case 'project':
            return current.copyWith(
              targetWorkspaceId: cand.workspaceId ?? current.targetWorkspaceId,
              targetProjectId: cand.entityId,
              clearTargetListId: true,
              clearTargetListGroupId: true,
              linkConfidence: cand.score,
              linkReason:
                  'Selected project "${cand.label}" (${cand.scorePercent}%)',
            );
          case 'workspace':
            return current.copyWith(
              targetWorkspaceId: cand.entityId,
              clearTargetProjectId: true,
              clearTargetListId: true,
              clearTargetListGroupId: true,
              clearTargetParentTaskId: true,
              linkConfidence: cand.score,
              linkReason:
                  'Selected workspace "${cand.label}" (${cand.scorePercent}%)',
            );
          case 'list_group':
            return current.copyWith(
              targetWorkspaceId: cand.workspaceId ?? current.targetWorkspaceId,
              targetProjectId: cand.projectId ?? current.targetProjectId,
              targetListGroupId: cand.entityId,
              linkConfidence: cand.score,
              linkReason:
                  'Selected list group "${cand.label}" (${cand.scorePercent}%)',
            );
          case 'role':
            final Set<String> roles = Set<String>.from(current.roleIds)
              ..add(cand.entityId);
            return current.copyWith(roleIds: List<String>.unmodifiable(roles));
          case 'goal':
            final Set<String> goals = Set<String>.from(current.goalIds)
              ..add(cand.entityId);
            return current.copyWith(goalIds: List<String>.unmodifiable(goals));
          case 'parent_task':
            _knownParentTitles[cand.entityId] = cand.label;
            return current.copyWith(
              targetParentTaskId: cand.entityId,
              targetWorkspaceId: cand.workspaceId ?? current.targetWorkspaceId,
              targetProjectId: cand.projectId ?? current.targetProjectId,
              linkReason:
                  'Attached under "${cand.label}" (${cand.scorePercent}%)',
            );
          default:
            return current;
        }
      },
      feedback: 'Applied "${cand.label}" (${cand.scorePercent}%).',
    );
  }

  // ---------------------------------------------------------------------------
  // Inline 1-level Subtask Editor (Option 3A)
  // ---------------------------------------------------------------------------

  Future<void> _addSubtaskToItem(AiDraftDetail detail, int index) async {
    String rawTitle = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Add Proposed Subtask'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: TextFormField(
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Subtask title'),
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
            label: 'Add',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String clean = rawTitle.trim();
    if (ok == true && clean.isNotEmpty && mounted) {
      _collapsedSubtasks.remove(index);
      await _updateItemsAt(
        detail,
        <int>[index],
        (DraftTaskItem current) => current.copyWith(
          subtasks: <DraftSubtaskItem>[
            ...current.subtasks,
            DraftSubtaskItem(title: clean),
          ],
        ),
      );
    }
  }

  Future<void> _editSubtaskInItem(
    AiDraftDetail detail,
    int itemIndex,
    int subtaskIndex,
  ) async {
    final DraftSubtaskItem currentSub =
        detail.items[itemIndex].subtasks[subtaskIndex];
    String rawTitle = currentSub.title;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Rename Subtask'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: TextFormField(
            initialValue: rawTitle,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Subtask title'),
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
            label: 'Save',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String clean = rawTitle.trim();
    if (ok == true && clean.isNotEmpty && mounted) {
      await _updateItemsAt(
        detail,
        <int>[itemIndex],
        (DraftTaskItem current) {
          final List<DraftSubtaskItem> nextSubs =
              List<DraftSubtaskItem>.from(current.subtasks);
          nextSubs[subtaskIndex] = currentSub.copyWith(title: clean);
          return current.copyWith(subtasks: nextSubs);
        },
      );
    }
  }

  Future<void> _removeSubtaskInItem(
    AiDraftDetail detail,
    int itemIndex,
    int subtaskIndex,
  ) async {
    await _updateItemsAt(
      detail,
      <int>[itemIndex],
      (DraftTaskItem current) {
        final List<DraftSubtaskItem> nextSubs =
            List<DraftSubtaskItem>.from(current.subtasks)
              ..removeAt(subtaskIndex);
        return current.copyWith(subtasks: nextSubs);
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Text & Date Edit Modal for Single Item
  // ---------------------------------------------------------------------------

  Future<void> _editDraftItem(AiDraftDetail detail, int index) async {
    final DraftTaskItem current = detail.items[index];
    String rawTitle = current.title;
    String rawDesc = current.description ?? '';
    String rawDue = formatShortIsoDate(current.suggestedDueDate);

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Edit Proposed Task'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                initialValue: rawTitle,
                decoration: const InputDecoration(labelText: 'Title'),
                autofocus: true,
                onChanged: (String v) => rawTitle = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                initialValue: rawDesc,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                onChanged: (String v) => rawDesc = v,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                initialValue: rawDue,
                decoration: const InputDecoration(
                  labelText: 'Suggested due date (YYYY-MM-DD)',
                ),
                onChanged: (String v) => rawDue = v,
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
            label: 'Save Item',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    final String nextTitle = rawTitle.trim();
    final String nextDesc = rawDesc.trim();
    final String nextDue = rawDue.trim();

    if (ok == true && nextTitle.isNotEmpty) {
      await _updateItemsAt(
        detail,
        <int>[index],
        (DraftTaskItem item) => item.copyWith(
          title: nextTitle,
          description: nextDesc.isEmpty ? null : nextDesc,
          clearDescription: nextDesc.isEmpty,
          suggestedDueDate: nextDue.isEmpty ? null : nextDue,
          clearSuggestedDueDate: nextDue.isEmpty,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Apply / Discard / Refresh
  // ---------------------------------------------------------------------------

  Future<void> _applySelected(AiDraftDetail detail) async {
    if (_selectedIndices.isEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      final List<int> indices = _selectedIndices.toList()..sort();
      final ApplyDraftResult res = await widget.draftsController.acceptDraft(
        detail.summary.id,
        workspaceId: widget.workspaceId,
        selectedIndices: indices,
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _loadedDetailId = null;
          _banner =
              'Created ${res.createdTasks.length} task${res.createdTasks.length == 1 ? '' : 's'} from draft.';
          _bannerIsError = false;
        });
        widget.onDraftApplied();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not apply draft.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _discard(String draftId) async {
    setState(() => _busy = true);
    try {
      await widget.draftsController.rejectDraft(draftId);
      if (mounted) {
        setState(() {
          _busy = false;
          _loadedDetailId = null;
          _banner = 'Draft discarded.';
          _bannerIsError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = 'Could not discard draft.';
          _bannerIsError = true;
        });
      }
    }
  }

  Future<void> _refreshDrafts() async {
    final DraftsController ctrl = widget.draftsController;
    if (ctrl.isLoading) {
      return;
    }
    setState(() {
      _banner = null;
      _bannerIsError = false;
    });
    await ctrl.loadDrafts();
    if (!mounted) {
      return;
    }
    final DateTime now = DateTime.now();
    final String hh = now.hour.toString().padLeft(2, '0');
    final String mm = now.minute.toString().padLeft(2, '0');
    final String ss = now.second.toString().padLeft(2, '0');
    final String stamp = '$hh:$mm:$ss';

    if (ctrl.errorMessage != null && ctrl.errorMessage!.trim().isNotEmpty) {
      final String err = ctrl.errorMessage!.trim();
      setState(() {
        _banner = '$err ($stamp)';
        _bannerIsError = true;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (_loadedDetailId != null &&
        ctrl.drafts.any((AiDraftSummary d) => d.id == _loadedDetailId)) {
      await ctrl.openDraft(_loadedDetailId!);
    }
    if (!mounted) {
      return;
    }
    final int pendingCount = ctrl.pendingDrafts.length;
    final int totalCount = ctrl.drafts.length;
    final String msg = pendingCount > 0
        ? 'Drafts refreshed ($stamp): $pendingCount pending review ($totalCount total).'
        : (totalCount > 0
            ? 'Up to date ($stamp): 0 pending drafts ($totalCount in Applied/Discarded).'
            : 'Up to date ($stamp): 0 AI drafts found.');
    setState(() {
      _bannerIsError = false;
      _banner = msg;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          action: pendingCount == 0 && totalCount > 0 && _filterStatus != null
              ? SnackBarAction(
                  label: 'View All',
                  onPressed: () {
                    if (mounted) {
                      setState(() => _filterStatus = null);
                    }
                  },
                )
              : null,
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<Listenable> listenables = <Listenable>[
      widget.draftsController,
      if (widget.workspacesController != null) widget.workspacesController!,
      if (widget.planningController != null) widget.planningController!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (BuildContext context, Widget? _) {
        _syncSelectedDetailFromController();
        final DraftsController ctrl = widget.draftsController;
        final String q = widget.searchQuery.trim().toLowerCase();
        final List<AiDraftSummary> filtered = ctrl.drafts
            .where((AiDraftSummary d) {
              if (_filterStatus != null && d.status != _filterStatus) {
                return false;
              }
              if (q.isNotEmpty) {
                final String hay =
                    '${d.sourceNoteId ?? ''} ${d.ownerAppId} ${d.status.value}'
                        .toLowerCase();
                if (!hay.contains(q)) {
                  return false;
                }
              }
              return true;
            })
            .toList();
        final AiDraftDetail? activeDetail =
            ctrl.selectedDraft?.summary.id == _loadedDetailId
                ? ctrl.selectedDraft
                : null;
        final double viewportWidth = MediaQuery.sizeOf(context).width;

        return RefreshIndicator(
          onRefresh: _refreshDrafts,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(
              AsodyaSpacing.isMobile(viewportWidth)
                  ? AsodyaSpacing.md
                  : AsodyaSpacing.lg,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AsodyaSpacing.contentMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AsodyaWorkspaceHeader(
                      title: 'AI Drafts Inbox',
                      subtitle:
                          'Review, bulk-allocate to existing workspaces, projects, lists, roles, and goals, then apply into Tasks.',
                      countLabel: '${filtered.length} drafts',
                      countTone: AsodyaBadgeTone.info,
                      bottomSpacing: AsodyaSpacing.md,
                      actions: <Widget>[
                        AsodyaButton(
                          label: ctrl.isLoading ? 'Refreshing...' : 'Refresh',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.secondary,
                          loading: ctrl.isLoading,
                          leading:
                              const AsodyaIcon(AsodyaIcons.refresh, size: 14),
                          onPressed: ctrl.isLoading ? null : _refreshDrafts,
                        ),
                      ],
                      toolbar: AsodyaFilterBar<DraftStatus?>(
                        options: <AsodyaFilterOption<DraftStatus?>>[
                          const AsodyaFilterOption<DraftStatus?>(
                            value: DraftStatus.pendingReview,
                            label: 'Pending Review',
                          ),
                          const AsodyaFilterOption<DraftStatus?>(
                            value: DraftStatus.applied,
                            label: 'Applied',
                          ),
                          const AsodyaFilterOption<DraftStatus?>(
                            value: DraftStatus.discarded,
                            label: 'Discarded',
                          ),
                          const AsodyaFilterOption<DraftStatus?>(
                            value: null,
                            label: 'All',
                          ),
                        ],
                        selectedValue: _filterStatus,
                        onSelected: (DraftStatus? next) =>
                            setState(() => _filterStatus = next),
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    AsodyaCard(
                      maxWidth: 820,
                      padding: const EdgeInsets.all(AsodyaSpacing.md),
                      child: Row(
                        children: <Widget>[
                          const AsodyaBadge(
                            label: 'AI OUTPUT',
                            tone: AsodyaBadgeTone.info,
                            uppercase: true,
                          ),
                          const SizedBox(width: AsodyaSpacing.md),
                          Expanded(
                            child: Text(
                              'Closed-catalog semantic linking attaches only to your existing workspaces, projects, lists, roles, and goals. New containers are never created automatically.',
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_banner != null || ctrl.errorMessage != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      AsodyaBadge(
                        label: _banner ?? ctrl.errorMessage!,
                        tone: (_bannerIsError ||
                                (_banner == null && ctrl.errorMessage != null))
                            ? AsodyaBadgeTone.danger
                            : AsodyaBadgeTone.info,
                        accentEdge: (_bannerIsError ||
                                (_banner == null && ctrl.errorMessage != null))
                            ? AsodyaAccentEdge.left
                            : null,
                      ),
                    ],
                    const SizedBox(height: AsodyaSpacing.lg),
                    if (ctrl.isLoading && ctrl.drafts.isEmpty && _banner == null)
                      const Padding(
                        padding:
                            EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (filtered.isEmpty)
                      AsodyaEmptyState(
                        state: AsodyaVisualState.emptyTasks,
                        title: 'AI Drafts inbox is clear',
                        body: _filterStatus == DraftStatus.pendingReview &&
                                ctrl.drafts.isNotEmpty
                            ? 'No pending drafts right now. ${ctrl.drafts.length} previous draft(s) are in Applied or Discarded.'
                            : 'Select text in Annotations to generate task drafts for review here.',
                        primaryActionLabel: ctrl.isLoading
                            ? 'Refreshing...'
                            : 'Refresh Drafts',
                        onPrimaryAction: ctrl.isLoading ? null : _refreshDrafts,
                        secondaryActionLabel:
                            _filterStatus == DraftStatus.pendingReview &&
                                    ctrl.drafts.isNotEmpty
                                ? 'View All (${ctrl.drafts.length})'
                                : null,
                        onSecondaryAction:
                            _filterStatus == DraftStatus.pendingReview &&
                                    ctrl.drafts.isNotEmpty
                                ? () => setState(() => _filterStatus = null)
                                : null,
                      )
                    else
                      LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          final bool isDesktop = AsodyaSpacing.isDesktop(
                            constraints.maxWidth.isFinite
                                ? constraints.maxWidth
                                : MediaQuery.sizeOf(context).width,
                          );
                          final Widget listCol = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (final AiDraftSummary draft
                                  in filtered) ...<Widget>[
                                _buildDraftSummaryCard(
                                  context,
                                  tokens,
                                  textTheme,
                                  draft,
                                  selected: _loadedDetailId == draft.id,
                                ),
                                const SizedBox(height: AsodyaSpacing.sm),
                              ],
                            ],
                          );

                          if (activeDetail == null) {
                            return listCol;
                          }

                          final Widget detailPane = _buildDraftDetailPane(
                            context,
                            tokens,
                            textTheme,
                            activeDetail,
                          );

                          return isDesktop
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(flex: 2, child: listCol),
                                    const SizedBox(width: AsodyaSpacing.lg),
                                    Expanded(flex: 3, child: detailPane),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    listCol,
                                    const SizedBox(height: AsodyaSpacing.lg),
                                    detailPane,
                                  ],
                                );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDraftSummaryCard(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftSummary draft, {
    required bool selected,
  }) {
    final AsodyaBadgeTone statusTone = switch (draft.status) {
      DraftStatus.pendingReview => AsodyaBadgeTone.caution,
      DraftStatus.applied => AsodyaBadgeTone.success,
      DraftStatus.discarded => AsodyaBadgeTone.neutral,
      DraftStatus.expired => AsodyaBadgeTone.danger,
    };

    return AsodyaCard(
      maxWidth: 560,
      accentEdge: selected ? AsodyaAccentEdge.left : null,
      accentColor: selected ? tokens.brandPurple : null,
      borderColor: selected ? tokens.brandPurple : tokens.border,
      padding: const EdgeInsets.all(AsodyaSpacing.md),
      onTap: () => _openDraft(draft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              const AsodyaBadge(
                label: 'AI OUTPUT',
                tone: AsodyaBadgeTone.info,
                uppercase: true,
              ),
              AsodyaBadge(label: draft.status.value, tone: statusTone),
              AsodyaBadge(
                label: draft.ownerAppId,
                tone: AsodyaBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Text(
            draft.sourceNoteId != null
                ? 'Draft from note ${draft.sourceNoteId}'
                : 'Extracted task proposal',
            style: textTheme.titleSmall?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            'Expires ${formatShortIsoDate(draft.expiresAt)}',
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildDraftDetailPane(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftDetail detail,
  ) {
    final bool editable = detail.summary.status.isEditable;
    final int needsCount =
        detail.items.where((DraftTaskItem i) => i.needsAllocation).length;
    final int autoCount =
        detail.items.where((DraftTaskItem i) => i.isAutoMatched).length;

    final List<int> visibleIndices = <int>[
      for (int i = 0; i < detail.items.length; i++)
        if (_triageFilter == _DraftItemTriageFilter.all ||
            (_triageFilter == _DraftItemTriageFilter.needsAllocation &&
                detail.items[i].needsAllocation) ||
            (_triageFilter == _DraftItemTriageFilter.autoMatched &&
                detail.items[i].isAutoMatched))
          i,
    ];

    int selectedSubtasksCount = 0;
    for (final int idx in _selectedIndices) {
      if (idx >= 0 && idx < detail.items.length) {
        selectedSubtasksCount += detail.items[idx].subtasks.length;
      }
    }
    final int selectedTaskCount = _selectedIndices.length;
    final String applyLabel = selectedSubtasksCount > 0
        ? 'Apply $selectedTaskCount task${selectedTaskCount == 1 ? '' : 's'} ($selectedSubtasksCount subtask${selectedSubtasksCount == 1 ? '' : 's'})'
        : 'Apply Selected ($selectedTaskCount)';

    return AsodyaCard(
      maxWidth: 780,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AsodyaBadge(
                label: 'AI OUTPUT',
                tone: AsodyaBadgeTone.info,
                uppercase: true,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  '${detail.items.length} proposed item${detail.items.length == 1 ? '' : 's'}',
                  style: textTheme.titleMedium?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (detail.summary.schemaVersion >= 3)
                const AsodyaBadge(
                  label: 'v3 linked',
                  tone: AsodyaBadgeTone.neutral,
                ),
            ],
          ),
          if (detail.sourceExcerpt != null &&
              detail.sourceExcerpt!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            Container(
              padding: const EdgeInsets.all(AsodyaSpacing.md),
              decoration: BoxDecoration(
                color: tokens.surfaceL2,
                borderRadius: AsodyaRadius.controlBorder,
                border: Border.all(color: tokens.border),
              ),
              child: Text(
                detail.sourceExcerpt!,
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ),
          ],

          // Triage filter pills (All, Needs Allocation, Auto-Matched)
          if (detail.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            AsodyaFilterBar<_DraftItemTriageFilter>(
              options: <AsodyaFilterOption<_DraftItemTriageFilter>>[
                AsodyaFilterOption<_DraftItemTriageFilter>(
                  value: _DraftItemTriageFilter.all,
                  label: 'All (${detail.items.length})',
                ),
                AsodyaFilterOption<_DraftItemTriageFilter>(
                  value: _DraftItemTriageFilter.needsAllocation,
                  label: 'Needs Allocation ($needsCount)',
                ),
                AsodyaFilterOption<_DraftItemTriageFilter>(
                  value: _DraftItemTriageFilter.autoMatched,
                  label: 'Auto-Matched ($autoCount)',
                ),
              ],
              selectedValue: _triageFilter,
              onSelected: (_DraftItemTriageFilter next) =>
                  setState(() => _triageFilter = next),
            ),
          ],

          // Sticky Bulk Allocation Bar
          if (editable && detail.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            _buildBulkAllocationBar(context, tokens, textTheme, detail),
          ],

          const SizedBox(height: AsodyaSpacing.md),
          if (visibleIndices.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.lg),
              child: Text(
                'No items match this triage filter.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            )
          else
            for (final int i in visibleIndices) ...<Widget>[
              _buildDraftItemRow(
                context,
                tokens,
                textTheme,
                detail,
                i,
                editable: editable,
              ),
              const SizedBox(height: AsodyaSpacing.sm),
            ],

          if (editable) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            Divider(height: 1, color: tokens.border),
            const SizedBox(height: AsodyaSpacing.md),
            Wrap(
              spacing: AsodyaSpacing.sm,
              runSpacing: AsodyaSpacing.sm,
              alignment: WrapAlignment.end,
              children: <Widget>[
                AsodyaButton(
                  key: AiDraftsView.discardDraftButtonKey,
                  label: 'Discard Draft',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.danger,
                  loading: _busy,
                  onPressed: () => _discard(detail.summary.id),
                ),
                AsodyaButton(
                  key: AiDraftsView.applyDraftButtonKey,
                  label: applyLabel,
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.limeConfirm,
                  loading: _busy,
                  onPressed: _selectedIndices.isEmpty
                      ? null
                      : () => _applySelected(detail),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBulkAllocationBar(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftDetail detail,
  ) {
    final bool hasSelection = _selectedIndices.isNotEmpty;
    final bool hasWorkspaces =
        (widget.workspacesController?.workspaces.isNotEmpty ?? false);
    final bool hasTasksCtrl = widget.tasksController != null;
    final bool hasRoles = (widget.planningController?.roles.isNotEmpty ?? false);
    final bool hasGoals = (widget.planningController?.goals.isNotEmpty ?? false);

    return Container(
      key: AiDraftsView.bulkAllocationBarKey,
      padding: const EdgeInsets.all(AsodyaSpacing.sm),
      decoration: BoxDecoration(
        color: hasSelection
            ? tokens.brandPurple.withValues(alpha: 0.08)
            : tokens.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(
          color: hasSelection ? tokens.brandPurple : tokens.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaBadge(
                label: '${_selectedIndices.length} selected',
                tone: hasSelection
                    ? AsodyaBadgeTone.info
                    : AsodyaBadgeTone.neutral,
              ),
              AsodyaButton(
                label: 'Select All',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _selectedIndices
                            ..clear()
                            ..addAll(
                              List<int>.generate(
                                detail.items.length,
                                (int i) => i,
                              ),
                            );
                        }),
              ),
              AsodyaButton(
                label: 'Select Unassigned',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _selectedIndices
                            ..clear()
                            ..addAll(<int>[
                              for (int i = 0; i < detail.items.length; i++)
                                if (detail.items[i].needsAllocation) i,
                            ]);
                        }),
              ),
              AsodyaButton(
                label: 'Clear',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: _busy || !hasSelection
                    ? null
                    : () => setState(_selectedIndices.clear),
              ),
            ],
          ),
          if (hasSelection) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.xs),
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                if (hasWorkspaces)
                  AsodyaButton(
                    key: AiDraftsView.bulkDestinationButtonKey,
                    label: 'Destination',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => _pickDestinationFor(detail, _selectedIndices),
                  ),
                if (hasTasksCtrl)
                  AsodyaButton(
                    key: AiDraftsView.bulkParentButtonKey,
                    label: 'Parent Task',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => _pickParentFor(detail, _selectedIndices),
                  ),
                if (hasRoles)
                  AsodyaButton(
                    key: AiDraftsView.bulkRoleButtonKey,
                    label: 'Role',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => _pickRolesFor(detail, _selectedIndices),
                  ),
                if (hasGoals)
                  AsodyaButton(
                    key: AiDraftsView.bulkGoalButtonKey,
                    label: 'Goal',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => _pickGoalsFor(detail, _selectedIndices),
                  ),
                AsodyaButton(
                  key: AiDraftsView.bulkPriorityButtonKey,
                  label: 'Priority',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  onPressed: _busy
                      ? null
                      : () => _pickPriorityFor(detail, _selectedIndices),
                ),
                AsodyaButton(
                  key: AiDraftsView.bulkDueDateButtonKey,
                  label: 'Due Date',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  onPressed: _busy
                      ? null
                      : () => _pickDueDateFor(detail, _selectedIndices),
                ),
                AsodyaButton(
                  key: AiDraftsView.bulkRemoveButtonKey,
                  label: 'Remove',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.danger,
                  onPressed: _busy ? null : () => _removeSelectedItems(detail),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDraftItemRow(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    AiDraftDetail detail,
    int index, {
    required bool editable,
  }) {
    final DraftTaskItem item = detail.items[index];
    final bool checked = _selectedIndices.contains(index);
    final bool subtasksExpanded = !_collapsedSubtasks.contains(index);
    final bool hasWorkspaces =
        (widget.workspacesController?.workspaces.isNotEmpty ?? false);
    final bool hasTasksCtrl = widget.tasksController != null;
    final bool hasRoles = (widget.planningController?.roles.isNotEmpty ?? false);
    final bool hasGoals = (widget.planningController?.goals.isNotEmpty ?? false);

    // Filter out candidates already applied to this item so 1-click chips stay relevant.
    final List<DraftLinkCandidate> actionableCandidates = item.linkCandidates
        .where((DraftLinkCandidate c) {
          switch (c.entityType) {
            case 'list':
              return item.targetListId != c.entityId;
            case 'project':
              return item.targetProjectId != c.entityId;
            case 'workspace':
              return item.targetWorkspaceId != c.entityId;
            case 'list_group':
              return item.targetListGroupId != c.entityId;
            case 'role':
              return !item.roleIds.contains(c.entityId);
            case 'goal':
              return !item.goalIds.contains(c.entityId);
            case 'parent_task':
              return item.targetParentTaskId != c.entityId;
            default:
              return false;
          }
        })
        .take(6)
        .toList(growable: false);

    return Container(
      key: ValueKey<String>('ai_draft_item_row_$index'),
      padding: const EdgeInsets.all(AsodyaSpacing.sm),
      decoration: BoxDecoration(
        color: tokens.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(
          color: checked
              ? tokens.brandPurple.withValues(alpha: 0.6)
              : tokens.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Checkbox(
                value: checked,
                onChanged: editable
                    ? (bool? next) {
                        setState(() {
                          if (next == true) {
                            _selectedIndices.add(index);
                          } else {
                            _selectedIndices.remove(index);
                          }
                        });
                      }
                    : null,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            style: textTheme.titleSmall?.copyWith(
                              color: tokens.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (item.isAutoMatched)
                          AsodyaBadge(
                            label:
                                'Auto ${(item.linkConfidence! * 100).round()}%',
                            tone: AsodyaBadgeTone.success,
                          ),
                      ],
                    ),
                    if (item.description != null &&
                        item.description!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.xxs),
                      Text(
                        item.description!,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (editable) ...<Widget>[
                IconButton(
                  tooltip: item.isImportant == true
                      ? 'Unmark important'
                      : 'Mark important',
                  visualDensity: VisualDensity.compact,
                  onPressed: _busy
                      ? null
                      : () => _updateItemsAt(
                            detail,
                            <int>[index],
                            (DraftTaskItem cur) => cur.copyWith(
                              isImportant: !(cur.isImportant == true),
                            ),
                          ),
                  icon: AsodyaIcon(
                    item.isImportant == true
                        ? AsodyaIcons.starFilled
                        : AsodyaIcons.star,
                    size: 14,
                    color: item.isImportant == true
                        ? tokens.semantic.warning.restInk
                        : tokens.inkMuted,
                  ),
                ),
                IconButton(
                  key: index == 0 ? AiDraftsView.editItemButtonKey : null,
                  tooltip: 'Edit proposed task',
                  visualDensity: VisualDensity.compact,
                  onPressed: _busy ? null : () => _editDraftItem(detail, index),
                  icon: AsodyaIcon(
                    AsodyaIcons.edit,
                    size: 14,
                    color: tokens.inkMuted,
                  ),
                ),
              ],
            ],
          ),

          // Inline allocation chips
          Padding(
            padding: const EdgeInsets.only(left: 44, top: AsodyaSpacing.xs),
            child: Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                // Destination chip
                ActionChip(
                  key: ValueKey<String>('draft_item_dest_chip_$index'),
                  visualDensity: VisualDensity.compact,
                  avatar: AsodyaIcon(
                    AsodyaIcons.kanban,
                    size: 13,
                    color: item.hasContainerAllocation
                        ? tokens.brandPurple
                        : tokens.inkMuted,
                  ),
                  label: Text(_destinationSummary(item)),
                  onPressed: editable && hasWorkspaces && !_busy
                      ? () => _pickDestinationFor(
                            detail,
                            <int>[index],
                            initialWorkspaceId: item.targetWorkspaceId,
                            initialProjectId: item.targetProjectId,
                            initialListId: item.targetListId,
                          )
                      : null,
                ),

                // Parent task chip (opens On-Demand Parent Task Picker)
                if (hasTasksCtrl || item.targetParentTaskId != null)
                  ActionChip(
                    key: ValueKey<String>('draft_item_parent_chip_$index'),
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.subdirectory_arrow_right, size: 14),
                    label: Text(
                      item.targetParentTaskId != null
                          ? 'Parent: ${_parentTaskLabel(item)}'
                          : '+ Parent',
                    ),
                    onPressed: editable && hasTasksCtrl && !_busy
                        ? () => _pickParentFor(
                              detail,
                              <int>[index],
                              initialWorkspaceId: item.targetWorkspaceId,
                              selectedParentId: item.targetParentTaskId,
                              suggestedParents: item.parentTaskCandidates,
                            )
                        : null,
                  ),

                // Priority chip
                ActionChip(
                  key: ValueKey<String>('draft_item_priority_chip_$index'),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    item.priority != null
                        ? 'P${item.priority} ${taskPriorityLabel(item.priority!)}'
                        : '+ Priority',
                  ),
                  onPressed: editable && !_busy
                      ? () => _pickPriorityFor(detail, <int>[index])
                      : null,
                ),

                // Due date chip
                ActionChip(
                  key: ValueKey<String>('draft_item_due_chip_$index'),
                  visualDensity: VisualDensity.compact,
                  avatar: const AsodyaIcon(AsodyaIcons.calendar, size: 13),
                  label: Text(
                    item.suggestedDueDate != null
                        ? 'Due ${formatShortIsoDate(item.suggestedDueDate)}'
                        : '+ Due Date',
                  ),
                  onPressed: editable && !_busy
                      ? () => _pickDueDateFor(detail, <int>[index])
                      : null,
                ),

                // Role chip
                if (hasRoles || item.roleIds.isNotEmpty)
                  ActionChip(
                    key: ValueKey<String>('draft_item_role_chip_$index'),
                    visualDensity: VisualDensity.compact,
                    avatar: const AsodyaIcon(AsodyaIcons.tag, size: 13),
                    label: Text(
                      item.roleIds.isEmpty
                          ? '+ Role'
                          : item.roleIds.map(_roleLabel).join(', '),
                    ),
                    onPressed: editable && hasRoles && !_busy
                        ? () => _pickRolesFor(
                              detail,
                              <int>[index],
                              initialRoleIds: item.roleIds,
                            )
                        : null,
                  ),

                // Goal chip
                if (hasGoals || item.goalIds.isNotEmpty)
                  ActionChip(
                    key: ValueKey<String>('draft_item_goal_chip_$index'),
                    visualDensity: VisualDensity.compact,
                    avatar: const AsodyaIcon(AsodyaIcons.target, size: 13),
                    label: Text(
                      item.goalIds.isEmpty
                          ? '+ Goal'
                          : item.goalIds.map(_goalLabel).join(', '),
                    ),
                    onPressed: editable && hasGoals && !_busy
                        ? () => _pickGoalsFor(
                              detail,
                              <int>[index],
                              initialGoalIds: item.goalIds,
                            )
                        : null,
                  ),

                // Subtasks toggle chip
                if (item.subtasks.isNotEmpty || editable)
                  ActionChip(
                    key: ValueKey<String>('draft_item_subtasks_chip_$index'),
                    visualDensity: VisualDensity.compact,
                    avatar: AsodyaIcon(
                      subtasksExpanded && item.subtasks.isNotEmpty
                          ? AsodyaIcons.chevronDown
                          : AsodyaIcons.chevronRight,
                      size: 13,
                    ),
                    label: Text(
                      item.subtasks.isEmpty
                          ? '+ Subtask'
                          : '${item.subtasks.length} subtask${item.subtasks.length == 1 ? '' : 's'}',
                    ),
                    onPressed: item.subtasks.isEmpty
                        ? (editable && !_busy
                            ? () => _addSubtaskToItem(detail, index)
                            : null)
                        : () => setState(() {
                              if (_collapsedSubtasks.contains(index)) {
                                _collapsedSubtasks.remove(index);
                              } else {
                                _collapsedSubtasks.add(index);
                              }
                            }),
                  ),
              ],
            ),
          ),

          // Pinned top-3 semantic candidate 1-click chips (Option 1A + 4B)
          if (editable && actionableCandidates.isNotEmpty) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 44, top: AsodyaSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Suggested links (1-click apply):',
                    style: textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.xxs),
                  Wrap(
                    spacing: AsodyaSpacing.xs,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      for (final DraftLinkCandidate cand
                          in actionableCandidates)
                        ActionChip(
                          key: ValueKey<String>(
                            'draft_cand_${index}_${cand.entityType}_${cand.entityId}',
                          ),
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            cand.entityType == 'parent_task'
                                ? Icons.subdirectory_arrow_right
                                : Icons.auto_awesome,
                            size: 13,
                            color: tokens.brandPurple,
                          ),
                          label: Text(_candidateChipLabel(cand)),
                          onPressed: _busy
                              ? null
                              : () => _applyCandidateChip(detail, index, cand),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // Expandable inline 1-level subtask list (Option 3A)
          if (item.subtasks.isNotEmpty && subtasksExpanded) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 44, top: AsodyaSpacing.sm),
              child: Container(
                padding: const EdgeInsets.all(AsodyaSpacing.xs),
                decoration: BoxDecoration(
                  color: tokens.surfaceL1,
                  borderRadius: AsodyaRadius.controlBorder,
                  border: Border.all(color: tokens.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int s = 0; s < item.subtasks.length; s++)
                      Row(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AsodyaSpacing.xs,
                            ),
                            child: AsodyaIcon(
                              AsodyaIcons.checkBox,
                              size: 13,
                              color: tokens.inkMuted,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item.subtasks[s].title,
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.inkPrimary,
                              ),
                            ),
                          ),
                          if (item.subtasks[s].suggestedDueDate != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                right: AsodyaSpacing.xs,
                              ),
                              child: Text(
                                formatShortIsoDate(
                                  item.subtasks[s].suggestedDueDate,
                                ),
                                style: textTheme.labelSmall?.copyWith(
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ),
                          if (editable) ...<Widget>[
                            IconButton(
                              key: ValueKey<String>(
                                'draft_subtask_edit_${index}_$s',
                              ),
                              tooltip: 'Rename subtask',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => _editSubtaskInItem(detail, index, s),
                              icon: AsodyaIcon(
                                AsodyaIcons.edit,
                                size: 12,
                                color: tokens.inkMuted,
                              ),
                            ),
                            IconButton(
                              key: ValueKey<String>(
                                'draft_subtask_delete_${index}_$s',
                              ),
                              tooltip: 'Remove subtask',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () =>
                                      _removeSubtaskInItem(detail, index, s),
                              icon: AsodyaIcon(
                                AsodyaIcons.close,
                                size: 12,
                                color: tokens.semantic.danger.restInk,
                              ),
                            ),
                          ],
                        ],
                      ),
                    if (editable)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AsodyaButton(
                          key: ValueKey<String>('draft_subtask_add_$index'),
                          label: 'Add subtask',
                          size: AsodyaButtonSize.small,
                          variant: AsodyaButtonVariant.ghost,
                          leading: const AsodyaIcon(AsodyaIcons.add, size: 12),
                          onPressed: _busy
                              ? null
                              : () => _addSubtaskToItem(detail, index),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _candidateChipLabel(DraftLinkCandidate cand) {
    final int pct = cand.scorePercent;
    return switch (cand.entityType) {
      'parent_task' => 'Under "${cand.label}"? $pct%',
      'list' => '+ List: ${cand.label} $pct%',
      'project' => '+ Project: ${cand.label} $pct%',
      'workspace' => '+ Workspace: ${cand.label} $pct%',
      'list_group' => '+ Group: ${cand.label} $pct%',
      'role' => '+ Role: ${cand.label} $pct%',
      'goal' => '+ Goal: ${cand.label} $pct%',
      _ => '+ ${cand.label} $pct%',
    };
  }
}
