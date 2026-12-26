/// Safe opt-in Public Share Controls with explicit preview, warning banner,
/// confirmation gate, copyable share URL, and instant revocation (T2.25).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Opens [PublicShareSheet] inside a bounded modal dialog.
Future<void> showPublicShareSheet(
  BuildContext context, {
  required TaskSummary task,
  required bool workspaceAllowsPublicSharing,
  required AppSettings settings,
  required TasksController tasksController,
  required ValueChanged<String> onOpenPublicRoute,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(AsodyaSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AsodyaSpacing.formMaxWidth,
            maxHeight: 680,
          ),
          child: PublicShareSheet(
            task: task,
            workspaceAllowsPublicSharing: workspaceAllowsPublicSharing,
            settings: settings,
            tasksController: tasksController,
            onOpenPublicRoute: (String route) {
              Navigator.of(dialogContext).pop();
              onOpenPublicRoute(route);
            },
          ),
        ),
      );
    },
  );
}

/// Interactive public visibility preview and publish/revoke controller.
class PublicShareSheet extends StatefulWidget {
  const PublicShareSheet({
    super.key,
    required this.task,
    required this.workspaceAllowsPublicSharing,
    required this.settings,
    required this.tasksController,
    required this.onOpenPublicRoute,
  });

  static const Key includeDescriptionKey =
      ValueKey<String>('public_share_include_description');
  static const Key includeSubtasksKey =
      ValueKey<String>('public_share_include_subtasks');
  static const Key previewButtonKey =
      ValueKey<String>('public_share_preview_button');
  static const Key confirmCheckboxKey =
      ValueKey<String>('public_share_confirm_checkbox');
  static const Key publishButtonKey =
      ValueKey<String>('public_share_publish_button');
  static const Key revokeButtonKey =
      ValueKey<String>('public_share_revoke_button');

  final TaskSummary task;
  final bool workspaceAllowsPublicSharing;
  final AppSettings settings;
  final TasksController tasksController;
  final ValueChanged<String> onOpenPublicRoute;

  @override
  State<PublicShareSheet> createState() => _PublicShareSheetState();
}

class _PublicShareSheetState extends State<PublicShareSheet> {
  bool _includeDescription = false;
  bool _includeSubtasks = false;
  bool _confirmed = false;
  bool _busy = false;
  PublicTaskView? _preview;
  TaskVisibilityState? _visibilityState;
  String? _error;

  @override
  void initState() {
    super.initState();
    final TaskVisibilityState? last =
        widget.tasksController.lastVisibilityState;
    if (last != null && last.taskId == widget.task.id) {
      _visibilityState = last;
      _includeDescription = last.publicIncludeDescription;
      _includeSubtasks = last.publicIncludeSubtasks;
      _preview = last.publicView;
    }
  }

  bool get _isCurrentlyPublic =>
      _visibilityState?.isPublic ?? widget.task.isPublic;

