/// Shared presentation components for Tasks public pages and workspace views.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/task_models.dart';
import '../handlers/tasks_ui_formatters.dart';

/// Bounded section header with optional eyebrow badge and trailing action.
class TasksSectionHeader extends StatelessWidget {
  const TasksSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Widget copyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (eyebrow != null) ...<Widget>[
          AsodyaBadge(
            label: eyebrow!,
            tone: AsodyaBadgeTone.info,
          ),
          const SizedBox(height: AsodyaSpacing.sm),
        ],
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(
            color: ext.colors.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            subtitle!,
            style: textTheme.bodyMedium?.copyWith(
              color: ext.colors.inkMuted,
            ),
          ),
        ],
      ],
    );

    if (trailing == null) {
      return copyColumn;
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stack = constraints.maxWidth.isFinite &&
            constraints.maxWidth < 520;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              copyColumn,
              const SizedBox(height: AsodyaSpacing.md),
              trailing!,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: copyColumn),
            const SizedBox(width: AsodyaSpacing.md),
            trailing!,
          ],
        );
      },
    );
  }
}

/// Copyable monospace command or SHA-256 verification box.
class CommandCopyBox extends StatelessWidget {
  const CommandCopyBox({
    super.key,
    required this.label,
    required this.value,
    this.copyMessage = 'Copied to clipboard.',
  });

  final String label;
  final String value;
  final String copyMessage;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: tokens.inkMuted,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AsodyaSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AsodyaSpacing.md,
            vertical: AsodyaSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: tokens.surfaceL2,
            borderRadius: AsodyaRadius.controlBorder,
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: SelectableText(
                  value,
                  style: AsodyaTypography.monoStyle(
                    fontSize: 12,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              AsodyaButton(
                label: 'Copy',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.copy, size: 14),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(copyMessage)),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Annotations-pattern task card built on [AsodyaWorkspaceCard] with sharp `0px`
/// left accent stripe (`AS3.RULE.02`), hover highlight, and completion/star
/// quick actions.
class TaskSummaryCard extends StatelessWidget {
  const TaskSummaryCard({
    super.key,
    required this.task,
    this.selected = false,
    this.subtaskCount = 0,
    this.onTap,
    this.onToggleComplete,
    this.onToggleImportant,
    this.onToggleSubtasks,
    this.subtasksExpanded = false,
    this.compact = false,
    this.dragHandle,
    this.parentTitle,
    this.roleLabel,
    this.containerLabel,
  });

  final TaskSummary task;
  final bool selected;
  final int subtaskCount;
  final VoidCallback? onTap;
  final VoidCallback? onToggleComplete;
  final VoidCallback? onToggleImportant;
  final VoidCallback? onToggleSubtasks;
  final bool subtasksExpanded;
  final bool compact;
  final Widget? dragHandle;
  final String? parentTitle;
  final String? roleLabel;
  final String? containerLabel;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens tokens = ext.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color stripeColor = taskStatusAccentColor(task.status, tokens);

    final Widget trailingActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (dragHandle != null) ...<Widget>[
          dragHandle!,
          const SizedBox(width: AsodyaSpacing.xs),
        ],
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: task.isCompleted,
            activeColor: tokens.brandGreen,
            checkColor: tokens.onBrandGreen,
            side: BorderSide(color: tokens.border, width: 1.5),
            onChanged: onToggleComplete == null
                ? null
                : (bool? _) => onToggleComplete!(),
          ),
        ),
        if (onToggleSubtasks != null)
          IconButton(
            tooltip: subtasksExpanded ? 'Hide subtasks' : 'Show subtasks',
            visualDensity: VisualDensity.compact,
            onPressed: onToggleSubtasks,
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AsodyaIcon(
                  subtasksExpanded
                      ? AsodyaIcons.chevronDown
                      : AsodyaIcons.chevronRight,
                  size: 15,
                  color: tokens.inkMuted,
                ),
                if (subtaskCount > 0) ...<Widget>[
                  const SizedBox(width: 2),
                  Text(
                    '$subtaskCount',
                    style: textTheme.labelSmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (onToggleImportant != null)
          IconButton(
            tooltip: task.isImportant
                ? 'Remove from Important'
                : 'Mark Important',
            visualDensity: VisualDensity.compact,
            onPressed: onToggleImportant,
            icon: AsodyaIcon(
              task.isImportant ? AsodyaIcons.starFilled : AsodyaIcons.star,
              size: 16,
              color: task.isImportant ? tokens.brandPurple : tokens.inkMuted,
            ),
          ),
      ],
    );

    final bool narrowViewport = MediaQuery.sizeOf(context).width < 380;
    final AsodyaBadge statusPill = AsodyaBadge(
      label: taskStatusLabel(task.status),
      tone: taskStatusTone(task.status),
    );

    final String? effectiveSubtitle =
        (parentTitle != null && parentTitle!.trim().isNotEmpty)
            ? 'Subtask of ${parentTitle!.trim()}'
            : task.taskKey;

    return AsodyaWorkspaceCard(
      maxWidth: null,
      title: task.title,
      subtitle: effectiveSubtitle,
      selected: selected,
      accentEdge: selected ? AsodyaAccentEdge.left : null,
      accentColor: selected ? stripeColor : null,
      onTap: onTap,
      statusBadge: narrowViewport ? null : statusPill,
      trailing: trailingActions,
      metadata: <Widget>[
        if (narrowViewport) statusPill,
        if (containerLabel != null && containerLabel!.trim().isNotEmpty)
          AsodyaBadge(
            label: containerLabel!.trim(),
            tone: AsodyaBadgeTone.neutral,
          ),
        if (roleLabel != null && roleLabel!.trim().isNotEmpty)
          AsodyaBadge(
            label: roleLabel!.trim(),
            tone: AsodyaBadgeTone.info,
          ),
        if (task.taskKind == TaskKind.workItem)
          const AsodyaBadge(
            label: 'Work Item',
            tone: AsodyaBadgeTone.neutral,
          ),
        if (task.priority > 0)
          AsodyaBadge(
            label: taskPriorityLabel(task.priority),
            tone: taskPriorityTone(task.priority),
          ),
        if (task.horizon != null)
          AsodyaBadge(
            label: task.horizonKey ?? taskHorizonLabel(task.horizon!),
            tone: AsodyaBadgeTone.info,
          ),
        if (task.dueDate != null || task.nextDueAt != null)
          AsodyaBadge(
            label: formatShortIsoDate(task.nextDueAt ?? task.dueDate),
            tone: AsodyaBadgeTone.neutral,
            leading: const AsodyaIcon(AsodyaIcons.calendar, size: 12),
          ),
        if (task.isPublic)
          const AsodyaBadge(
            label: 'Public',
            tone: AsodyaBadgeTone.warning,
            leading: AsodyaIcon(AsodyaIcons.globe, size: 12),
          ),
        if (task.ownerAppId != 'tasks')
          AsodyaBadge(
            label: task.ownerAppId,
            tone: AsodyaBadgeTone.neutral,
          ),
      ],
    );
  }
}
