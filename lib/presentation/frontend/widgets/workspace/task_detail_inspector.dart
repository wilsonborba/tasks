/// Adaptive Task Detail Inspector for Desktop secondary pane and Mobile/Tablet
/// modal sheets.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/schedule_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../handlers/tasks_ui_formatters.dart';
import 'public_share_sheet.dart';
import 'recurrence_builder_sheet.dart';

/// Displays full task metadata, subtasks checklist, schedule/recurrence,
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
  });

  static const Key inspectorKey = ValueKey<String>('task_detail_inspector');
  static const Key subtaskInputKey =
      ValueKey<String>('task_inspector_subtask_input');
  static const Key addSubtaskButtonKey =
      ValueKey<String>('task_inspector_add_subtask');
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
  final bool workspaceAllowsPublicSharing;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenPublicRoute;

  @override
  State<TaskDetailInspector> createState() => _TaskDetailInspectorState();
}

class _TaskDetailInspectorState extends State<TaskDetailInspector> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _dueDateController;
  late TextEditingController _subtaskController;
  late TaskStatus _status;
  late int _priority;
  late bool _isImportant;
  TaskHorizon? _horizon;
  bool _saving = false;
  String? _feedback;
  bool _feedbackIsError = false;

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
    if (oldWidget.task.id != widget.task.id ||
        oldWidget.task.revision != widget.task.revision) {
      _syncFromTask(widget.task);
      if (oldWidget.task.id != widget.task.id) {
        _loadAuxData();
      }
    }
  }

  void _syncFromTask(TaskDetail detail) {
    _titleController.text = detail.summary.title;
    _descriptionController.text = detail.description ?? '';
    _dueDateController.text = formatShortIsoDate(detail.summary.dueDate);
    _subtaskController.clear();
    _status = detail.summary.status;
    _priority = detail.summary.priority;
    _isImportant = detail.summary.isImportant;
    _horizon = detail.summary.horizon;
  }

  Future<void> _loadAuxData() async {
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
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dueDateController.dispose();
    _subtaskController.dispose();
    super.dispose();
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

      await widget.tasksController.updateTask(
        widget.task.id,
        UpdateTaskRequest(
          title: title,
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
          revision: widget.task.revision,
        ),
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = 'Saved task changes.';
          _feedbackIsError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _feedback = e.text;
          _feedbackIsError = true;
        });
      }
    }
  }

  Future<void> _addSubtask() async {
    final String title = _subtaskController.text.trim();
    if (title.isEmpty) {
      return;
    }
    await widget.tasksController.createTask(
      widget.task.summary.workspaceId,
      CreateTaskRequest(
        title: title,
        parentTaskId: widget.task.id,
        listId: widget.task.summary.listId,
        projectId: widget.task.summary.projectId,
      ),
    );
    if (mounted) {
      _subtaskController.clear();
    }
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

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      key: TaskDetailInspector.inspectorKey,
      listenable: widget.tasksController,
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AsodyaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    TextField(
                      controller: _descriptionController,
                      minLines: 2,
                      maxLines: 5,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    DropdownButtonFormField<TaskStatus>(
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
                            initialValue: _priority.clamp(0, 4),
                            isExpanded: true,
                            decoration:
                                const InputDecoration(labelText: 'Priority'),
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
                            initialValue: _horizon,
                            isExpanded: true,
                            decoration:
                                const InputDecoration(labelText: 'Horizon'),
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
                    const SizedBox(height: AsodyaSpacing.sm),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Important'),
                      value: _isImportant,
                      onChanged: (bool value) =>
                          setState(() => _isImportant = value),
                    ),
                    const SizedBox(height: AsodyaSpacing.sm),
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
                      AsodyaBadge(
                        label: _feedback!,
                        tone: _feedbackIsError
                            ? AsodyaBadgeTone.danger
                            : AsodyaBadgeTone.success,
                        accentEdge: _feedbackIsError
                            ? AsodyaAccentEdge.left
                            : null,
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
                    for (final TaskSummary sub in subtasks)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: sub.isCompleted,
                        title: Text(
                          sub.title,
                          style: textTheme.bodyMedium?.copyWith(
                            decoration: sub.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        onChanged: (_) =>
                            widget.tasksController.toggleTaskCompleted(sub),
                      ),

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
                        label:
                            'Next: ${formatShortIsoDate(scheduleState!.nextDueAt)}',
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
                          leading:
                              const AsodyaIcon(AsodyaIcons.calendar, size: 14),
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
                              label:
                                  '${rem.kind.value}: ${formatShortIsoDate(rem.remindAt)}',
                              tone: AsodyaBadgeTone.neutral,
                            ),
                        ],
                      ),
                    ],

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
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
