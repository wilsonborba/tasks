/// Adaptive Task Detail Inspector for Desktop secondary pane, full-workspace
/// expanded editor mode, and Mobile/Tablet modal sheets.
library;

import 'dart:typed_data';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/planning_models.dart';
import '../../../../domain/models/schedule_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/parent_task_picker_sheet.dart';
import '../../handlers/tasks_ui_formatters.dart';
import 'public_share_sheet.dart';
import 'recurrence_builder_sheet.dart';

/// Displays full task metadata, workspace/project/list/parent organization,
/// Life Role binding, Goal links, subtasks checklist, schedule/recurrence,
/// reminders, and opt-in public share controls.
class TaskDetailInspector extends StatefulWidget {
  const TaskDetailInspector({
    super.key,
    required this.task,
    required this.settings,
    required this.tasksController,
    required this.workspaceAllowsPublicSharing,
    required this.onClose,
    required this.onOpenPublicRoute,
    this.workspacesController,
    this.planningController,
    this.expanded = false,
    this.onToggleExpand,
    this.onInspectTask,
    this.onOpenUri,
    this.onPickAttachmentOverride,
  });

  static const Key inspectorKey = ValueKey<String>('task_detail_inspector');
  static const Key expandButtonKey =
      ValueKey<String>('task_inspector_expand_button');
  static const Key workspaceDropdownKey =
      ValueKey<String>('task_inspector_workspace_dropdown');
  static const Key projectDropdownKey =
      ValueKey<String>('task_inspector_project_dropdown');
  static const Key listDropdownKey =
      ValueKey<String>('task_inspector_list_dropdown');
  static const Key parentTaskDropdownKey =
      ValueKey<String>('task_inspector_parent_task_dropdown');
  static const Key roleDropdownKey =
      ValueKey<String>('task_inspector_role_dropdown');
  static const Key subtaskInputKey =
      ValueKey<String>('task_inspector_subtask_input');
  static const Key addSubtaskButtonKey =
      ValueKey<String>('task_inspector_add_subtask');
  static const Key attachFileButtonKey =
      ValueKey<String>('task_inspector_attach_file');
  static const Key rebaseConflictButtonKey =
      ValueKey<String>('task_inspector_rebase_conflict_btn');
  static const Key openRecurrenceButtonKey =
      ValueKey<String>('task_inspector_open_recurrence');
  static const Key openPublicShareButtonKey =
      ValueKey<String>('task_inspector_open_public_share');
  static const Key promoteButtonKey =
      ValueKey<String>('task_inspector_promote_button');
  static const Key saveButtonKey =
      ValueKey<String>('task_inspector_save_button');
  static const Key deleteButtonKey =
      ValueKey<String>('task_inspector_delete_button');

  final TaskDetail task;
  final AppSettings settings;
  final TasksController tasksController;
  final WorkspacesController? workspacesController;
  final PlanningController? planningController;
  final bool workspaceAllowsPublicSharing;
  final bool expanded;
  final VoidCallback? onToggleExpand;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenPublicRoute;
  final ValueChanged<TaskSummary>? onInspectTask;
  final ValueChanged<Uri>? onOpenUri;
  final Future<({String filename, Uint8List bytes, String contentType})?>
      Function()? onPickAttachmentOverride;

  @override
  State<TaskDetailInspector> createState() => _TaskDetailInspectorState();
}