  Future<void> _loadPreview() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final PublicTaskView view =
          await widget.tasksController.previewPublicTask(
        widget.task.id,
        includeDescription: _includeDescription,
        includeSubtasks: _includeSubtasks,
      );
      if (mounted) {
        setState(() {
          _preview = view;
          _busy = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.text;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not load public preview.';
          _busy = false;
        });
      }
    }
  }

  Future<void> _publish() async {
    if (!_confirmed || !widget.workspaceAllowsPublicSharing) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final TaskVisibilityState updated =
          await widget.tasksController.publishTaskPublicly(
        widget.task.id,
        includeDescription: _includeDescription,
        includeSubtasks: _includeSubtasks,
      );
      if (mounted) {
        setState(() {
          _visibilityState = updated;
          _preview = updated.publicView ?? _preview;
          _busy = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.text;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not publish task.';
          _busy = false;
        });
      }
    }
  }

  Future<void> _revoke() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final TaskVisibilityState updated =
          await widget.tasksController.revokePublicTask(widget.task.id);
      if (mounted) {
        setState(() {
          _visibilityState = updated;
          _confirmed = false;
          _busy = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.text;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not revoke public sharing.';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? shareId = _visibilityState?.publicShareId;
    final bool canPublish =
        widget.workspaceAllowsPublicSharing && _confirmed && !_busy;

    return AsodyaCard(
      maxWidth: AsodyaSpacing.formMaxWidth,
      accentEdge: AsodyaAccentEdge.top,
      accentColor: _isCurrentlyPublic
          ? tokens.semantic.warning.accent
          : tokens.brandCyan,
      borderRadius: AsodyaRadius.modal,
      padding: const EdgeInsets.all(AsodyaSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaIcon(
                _isCurrentlyPublic ? AsodyaIcons.globe : AsodyaIcons.lock,
                size: 20,
                color: _isCurrentlyPublic
                    ? tokens.semantic.warning.accent
                    : tokens.brandCyan,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  'Public Share Controls',
                  style: textTheme.titleLarge?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: AsodyaIcon(
                  AsodyaIcons.close,
                  size: 16,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Explicit semantic Warning banner (orange restricted to semantic warning).
                  Container(
                    padding: const EdgeInsets.all(AsodyaSpacing.md),
                    decoration: BoxDecoration(
                      color: tokens.semantic.warning.restFill,
                      borderRadius: AsodyaRadius.forAccentEdge(
                        AsodyaAccentEdge.left,
                        baseRadius: AsodyaRadius.card,
                      ),
                      border: Border.all(color: tokens.semantic.warning.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            AsodyaIcon(
                              AsodyaIcons.warning,
                              size: 16,
                              color: tokens.semantic.warning.restInk,
                            ),
                            const SizedBox(width: AsodyaSpacing.xs),
                            Text(
                              'Public visibility warning',
                              style: textTheme.titleSmall?.copyWith(
                                color: tokens.semantic.warning.restInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AsodyaSpacing.xs),
                        Text(
                          'Anyone with the share URL or an embedded Annotations note can '
                          'read the allowed task fields without signing in. Account IDs, '
                          'emails, comments, life roles, goals, and AI drafts are never exposed.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.semantic.warning.restInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.workspaceAllowsPublicSharing) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    const AsodyaBadge(
                      label: 'Workspace policy disables public task sharing.',
                      tone: AsodyaBadgeTone.danger,
                      accentEdge: AsodyaAccentEdge.left,
                    ),
                  ],
                  const SizedBox(height: AsodyaSpacing.md),
                  CheckboxListTile(
                    key: PublicShareSheet.includeDescriptionKey,
                    contentPadding: EdgeInsets.zero,
                    value: _includeDescription,
                    onChanged: _busy
                        ? null
                        : (bool? v) =>
                            setState(() => _includeDescription = v ?? false),
                    title: const Text('Include sanitized description'),
                  ),
                  CheckboxListTile(
                    key: PublicShareSheet.includeSubtasksKey,
                    contentPadding: EdgeInsets.zero,
                    value: _includeSubtasks,
                    onChanged: _busy
                        ? null
                        : (bool? v) =>
                            setState(() => _includeSubtasks = v ?? false),
                    title: const Text('Include subtask titles and status'),
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AsodyaButton(
                      key: PublicShareSheet.previewButtonKey,
                      label: 'Load Public Preview',
                      size: AsodyaButtonSize.small,
                      variant: AsodyaButtonVariant.secondary,
                      loading: _busy,
                      leading: const AsodyaIcon(AsodyaIcons.eye, size: 14),
                      onPressed: _loadPreview,
                    ),
                  ),
                  if (_preview != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AsodyaSpacing.md),
                      decoration: BoxDecoration(
                        color: tokens.surfaceL2,
                        borderRadius: AsodyaRadius.cardBorder,
                        border: Border.all(color: tokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Public Preview Snapshot',
                            style: textTheme.labelMedium?.copyWith(
                              color: tokens.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: AsodyaSpacing.xs),
                          Text(
                            _preview!.title,
                            style: textTheme.titleSmall?.copyWith(
                              color: tokens.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AsodyaSpacing.xs),
                          AsodyaBadge(
                            label: taskStatusLabel(_preview!.status),
                            tone: taskStatusTone(_preview!.status),
                          ),
                          if (_preview!.description != null) ...<Widget>[
                            const SizedBox(height: AsodyaSpacing.xs),
                            Text(
                              _preview!.description!,
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (shareId != null && _isCurrentlyPublic) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    CommandCopyBox(
                      label: 'Public Share URL (Annotations Embed Ready)',
                      value: widget.settings
                          .publicTaskShareUri(shareId)
                          .toString(),
                      copyMessage: 'Public task URL copied.',
                    ),
                    const SizedBox(height: AsodyaSpacing.sm),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AsodyaButton(
                        label: 'Open Public View',
                        size: AsodyaButtonSize.small,
                        variant: AsodyaButtonVariant.ghost,
                        trailing: const AsodyaIcon(
                          AsodyaIcons.externalLink,
                          size: 14,
                        ),
                        onPressed: () =>
                            widget.onOpenPublicRoute('/public/tasks/$shareId'),
                      ),
                    ),
                  ],
                  const SizedBox(height: AsodyaSpacing.md),
                  CheckboxListTile(
                    key: PublicShareSheet.confirmCheckboxKey,
                    contentPadding: EdgeInsets.zero,
                    value: _confirmed,
                    onChanged: (!widget.workspaceAllowsPublicSharing || _busy)
                        ? null
                        : (bool? v) => setState(() => _confirmed = v ?? false),
                    title: const Text(
                      'I confirm this task contains no private data.',
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.sm),
                    AsodyaBadge(
                      label: _error!,
                      tone: AsodyaBadgeTone.danger,
                      accentEdge: AsodyaAccentEdge.left,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              if (_isCurrentlyPublic)
                AsodyaButton(
                  key: PublicShareSheet.revokeButtonKey,
                  label: 'Revoke to Private',
                  variant: AsodyaButtonVariant.danger,
                  loading: _busy,
                  onPressed: _revoke,
                ),
              AsodyaButton(
                key: PublicShareSheet.publishButtonKey,
                label: _isCurrentlyPublic ? 'Update Public Share' : 'Publish Task',
                loading: _busy,
                onPressed: canPublish ? _publish : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
