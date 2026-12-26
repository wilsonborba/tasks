/// Anonymous read-only view for `/public/tasks/:token` matching `tasks_api`
/// T2.25 minimal allowlist public sharing rules.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Displays one explicitly published task without authentication.
class TasksPublicShareView extends StatefulWidget {
  const TasksPublicShareView({
    super.key,
    required this.publicShareToken,
    required this.settings,
    required this.tasksController,
    required this.onReturnHome,
    required this.onSignIn,
  });

  final String publicShareToken;
  final AppSettings settings;
  final TasksController tasksController;
  final VoidCallback onReturnHome;
  final VoidCallback onSignIn;

  @override
  State<TasksPublicShareView> createState() => _TasksPublicShareViewState();
}

class _TasksPublicShareViewState extends State<TasksPublicShareView> {
  PublicTaskView? _task;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TasksPublicShareView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publicShareToken != widget.publicShareToken) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _task = null;
    });
    try {
      final PublicTaskView loaded =
          await widget.tasksController.loadPublicTask(widget.publicShareToken);
      if (mounted) {
        setState(() {
          _task = loaded;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.isNotFound
              ? 'This task is private or the public share link was revoked.'
              : error.text;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'This public task could not be loaded.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxxl),
        child: AsodyaEmptyState(
          state: AsodyaVisualState.loading,
          title: 'Loading shared task',
          body: 'Fetching minimal public task details.',
        ),
      );
    }

    final PublicTaskView? task = _task;
    if (task == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
        child: AsodyaEmptyState(
          state: AsodyaVisualState.security,
          title: 'Task is private or unavailable',
          body: _error ??
              'This task is not publicly shared. Sign in if you have access.',
          primaryActionLabel: 'Sign In',
          onPrimaryAction: widget.onSignIn,
          secondaryActionLabel: 'Back to Home',
          onSecondaryAction: widget.onReturnHome,
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: AsodyaCard(
          maxWidth: 680,
          accentEdge: AsodyaAccentEdge.left,
          accentColor: taskStatusAccentColor(task.status, tokens),
          padding: const EdgeInsets.all(AsodyaSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: AsodyaSpacing.sm,
                runSpacing: AsodyaSpacing.sm,
                children: <Widget>[
                  const AsodyaBadge(
                    label: 'Public Shared Task',
                    tone: AsodyaBadgeTone.info,
                    leading: AsodyaIcon(AsodyaIcons.globe, size: 12),
                  ),
                  AsodyaBadge(
                    label: taskStatusLabel(task.status),
                    tone: taskStatusTone(task.status),
                  ),
                  if (task.workflowFlagName != null)
                    AsodyaBadge(
                      label: task.workflowFlagName!,
                      tone: AsodyaBadgeTone.neutral,
                    ),
                  if (task.priority != null && task.priority! > 0)
                    AsodyaBadge(
                      label: taskPriorityLabel(task.priority!),
                      tone: taskPriorityTone(task.priority!),
                    ),
                  if (task.dueDate != null)
                    AsodyaBadge(
                      label: 'Due ${formatShortIsoDate(task.dueDate)}',
                      tone: AsodyaBadgeTone.neutral,
                      leading: const AsodyaIcon(AsodyaIcons.calendar, size: 12),
                    ),
                ],
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              Text(
                task.title,
                style: textTheme.headlineSmall?.copyWith(
                  color: tokens.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AsodyaSpacing.xs),
              Text(
                'Updated ${formatShortIsoDate(task.updatedAt)}',
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
              if (task.tags != null && task.tags!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.md),
                Wrap(
                  spacing: AsodyaSpacing.xs,
                  runSpacing: AsodyaSpacing.xs,
                  children: <Widget>[
                    for (final String tag in task.tags!)
                      AsodyaBadge(
                        label: tag,
                        tone: AsodyaBadgeTone.neutral,
                        leading: const AsodyaIcon(AsodyaIcons.tag, size: 11),
                      ),
                  ],
                ),
              ],
              if (task.description != null &&
                  task.description!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.lg),
                Divider(height: 1, color: tokens.border),
                const SizedBox(height: AsodyaSpacing.md),
                Text(
                  task.description!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: tokens.inkPrimary,
                    height: 1.5,
                  ),
                ),
              ],
              if (task.subtasks != null && task.subtasks!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.lg),
                Divider(height: 1, color: tokens.border),
                const SizedBox(height: AsodyaSpacing.md),
                Text(
                  'Subtasks',
                  style: textTheme.titleSmall?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AsodyaSpacing.sm),
                for (final PublicSubtaskView sub in task.subtasks!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AsodyaSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        AsodyaIcon(
                          sub.isCompleted
                              ? AsodyaIcons.checkCircle
                              : AsodyaIcons.checkBox,
                          size: 16,
                          color: sub.isCompleted
                              ? tokens.brandGreen
                              : tokens.inkMuted,
                        ),
                        const SizedBox(width: AsodyaSpacing.sm),
                        Expanded(
                          child: Text(
                            sub.title,
                            style: textTheme.bodyMedium?.copyWith(
                              color: sub.isCompleted
                                  ? tokens.inkMuted
                                  : tokens.inkPrimary,
                              decoration: sub.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: AsodyaSpacing.lg),
              CommandCopyBox(
                label: 'Public share URL',
                value: widget.settings
                    .publicTaskShareUri(task.publicShareId)
                    .toString(),
                copyMessage: 'Share link copied.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