class _TaskDetailInspectorState extends State<TaskDetailInspector> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _dueDateController;
  late TextEditingController _subtaskController;
  late TaskDetail _syncedBaseline;
  late String _workspaceId;
  String? _projectId;
  String? _listId;
  String? _parentTaskId;
  String? _parentTaskTitle;
  late TaskStatus _status;
  late int _priority;
  late bool _isImportant;
  TaskHorizon? _horizon;
  bool _saving = false;
  bool _updatingLinks = false;
  bool _syncingLatestRevision = false;
  bool _revisionConflict = false;
  String? _feedback;
  bool _feedbackIsError = false;
  final Set<String> _expandedSubtasks = <String>{};

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _dueDateController = TextEditingController();
    _subtaskController = TextEditingController();
    _syncFromTask(widget.task);
    _loadAuxData();
  }

  @override
  void didUpdateWidget(covariant TaskDetailInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task.id != widget.task.id) {
      _syncFromTask(widget.task);
      _loadAuxData();
    } else if (oldWidget.task.revision != widget.task.revision) {
      _mergeFromUpdatedTask(widget.task);
    }
  }

  void _syncFromTask(TaskDetail detail) {
    _syncedBaseline = detail;
    _revisionConflict = false;
    _titleController.text = detail.summary.title;
    _descriptionController.text = detail.description ?? '';
    _dueDateController.text = formatShortIsoDate(detail.summary.dueDate);
    _subtaskController.clear();
    _workspaceId = detail.summary.workspaceId;
    _projectId = detail.summary.projectId;
    _listId = detail.summary.listId;
    _parentTaskId = detail.summary.parentTaskId;
    _status = detail.summary.status;
    _priority = detail.summary.priority;
    _isImportant = detail.summary.isImportant;
    _horizon = detail.summary.horizon;
  }

  /// Advances the inspector to a newer server revision without discarding
  /// any form fields the user has edited locally.
  void _mergeFromUpdatedTask(TaskDetail detail) {
    final TaskDetail prev = _syncedBaseline;
    if (_titleController.text == prev.summary.title) {
      _titleController.text = detail.summary.title;
    }
    if (_descriptionController.text == (prev.description ?? '')) {
      _descriptionController.text = detail.description ?? '';
    }
    if (_dueDateController.text == formatShortIsoDate(prev.summary.dueDate)) {
      _dueDateController.text = formatShortIsoDate(detail.summary.dueDate);
    }
    if (_workspaceId == prev.summary.workspaceId) {
      _workspaceId = detail.summary.workspaceId;
    }
    if (_projectId == prev.summary.projectId) {
      _projectId = detail.summary.projectId;
    }
    if (_listId == prev.summary.listId) {
      _listId = detail.summary.listId;
    }
    if (_parentTaskId == prev.summary.parentTaskId) {
      _parentTaskId = detail.summary.parentTaskId;
    }
    if (_status == prev.summary.status) {
      _status = detail.summary.status;
    }
    if (_priority == prev.summary.priority) {
      _priority = detail.summary.priority;
    }
    if (_isImportant == prev.summary.isImportant) {
      _isImportant = detail.summary.isImportant;
    }
    if (_horizon == prev.summary.horizon) {
      _horizon = detail.summary.horizon;
    }
    _syncedBaseline = detail;
    _revisionConflict = false;
  }

  Future<void> _loadAuxData() async {
    if (widget.workspacesController != null) {
      await widget.workspacesController!.ensureWorkspaceLoaded(_workspaceId);
    }
    try {
      await widget.tasksController.loadSubtasks(
        widget.task.id,
        workspaceId: widget.task.summary.workspaceId,
      );
    } catch (_) {
      // Subtasks remain empty if endpoint is unavailable in test stub.
    }
    try {
      await widget.tasksController.loadTaskScheduleAndReminders(widget.task.id);
    } catch (_) {
      // Schedule stays optional if unconfigured.
    }
    try {
      await widget.tasksController.loadAttachments(widget.task.id);
    } catch (_) {
      // Attachments remain empty if unavailable.
    }
  }

  static String _guessContentType(String filename, String? mimeType) {
    final String? clean = mimeType?.trim();
    if (clean != null && clean.isNotEmpty) {
      return clean;
    }
    final String lower = filename.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.txt') || lower.endsWith('.md')) return 'text/plain';
    if (lower.endsWith('.json')) return 'application/json';
    if (lower.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lower.endsWith('.zip')) return 'application/zip';
    return 'application/octet-stream';
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _pickAndUploadAttachment() async {
    if (widget.tasksController.isUploadingAttachment) {
      return;
    }
    try {
      final ({String filename, Uint8List bytes, String contentType})? picked;
      if (widget.onPickAttachmentOverride != null) {
        picked = await widget.onPickAttachmentOverride!();
      } else {
        final fs.XFile? file = await fs.openFile();
        if (file == null) {
          return;
        }
        final Uint8List bytes = await file.readAsBytes();
        picked = (
          filename: file.name.trim().isEmpty ? 'attachment.bin' : file.name,
          bytes: bytes,
          contentType: _guessContentType(file.name, file.mimeType),
        );
      }
      if (picked == null || !mounted) {
        return;
      }
      if (picked.bytes.isEmpty) {
        setState(() {
          _feedback = 'Selected file is empty.';
          _feedbackIsError = true;
        });
        return;
      }
      final Attachment uploaded = await widget.tasksController.uploadAttachment(
        taskId: widget.task.id,
        filename: picked.filename,
        bytes: picked.bytes,
        contentType: picked.contentType,
      );
      if (mounted) {
        setState(() {
          _feedback = 'Attached "${uploaded.filename}".';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _feedback = 'Could not attach file. Please try again.';
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _confirmDeleteAttachment(Attachment attachment) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Remove attachment?'),
          content: Text('Remove "${attachment.filename}" from this task?'),
          actions: <Widget>[
            AsodyaButton(
              label: 'Cancel',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            AsodyaButton(
              label: 'Remove',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.danger,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.tasksController.deleteAttachment(
        widget.task.id,
        attachment.id,
      );
      if (mounted) {
        setState(() {
          _feedback = 'Removed "${attachment.filename}".';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dueDateController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  Future<void> _onWorkspaceChanged(String nextWorkspaceId) async {
    if (nextWorkspaceId == _workspaceId) {
      return;
    }
    setState(() {
      _workspaceId = nextWorkspaceId;
      _projectId = null;
      _listId = null;
      _parentTaskId = null;
      _parentTaskTitle = null;
    });
    if (widget.workspacesController != null) {
      await widget.workspacesController!.ensureWorkspaceLoaded(nextWorkspaceId);
    }
  }

  Future<void> _pickParentTask() async {
    final ParentTaskPickerResult? result = await showParentTaskPicker(
      context,
      tasksController: widget.tasksController,
      workspacesController: widget.workspacesController,
      initialWorkspaceId: _workspaceId,
      selectedParentId: _parentTaskId,
      excludeTaskId: widget.task.id,
      title: 'Select Parent Task',
    );
    if (result == null || !mounted) {
      return;
    }
    if (result.cleared) {
      setState(() {
        _parentTaskId = null;
        _parentTaskTitle = null;
      });
      return;
    }
    final ParentTaskSelection? picked = result.selection;
    if (picked == null) {
      return;
    }
    final bool workspaceSwitched = picked.workspaceId.isNotEmpty &&
        picked.workspaceId != _workspaceId;
    setState(() {
      _parentTaskId = picked.taskId;
      _parentTaskTitle = picked.title;
      if (workspaceSwitched) {
        _workspaceId = picked.workspaceId;
        _projectId = picked.projectId;
        _listId = picked.listId;
      }
    });
    if (workspaceSwitched && widget.workspacesController != null) {
      await widget.workspacesController!
          .ensureWorkspaceLoaded(picked.workspaceId);
    }
  }

  Future<void> _saveTask() async {
    final String title = _titleController.text.trim();
    if (title.isEmpty) {
      return;
    }
    setState(() {
      _saving = true;
      _feedback = null;
      _feedbackIsError = false;
    });
    try {
      final String dueRaw = _dueDateController.text.trim();
      final String descRaw = _descriptionController.text.trim();
      final String? hKey = _horizon == null
          ? null
          : RecurrenceEngine.horizonKeyFor(_horizon!, DateTime.now().toUtc());
      final bool wsChanged = _workspaceId != widget.task.summary.workspaceId;
      final bool projectChanged =
          wsChanged || _projectId != widget.task.summary.projectId;
      final bool listChanged =
          wsChanged || _listId != widget.task.summary.listId;
      final bool parentChanged =
          wsChanged || _parentTaskId != widget.task.summary.parentTaskId;

      await widget.tasksController.updateTask(
        widget.task.id,
        UpdateTaskRequest(
          workspaceId: wsChanged ? _workspaceId : null,
          title: title,
          projectId: !projectChanged
              ? const PatchValue<String>.absent()
              : (_projectId == null
                  ? const PatchValue<String>.clear()
                  : PatchValue<String>.value(_projectId!)),
          listId: !listChanged
              ? const PatchValue<String>.absent()
              : (_listId == null
                  ? const PatchValue<String>.clear()
                  : PatchValue<String>.value(_listId!)),
          parentTaskId: !parentChanged
              ? const PatchValue<String>.absent()
              : (_parentTaskId == null
                  ? const PatchValue<String>.clear()
                  : PatchValue<String>.value(_parentTaskId!)),
          status: _status,
          priority: _priority,
          isImportant: _isImportant,
          horizon: _horizon == null
              ? const PatchValue<TaskHorizon>.clear()
              : PatchValue<TaskHorizon>.value(_horizon!),
          horizonKey: hKey == null
              ? const PatchValue<String>.clear()
              : PatchValue<String>.value(hKey),
          dueDate: dueRaw.isEmpty
              ? const PatchValue<String>.clear()
              : PatchValue<String>.value(dueRaw),
          description: descRaw.isEmpty
              ? const PatchValue<String>.clear()
              : PatchValue<String>.value(descRaw),
          revision: widget.tasksController.selectedTask?.id == widget.task.id
              ? widget.tasksController.selectedTask!.revision
              : widget.task.revision,
        ),
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _revisionConflict = false;
          _feedback = 'Saved task changes.';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        final bool isConflict =
            e.statusCode == 409 || e.code == 'revision_conflict';
        setState(() {
          _saving = false;
          _revisionConflict = isConflict;
          _feedback = isConflict
              ? 'This task changed in another session. Sync the latest version to keep your unsaved edits and save.'
              : e.text;
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _syncLatestRevisionKeepingEdits() async {
    if (_syncingLatestRevision) return;
    setState(() {
      _syncingLatestRevision = true;
    });
    try {
      await widget.tasksController.selectTask(widget.task.id);
      if (mounted) {
        setState(() {
          _syncingLatestRevision = false;
          _revisionConflict = false;
          _feedback =
              'Synced latest revision. Your unsaved edits were kept. Press Save to apply.';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _syncingLatestRevision = false;
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _setTaskRole(String? roleId) async {
    final PlanningController? planning = widget.planningController;
    if (planning == null || _updatingLinks) return;
    setState(() {
      _updatingLinks = true;
      _feedback = null;
      _feedbackIsError = false;
    });
    try {
      if (roleId == null || roleId.isEmpty) {
        await planning.unbindRole(
          targetType: RoleTargetType.task,
          targetId: widget.task.id,
        );
        if (mounted) {
          setState(() {
            _feedback = 'Removed direct role from task.';
            _feedbackIsError = false;
          });
        }
      } else {
        await planning.bindRole(
          targetType: RoleTargetType.task,
          targetId: widget.task.id,
          userRoleId: roleId,
        );
        if (mounted) {
          setState(() {
            _feedback = 'Linked Life Role to task.';
            _feedbackIsError = false;
          });
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _updatingLinks = false);
      }
    }
  }

  Future<void> _createAndBindRole() async {
    final PlanningController? planning = widget.planningController;
    if (planning == null) return;
    String rawName = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('New Life Role'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: TextFormField(
            decoration: const InputDecoration(
              labelText: 'Role name (e.g. Engineer, Student, Health)',
            ),
            autofocus: true,
            onChanged: (String v) => rawName = v,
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
            label: 'Create & Bind',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String clean = rawName.trim();
    if (ok == true && clean.isNotEmpty) {
      final UserRole created = await planning.createRole(name: clean);
      await _setTaskRole(created.id);
    }
  }

  Future<void> _toggleGoalLink(GoalSummary goal, bool currentlyLinked) async {
    final PlanningController? planning = widget.planningController;
    if (planning == null || _updatingLinks) return;
    setState(() {
      _updatingLinks = true;
      _feedback = null;
      _feedbackIsError = false;
    });
    try {
      if (currentlyLinked) {
        await planning.unlinkGoalTarget(
          goalId: goal.id,
          targetType: GoalTargetType.task,
          targetId: widget.task.id,
        );
        if (mounted) {
          setState(() {
            _feedback = 'Unlinked from "${goal.title}".';
            _feedbackIsError = false;
          });
        }
      } else {
        await planning.linkGoalTarget(
          goalId: goal.id,
          targetType: GoalTargetType.task,
          targetId: widget.task.id,
        );
        if (mounted) {
          setState(() {
            _feedback = 'Linked to "${goal.title}".';
            _feedbackIsError = false;
          });
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _updatingLinks = false);
      }
    }
  }

  Future<void> _addSubtask({TaskSummary? underParent}) async {
    final String parentId = underParent?.id ?? widget.task.id;
    String title;
    if (underParent == null) {
      title = _subtaskController.text.trim();
      if (title.isEmpty) {
        return;
      }
    } else {
      String raw = '';
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text('Add subtask under "${underParent.title}"'),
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
      title = raw.trim();
      if (ok != true || title.isEmpty || !mounted) {
        return;
      }
    }
    await widget.tasksController.createTask(
      underParent?.workspaceId ?? widget.task.summary.workspaceId,
      CreateTaskRequest(
        title: title,
        parentTaskId: parentId,
        listId: underParent?.listId ?? widget.task.summary.listId,
        projectId: underParent?.projectId ?? widget.task.summary.projectId,
      ),
    );
    if (mounted) {
      if (underParent == null) {
        _subtaskController.clear();
      } else {
        setState(() => _expandedSubtasks.add(underParent.id));
        await widget.tasksController.loadSubtasks(
          underParent.id,
          workspaceId: underParent.workspaceId,
        );
      }
    }
  }

  Future<void> _toggleExpandSubtask(TaskSummary sub) async {
    if (_expandedSubtasks.contains(sub.id)) {
      setState(() => _expandedSubtasks.remove(sub.id));
      return;
    }
    setState(() => _expandedSubtasks.add(sub.id));
    try {
      await widget.tasksController.loadSubtasks(
        sub.id,
        workspaceId: sub.workspaceId,
      );
    } catch (_) {
      // Nested subtasks remain empty if unavailable.
    }
  }

  Future<void> _confirmDeleteSubtask(TaskSummary sub) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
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
              key: ValueKey<String>('task_inspector_confirm_delete_${sub.id}'),
              label: 'Delete',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.danger,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await widget.tasksController.deleteTask(sub.id);
      if (mounted) {
        setState(() {
          _expandedSubtasks.remove(sub.id);
          _feedback = 'Deleted subtask "${sub.title}".';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    }
  }

  List<Widget> _buildSubtaskTreeNodes(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    List<TaskSummary> items,
    int depth,
  ) {
    final List<Widget> widgets = <Widget>[];
    for (final TaskSummary sub in items) {
      final bool isExpanded = _expandedSubtasks.contains(sub.id);
      final List<TaskSummary> nested =
          widget.tasksController.subtasksFor(sub.id);
      widgets.add(
        Padding(
          padding: EdgeInsets.only(left: depth * 18.0, bottom: 2),
          child: Container(
            key: ValueKey<String>('task_inspector_subtask_row_${sub.id}'),
            decoration: BoxDecoration(
              color: depth > 0
                  ? tokens.surfaceL2.withValues(alpha: 0.45)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: depth > 0
                  ? Border(
                      left: BorderSide(
                        color: tokens.border,
                        width: 2,
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: <Widget>[
                IconButton(
                  key: ValueKey<String>('task_inspector_expand_sub_${sub.id}'),
                  tooltip: isExpanded ? 'Collapse subtasks' : 'Expand subtasks',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 26, minHeight: 28),
                  onPressed: () => _toggleExpandSubtask(sub),
                  icon: Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_down
                        : Icons.keyboard_arrow_right,
                    size: 16,
                    color: tokens.inkMuted,
                  ),
                ),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Checkbox(
                    value: sub.isCompleted,
                    visualDensity: VisualDensity.compact,
                    onChanged: (_) =>
                        widget.tasksController.toggleTaskCompleted(sub),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: widget.onInspectTask == null
                        ? null
                        : () => widget.onInspectTask!(sub),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 2,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              sub.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                decoration: sub.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          if (nested.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 4),
                            AsodyaBadge(
                              label: '${nested.length}',
                              tone: AsodyaBadgeTone.neutral,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey<String>(
                    'task_inspector_add_nested_subtask_${sub.id}',
                  ),
                  tooltip: 'Add nested subtask',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () => _addSubtask(underParent: sub),
                  icon: AsodyaIcon(
                    AsodyaIcons.add,
                    size: 14,
                    color: tokens.inkMuted,
                  ),
                ),
                IconButton(
                  key: ValueKey<String>(
                    'task_inspector_delete_subtask_${sub.id}',
                  ),
                  tooltip: 'Delete subtask',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () => _confirmDeleteSubtask(sub),
                  icon: AsodyaIcon(
                    AsodyaIcons.delete,
                    size: 14,
                    color: tokens.semantic.danger.restInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (isExpanded && depth < 5) {
        if (nested.isEmpty) {
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                left: (depth + 1) * 18.0 + 30,
                bottom: 4,
              ),
              child: Text(
                'No nested subtasks yet.',
                style: textTheme.labelSmall?.copyWith(color: tokens.inkMuted),
              ),
            ),
          );
        } else {
          widgets.addAll(
            _buildSubtaskTreeNodes(
              context,
              tokens,
              textTheme,
              nested,
              depth + 1,
            ),
          );
        }
      }
    }
    return widgets;
  }

  Future<void> _openRecurrenceBuilder() async {
    final ScheduleSpec initial =
        widget.tasksController.selectedSchedule?.schedule ??
            const ScheduleSpec.none();
    final ScheduleSpec? updated = await showRecurrenceBuilderSheet(
      context,
      initialSpec: initial,
    );
    if (updated != null && mounted) {
      await widget.tasksController.saveTaskSchedule(widget.task.id, updated);
      if (mounted) {
        setState(() {
          _feedback = 'Schedule updated.';
          _feedbackIsError = false;
        });
      }
    }
  }

  Future<void> _addReminder() async {
    final DateTime remindAt = DateTime.now().toUtc().add(
          const Duration(hours: 1),
        );
    await widget.tasksController.createTaskReminder(
      taskId: widget.task.id,
      remindAt: remindAt.toIso8601String(),
      kind: ReminderKind.notification,
    );
    if (mounted) {
      setState(() {
        _feedback = 'Reminder scheduled for 1 hour from now.';
        _feedbackIsError = false;
      });
    }
  }

  Future<void> _togglePromote() async {
    final TaskKind target = widget.task.summary.taskKind == TaskKind.todo
        ? TaskKind.workItem
        : TaskKind.todo;
    await widget.tasksController.promoteTask(
      widget.task.id,
      workspaceId: widget.task.summary.workspaceId,
      request: PromoteTaskRequest(targetKind: target),
    );
    if (mounted) {
      setState(() {
        _feedback = target == TaskKind.workItem
            ? 'Promoted to structured Work Item.'
            : 'Switched back to simple To-Do.';
        _feedbackIsError = false;
      });
    }
  }

  Future<void> _confirmDelete() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete task?'),
          content: Text(
            'Delete "${widget.task.summary.title}" permanently from this workspace?',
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
        );
      },
    );
    if (confirmed == true && mounted) {
      await widget.tasksController.deleteTask(widget.task.id);
      widget.onClose();
    }
  }

  Widget _buildPrimaryContentColumn(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    List<TaskSummary> subtasks,
  ) {
    final String? parentId = widget.task.summary.parentTaskId;
    final TaskSummary? parentTask = parentId == null || parentId.isEmpty
        ? null
        : widget.tasksController.allLoadedTasks
            .where((TaskSummary t) => t.id == parentId)
            .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (parentTask != null && widget.onInspectTask != null) ...<Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: AsodyaButton(
              key: ValueKey<String>('task_inspector_parent_back_${parentTask.id}'),
              label: 'Parent: ${parentTask.title}',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.ghost,
              leading: const Icon(Icons.subdirectory_arrow_left, size: 14),
              onPressed: () => widget.onInspectTask!(parentTask),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
        ],
        TextField(
          controller: _titleController,
          style: widget.expanded ? textTheme.headlineSmall : null,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        const SizedBox(height: AsodyaSpacing.md),
        TextField(
          controller: _descriptionController,
          minLines: widget.expanded ? 6 : 2,
          maxLines: widget.expanded ? 14 : 5,
          decoration: const InputDecoration(labelText: 'Description'),
        ),
        const SizedBox(height: AsodyaSpacing.md),
        Wrap(
          spacing: AsodyaSpacing.sm,
          runSpacing: AsodyaSpacing.sm,
          children: <Widget>[
            AsodyaButton(
              key: TaskDetailInspector.saveButtonKey,
              label: 'Save Changes',
              size: AsodyaButtonSize.small,
              loading: _saving,
              leading: const AsodyaIcon(AsodyaIcons.save, size: 14),
              onPressed: _saveTask,
            ),
            AsodyaButton(
              key: TaskDetailInspector.promoteButtonKey,
              label: widget.task.summary.taskKind == TaskKind.todo
                  ? 'Promote to Work Item'
                  : 'Switch to To-Do',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              onPressed: _togglePromote,
            ),
          ],
        ),
        if (_feedback != null) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaBadge(
                label: _feedback!,
                tone: _feedbackIsError
                    ? AsodyaBadgeTone.danger
                    : AsodyaBadgeTone.success,
                accentEdge: _feedbackIsError ? AsodyaAccentEdge.left : null,
              ),
              if (_revisionConflict)
                AsodyaButton(
                  key: TaskDetailInspector.rebaseConflictButtonKey,
                  label: 'Sync latest & keep my edits',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.secondary,
                  loading: _syncingLatestRevision,
                  onPressed: _syncingLatestRevision
                      ? null
                      : _syncLatestRevisionKeepingEdits,
                ),
            ],
          ),
        ],
        const SizedBox(height: AsodyaSpacing.lg),
        Divider(height: 1, color: tokens.border),
        const SizedBox(height: AsodyaSpacing.md),

        // Subtasks section.
        Text(
          'Subtasks (${subtasks.length})',
          style: textTheme.titleSmall?.copyWith(
            color: tokens.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: TaskDetailInspector.subtaskInputKey,
                controller: _subtaskController,
                decoration: const InputDecoration(
                  hintText: 'Add a subtask...',
                  isDense: true,
                ),
                onSubmitted: (_) => _addSubtask(),
              ),
            ),
            const SizedBox(width: AsodyaSpacing.xs),
            AsodyaButton(
              key: TaskDetailInspector.addSubtaskButtonKey,
              label: 'Add',
              size: AsodyaButtonSize.small,
              onPressed: _addSubtask,
            ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        ..._buildSubtaskTreeNodes(context, tokens, textTheme, subtasks, 0),
      ],
    );
  }

  Widget _buildMetadataAndLinksColumn(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    TaskScheduleState? scheduleState,
    List<TaskReminder> reminders,
  ) {
    final WorkspacesController? wsCtrl = widget.workspacesController;
    final PlanningController? planCtrl = widget.planningController;

    final List<Workspace> workspaces =
        wsCtrl?.workspaces ?? const <Workspace>[];
    final List<Project> wsProjects =
        wsCtrl?.projectsFor(_workspaceId) ?? const <Project>[];
    final List<TaskList> wsLists =
        wsCtrl?.listsFor(_workspaceId) ?? const <TaskList>[];
    final List<TaskSummary> parentCandidates = widget.tasksController.tasks
        .where(
          (TaskSummary t) =>
              t.workspaceId == _workspaceId && t.id != widget.task.id,
        )
        .toList(growable: false);

    final String? validWorkspaceId =
        workspaces.any((Workspace w) => w.id == _workspaceId)
            ? _workspaceId
            : null;
    final String? validProjectId =
        _projectId != null && wsProjects.any((Project p) => p.id == _projectId)
            ? _projectId
            : null;
    final String? validListId =
        _listId != null && wsLists.any((TaskList l) => l.id == _listId)
            ? _listId
            : null;

    final UserRoleBinding? directRole = planCtrl?.directRoleBinding(
      RoleTargetType.task,
      widget.task.id,
    );
    final ({UserRole role, RoleTargetType source})? effectiveRole =
        planCtrl?.effectiveRoleForTask(widget.task.summary);
    final List<UserRole> roles = planCtrl?.roles ?? const <UserRole>[];
    final String? validDirectRoleId = directRole != null &&
            roles.any((UserRole r) => r.id == directRole.userRoleId)
        ? directRole.userRoleId
        : null;
    final List<GoalSummary> goals = planCtrl?.goals ?? const <GoalSummary>[];
    final Set<String> linkedGoalIds = planCtrl == null
        ? const <String>{}
        : planCtrl
            .goalsLinkedTo(GoalTargetType.task, widget.task.id)
            .map((GoalSummary g) => g.id)
            .toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Status, Priority, Horizon, Due Date, Important.
        DropdownButtonFormField<TaskStatus>(
          key: ValueKey<String>('status_${widget.task.id}_${_status.value}'),
          initialValue: _status,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Status'),
          items: TaskStatus.values
              .map(
                (TaskStatus s) => DropdownMenuItem<TaskStatus>(
                  value: s,
                  child: Text(taskStatusLabel(s)),
                ),
              )
              .toList(),
          onChanged: (TaskStatus? next) {
            if (next != null) {
              setState(() => _status = next);
            }
          },
        ),
        const SizedBox(height: AsodyaSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<int>(
                key: ValueKey<String>(
                  'priority_${widget.task.id}_${_priority.clamp(0, 4)}',
                ),
                initialValue: _priority.clamp(0, 4),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: <int>[0, 1, 2, 3, 4]
                    .map(
                      (int p) => DropdownMenuItem<int>(
                        value: p,
                        child: Text(taskPriorityLabel(p)),
                      ),
                    )
                    .toList(),
                onChanged: (int? next) {
                  if (next != null) {
                    setState(() => _priority = next);
                  }
                },
              ),
            ),
            const SizedBox(width: AsodyaSpacing.sm),
            Expanded(
              child: DropdownButtonFormField<TaskHorizon?>(
                key: ValueKey<String>(
                  'horizon_${widget.task.id}_${_horizon?.value}',
                ),
                initialValue: _horizon,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Horizon'),
                items: <DropdownMenuItem<TaskHorizon?>>[
                  const DropdownMenuItem<TaskHorizon?>(
                    value: null,
                    child: Text('None'),
                  ),
                  for (final TaskHorizon h in TaskHorizon.values)
                    DropdownMenuItem<TaskHorizon?>(
                      value: h,
                      child: Text(taskHorizonLabel(h)),
                    ),
                ],
                onChanged: (TaskHorizon? next) =>
                    setState(() => _horizon = next),
              ),
            ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.md),
        TextField(
          controller: _dueDateController,
          decoration: const InputDecoration(
            labelText: 'Due date (YYYY-MM-DD)',
            hintText: '2027-01-20',
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xs),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Important'),
          value: _isImportant,
          onChanged: (bool value) => setState(() => _isImportant = value),
        ),

        // Workspace, Project, List, and Parent Task organization.
        if (wsCtrl != null) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.md),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Organization',
            style: textTheme.titleSmall?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          if (workspaces.isNotEmpty) ...<Widget>[
            KeyedSubtree(
              key: TaskDetailInspector.workspaceDropdownKey,
              child: DropdownButtonFormField<String>(
                key: ValueKey<String>(
                  'ws_${widget.task.id}_$validWorkspaceId',
                ),
                initialValue: validWorkspaceId,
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
                onChanged: (String? next) {
                  if (next != null) {
                    _onWorkspaceChanged(next);
                  }
                },
              ),
            ),
            const SizedBox(height: AsodyaSpacing.sm),
          ],
          Row(
            children: <Widget>[
              Expanded(
                child: KeyedSubtree(
                  key: TaskDetailInspector.projectDropdownKey,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey<String>(
                      'proj_${widget.task.id}_${_workspaceId}_$validProjectId',
                    ),
                    initialValue: validProjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Project'),
                    items: <DropdownMenuItem<String?>>[
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None'),
                      ),
                      for (final Project p in wsProjects)
                        DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (String? next) =>
                        setState(() => _projectId = next),
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: KeyedSubtree(
                  key: TaskDetailInspector.listDropdownKey,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey<String>(
                      'list_${widget.task.id}_${_workspaceId}_$validListId',
                    ),
                    initialValue: validListId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'List'),
                    items: <DropdownMenuItem<String?>>[
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None'),
                      ),
                      for (final TaskList l in wsLists)
                        DropdownMenuItem<String?>(
                          value: l.id,
                          child: Text(
                            l.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (String? next) => setState(() => _listId = next),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Builder(
            builder: (BuildContext context) {
              final TaskSummary? loadedParent = _parentTaskId == null
                  ? null
                  : parentCandidates
                      .where((TaskSummary t) => t.id == _parentTaskId)
                      .firstOrNull;
              final String parentLabel = _parentTaskId == null
                  ? 'None (top-level task)'
                  : (loadedParent?.title ??
                      (_parentTaskTitle?.trim().isNotEmpty == true
                          ? _parentTaskTitle!.trim()
                          : 'Parent task selected'));
              return KeyedSubtree(
                key: TaskDetailInspector.parentTaskDropdownKey,
                child: InkWell(
                  borderRadius: AsodyaRadius.controlBorder,
                  onTap: _pickParentTask,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Parent Task',
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (_parentTaskId != null)
                            IconButton(
                              tooltip: 'Clear parent task',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                _parentTaskId = null;
                                _parentTaskTitle = null;
                              }),
                              icon: AsodyaIcon(
                                AsodyaIcons.close,
                                size: 14,
                                color: tokens.inkMuted,
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AsodyaSpacing.sm,
                            ),
                            child: Icon(
                              Icons.search,
                              size: 16,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    child: Text(
                      parentLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: _parentTaskId == null
                            ? tokens.inkMuted
                            : tokens.inkPrimary,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],

        // Life Role and Linked Goals.
        if (planCtrl != null) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Life Role & Goals',
                  style: textTheme.titleSmall?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AsodyaButton(
                label: 'New Role',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                leading: const AsodyaIcon(AsodyaIcons.add, size: 12),
                onPressed: _updatingLinks ? null : _createAndBindRole,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          KeyedSubtree(
            key: TaskDetailInspector.roleDropdownKey,
            child: DropdownButtonFormField<String?>(
              key: ValueKey<String>(
                'role_${widget.task.id}_$validDirectRoleId',
              ),
              initialValue: validDirectRoleId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Life Role',
                helperText: validDirectRoleId == null && effectiveRole != null
                    ? 'Inherited from ${effectiveRole.source.value}: ${effectiveRole.role.name}'
                    : null,
              ),
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('None (or inherited)'),
                ),
                for (final UserRole r in roles)
                  DropdownMenuItem<String?>(
                    value: r.id,
                    child: Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _updatingLinks ? null : _setTaskRole,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Linked Goals',
            style: textTheme.labelMedium?.copyWith(
              color: tokens.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          if (goals.isEmpty)
            Text(
              'Create a goal in Goals & Roles to link tasks directly here.',
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            )
          else
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                for (final GoalSummary g in goals)
                  AsodyaBadge(
                    label: linkedGoalIds.contains(g.id)
                        ? '✓ ${g.title}'
                        : '+ ${g.title}',
                    tone: linkedGoalIds.contains(g.id)
                        ? AsodyaBadgeTone.success
                        : AsodyaBadgeTone.neutral,
                    onTap: _updatingLinks
                        ? null
                        : () => _toggleGoalLink(
                              g,
                              linkedGoalIds.contains(g.id),
                            ),
                  ),
              ],
            ),
        ],

        const SizedBox(height: AsodyaSpacing.lg),
        Divider(height: 1, color: tokens.border),
        const SizedBox(height: AsodyaSpacing.md),

        // Schedule and Recurrence section.
        Text(
          'Schedule and Recurrence',
          style: textTheme.titleSmall?.copyWith(
            color: tokens.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xs),
        Text(
          scheduleState == null
              ? 'No recurrence set'
              : describeScheduleSpec(scheduleState.schedule),
          style: textTheme.bodySmall?.copyWith(
            color: tokens.inkMuted,
          ),
        ),
        if (scheduleState?.nextDueAt != null) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.xs),
          AsodyaBadge(
            label: 'Next: ${formatShortIsoDate(scheduleState!.nextDueAt)}',
            tone: AsodyaBadgeTone.info,
          ),
        ],
        const SizedBox(height: AsodyaSpacing.sm),
        Wrap(
          spacing: AsodyaSpacing.xs,
          runSpacing: AsodyaSpacing.xs,
          children: <Widget>[
            AsodyaButton(
              key: TaskDetailInspector.openRecurrenceButtonKey,
              label: 'Configure Recurrence',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              leading: const AsodyaIcon(AsodyaIcons.calendar, size: 14),
              onPressed: _openRecurrenceBuilder,
            ),
            if (scheduleState != null &&
                scheduleState.schedule.mode != ScheduleMode.none)
              AsodyaButton(
                label: 'Complete Occurrence',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.limeConfirm,
                onPressed: () => widget.tasksController
                    .completeTaskOccurrence(widget.task.id),
              ),
            AsodyaButton(
              label: 'Add Reminder',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.ghost,
              leading: const AsodyaIcon(AsodyaIcons.bell, size: 14),
              onPressed: _addReminder,
            ),
          ],
        ),
        if (reminders.isNotEmpty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final TaskReminder rem in reminders)
                AsodyaBadge(
                  label: '${rem.kind.value}: ${formatShortIsoDate(rem.remindAt)}',
                  tone: AsodyaBadgeTone.neutral,
                ),
            ],
          ),
        ],

        const SizedBox(height: AsodyaSpacing.lg),
        Divider(height: 1, color: tokens.border),
        const SizedBox(height: AsodyaSpacing.md),

        // Attachments section.
        Builder(
          builder: (BuildContext context) {
            final List<Attachment> attachments =
                widget.tasksController.attachmentsFor(widget.task.id);
            final bool uploading =
                widget.tasksController.isUploadingAttachment;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AsodyaSpacing.sm,
                  runSpacing: AsodyaSpacing.xs,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Attachments',
                          style: textTheme.titleSmall?.copyWith(
                            color: tokens.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: AsodyaSpacing.xs),
                        AsodyaBadge(
                          label: '${attachments.length}',
                          tone: AsodyaBadgeTone.neutral,
                        ),
                      ],
                    ),
                    AsodyaButton(
                      key: TaskDetailInspector.attachFileButtonKey,
                      label: uploading ? 'Uploading...' : 'Attach File',
                      size: AsodyaButtonSize.small,
                      variant: AsodyaButtonVariant.secondary,
                      leading: const AsodyaIcon(AsodyaIcons.upload, size: 14),
                      onPressed: uploading ? null : _pickAndUploadAttachment,
                    ),
                  ],
                ),
                const SizedBox(height: AsodyaSpacing.sm),
                if (attachments.isEmpty)
                  Text(
                    'No files attached yet.',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  )
                else
                  Column(
                    children: <Widget>[
                      for (final Attachment att in attachments)
                        Container(
                          key: ValueKey<String>(
                            'task_inspector_attachment_${att.id}',
                          ),
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AsodyaSpacing.sm,
                            vertical: AsodyaSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.surfaceL2,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: tokens.border),
                          ),
                          child: Row(
                            children: <Widget>[
                              AsodyaIcon(
                                AsodyaIcons.document,
                                size: 16,
                                color: tokens.inkMuted,
                              ),
                              const SizedBox(width: AsodyaSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      att.filename,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: tokens.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${_formatBytes(att.sizeBytes)} · ${att.contentType}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: tokens.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: ValueKey<String>(
                                  'task_inspector_download_attachment_${att.id}',
                                ),
                                tooltip: 'Open or download',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                onPressed: widget.onOpenUri == null
                                    ? null
                                    : () => widget.onOpenUri!(
                                          widget.settings
                                              .attachmentDownloadUri(att.id),
                                        ),
                                icon: AsodyaIcon(
                                  AsodyaIcons.download,
                                  size: 14,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                              IconButton(
                                key: ValueKey<String>(
                                  'task_inspector_delete_attachment_${att.id}',
                                ),
                                tooltip: 'Remove attachment',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                onPressed: () => _confirmDeleteAttachment(att),
                                icon: AsodyaIcon(
                                  AsodyaIcons.delete,
                                  size: 14,
                                  color: tokens.semantic.danger.restInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),

        const SizedBox(height: AsodyaSpacing.lg),
        Divider(height: 1, color: tokens.border),
        const SizedBox(height: AsodyaSpacing.md),

        // Public Share section.
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Public Sharing',
                    style: textTheme.titleSmall?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    widget.task.summary.isPublic
                        ? 'Public link active'
                        : 'Private by default',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            AsodyaButton(
              key: TaskDetailInspector.openPublicShareButtonKey,
              label: 'Manage Share',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              leading: const AsodyaIcon(AsodyaIcons.share, size: 14),
              onPressed: () => showPublicShareSheet(
                context,
                task: widget.task.summary,
                workspaceAllowsPublicSharing:
                    widget.workspaceAllowsPublicSharing,
                settings: widget.settings,
                tasksController: widget.tasksController,
                onOpenPublicRoute: widget.onOpenPublicRoute,
              ),
            ),
          ],
        ),

        const SizedBox(height: AsodyaSpacing.xl),
        Align(
          alignment: Alignment.centerLeft,
          child: AsodyaButton(
            key: TaskDetailInspector.deleteButtonKey,
            label: 'Delete Task',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.danger,
            leading: const AsodyaIcon(AsodyaIcons.delete, size: 14),
            onPressed: _confirmDelete,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      key: TaskDetailInspector.inspectorKey,
      listenable: Listenable.merge(<Listenable>[
        widget.tasksController,
        if (widget.workspacesController != null) widget.workspacesController!,
        if (widget.planningController != null) widget.planningController!,
      ]),
      builder: (BuildContext context, Widget? _) {
        final List<TaskSummary> subtasks =
            widget.tasksController.subtasksFor(widget.task.id);
        final TaskScheduleState? scheduleState =
            widget.tasksController.selectedSchedule;
        final List<TaskReminder> reminders =
            widget.tasksController.selectedReminders;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AsodyaSpacing.lg,
                vertical: AsodyaSpacing.md,
              ),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: tokens.border)),
              ),
              child: Row(
                children: <Widget>[
                  AsodyaBadge(
                    label: widget.task.summary.taskKind == TaskKind.workItem
                        ? 'Work Item'
                        : 'Simple To-Do',
                    tone: AsodyaBadgeTone.info,
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  if (widget.task.summary.taskKey != null)
                    Text(
                      widget.task.summary.taskKey!,
                      style: AsodyaTypography.monoStyle(
                        fontSize: 12,
                        color: tokens.brandCyan,
                      ),
                    ),
                  const Spacer(),
                  if (widget.onToggleExpand != null)
                    IconButton(
                      key: TaskDetailInspector.expandButtonKey,
                      tooltip: widget.expanded
                          ? 'Return to split pane'
                          : 'Expand editor to full workspace',
                      onPressed: widget.onToggleExpand,
                      icon: Icon(
                        widget.expanded
                            ? Icons.close_fullscreen
                            : Icons.open_in_full,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Close inspector',
                    onPressed: widget.onClose,
                    icon: AsodyaIcon(
                      AsodyaIcons.close,
                      size: 16,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool useTwoColumns =
                      widget.expanded && constraints.maxWidth >= 820;
                  return SingleChildScrollView(
                    padding: EdgeInsets.all(
                      widget.expanded ? AsodyaSpacing.xl : AsodyaSpacing.lg,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: widget.expanded ? 1160 : double.infinity,
                        ),
                        child: useTwoColumns
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    flex: 3,
                                    child: _buildPrimaryContentColumn(
                                      context,
                                      tokens,
                                      textTheme,
                                      subtasks,
                                    ),
                                  ),
                                  const SizedBox(width: AsodyaSpacing.xl),
                                  Expanded(
                                    flex: 2,
                                    child: _buildMetadataAndLinksColumn(
                                      context,
                                      tokens,
                                      textTheme,
                                      scheduleState,
                                      reminders,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _buildPrimaryContentColumn(
                                    context,
                                    tokens,
                                    textTheme,
                                    subtasks,
                                  ),
                                  const SizedBox(height: AsodyaSpacing.lg),
                                  Divider(height: 1, color: tokens.border),
                                  const SizedBox(height: AsodyaSpacing.md),
                                  _buildMetadataAndLinksColumn(
                                    context,
                                    tokens,
                                    textTheme,
                                    scheduleState,
                                    reminders,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
