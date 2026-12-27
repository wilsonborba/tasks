/// Dedicated `/overview` view with `Features | Workflow | API` sub-tabs.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/models/schedule_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';
import 'tasks_landing_visuals.dart';

/// Progressive simplicity story for `tasks.asodya.com/overview`.
class TasksOverviewView extends StatelessWidget {
  const TasksOverviewView({
    super.key,
    required this.activeSubTab,
    required this.settings,
    required this.isSignedIn,
    required this.onPrimaryCta,
    required this.onOpenUri,
  });

  final String activeSubTab;
  final AppSettings settings;
  final bool isSignedIn;
  final VoidCallback onPrimaryCta;
  final ValueChanged<Uri> onOpenUri;

  static const List<AsodyaPublicSubTab> subTabs = <AsodyaPublicSubTab>[
    AsodyaPublicSubTab(
      id: 'features',
      label: 'Features',
      route: '/overview/features',
    ),
    AsodyaPublicSubTab(
      id: 'workflow',
      label: 'Workflow',
      route: '/overview/workflow',
    ),
    AsodyaPublicSubTab(
      id: 'api',
      label: 'API',
      route: '/overview/api',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    switch (activeSubTab) {
      case 'workflow':
        return _buildWorkflowTab(context);
      case 'api':
        return _buildApiTab(context);
      default:
        return _buildFeaturesTab(context);
    }
  }

  Widget _buildFeaturesTab(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    const List<(String, String, String, List<String>, AsodyaIconData)> stages =
        <(String, String, String, List<String>, AsodyaIconData)>[
      (
        'Stage 1',
        'Simple To-Do List',
        'Begin with zero setup. Only a task title is required.',
        <String>[
          'My Day, Important, Planned, Inbox, and Completed smart queries.',
          'Today, This Week, This Month, Semester, and This Year horizons.',
          'Multi-level subtasks, checklists, notes, and file attachments.',
        ],
        AsodyaIcons.checkCircle,
      ),
      (
        'Stage 2',
        'Goals and Life Roles',
        'Align daily work with personal roles and measurable targets.',
        <String>[
          'Private Life Roles such as Worker, Husband, Sportsman, and Student.',
          'Role inheritance from Workspace to Project, List, and Task.',
          'Separate Goals and Sub-Goals tree with automatic progress rollup.',
        ],
        AsodyaIcons.target,
      ),
      (
        'Stage 3',
        'Projects and Kanban Boards',
        'Promote any simple to-do into a structured work item without recreating it.',
        <String>[
          'Fixed 5-state core lifecycle: Idea, To Do, In Progress, Completed, Cancelled.',
          'Custom workflow flags, workspace tags, Projects, Lists, and Sections.',
          'Dependencies, estimates, comments, activity log, and human keys.',
        ],
        AsodyaIcons.kanban,
      ),
      (
        'Stage 4',
        'App-to-App Workspaces and AI Drafts',
        'Manage cross-app tasks from Annotations and Certifications in one place.',
        <String>[
          'Unified switcher across Personal, Team, and App-owned workspaces.',
          'AI Drafts Inbox with AI OUTPUT badge to review, edit, apply, or discard.',
          'Opt-in public task cards with explicit preview and one-click revoke.',
        ],
        AsodyaIcons.spark,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TasksSectionHeader(
          eyebrow: 'Progressive Simplicity',
          title: 'From Daily To-Do to Full Workspace',
          subtitle:
              'Keep everyday lists calm while unlocking structured engineering workflows on demand.',
          trailing: AsodyaButton(
            label: isSignedIn ? 'Open Workspace' : 'Sign In',
            onPressed: onPrimaryCta,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        const HierarchyKanbanVisual(),
        const SizedBox(height: AsodyaSpacing.xl),
        Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            for (int i = 0; i < stages.length; i++)
              AsodyaCard(
                maxWidth: 560,
                accentEdge: AsodyaAccentEdge.left,
                accentColor: i.isEven ? tokens.brandPurple : tokens.brandCyan,
                padding: const EdgeInsets.all(AsodyaSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        AsodyaBadge(
                          label: stages[i].$1,
                          tone: i.isEven
                              ? AsodyaBadgeTone.info
                              : AsodyaBadgeTone.success,
                        ),
                        const Spacer(),
                        AsodyaIcon(
                          stages[i].$5,
                          size: 20,
                          color:
                              i.isEven ? tokens.brandPurple : tokens.brandCyan,
                        ),
                      ],
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    Text(
                      stages[i].$2,
                      style: textTheme.titleLarge?.copyWith(
                        color: tokens.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.xs),
                    Text(
                      stages[i].$3,
                      style: textTheme.bodyMedium?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    for (final String bullet in stages[i].$4)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: AsodyaSpacing.xs),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: AsodyaIcon(
                                AsodyaIcons.check,
                                size: 14,
                                color: tokens.brandGreen,
                              ),
                            ),
                            const SizedBox(width: AsodyaSpacing.sm),
                            Expanded(
                              child: Text(
                                bullet,
                                style: textTheme.bodySmall?.copyWith(
                                  color: tokens.inkPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildWorkflowTab(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    const ScheduleSpec customDatesExample = ScheduleSpec(
      mode: ScheduleMode.customDates,
      customDates: <String>['2027-01-20', '2027-03-04', '2027-07-26'],
      repeatYearly: true,
    );
    const ScheduleSpec customCycleExample = ScheduleSpec(
      mode: ScheduleMode.customCycle,
      cycleOffsets: <int>[1, 3, 7, 15, 30],
      loopMode: LoopMode.restart,
    );

    final List<DateTime> customPreview = RecurrenceEngine.previewOccurrences(
      customDatesExample,
      from: DateTime.utc(2027, 1, 1),
      count: 4,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const TasksSectionHeader(
          eyebrow: 'Four-Layer Model',
          title: 'What, When, Who, and Why Stay Independent',
          subtitle:
              'Each layer is optional so simple tasks never carry unwanted overhead.',
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        const ScheduleRolesGoalsVisual(),
        const SizedBox(height: AsodyaSpacing.xl),
        Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            _workflowLayerCard(
              context,
              tokens,
              textTheme,
              label: 'What: Execution Tree',
              body: 'Workspace -> Project -> List -> Task -> Subtasks. '
                  'Only Workspace and Task are required.',
              accent: tokens.brandPurple,
            ),
            _workflowLayerCard(
              context,
              tokens,
              textTheme,
              label: 'When: Flexible Recurrence and Alarms',
              body: '${describeScheduleSpec(customDatesExample)} '
                  'or ${describeScheduleSpec(customCycleExample)}. '
                  'Next dates: ${customPreview.map(formatUtcDateYmd).join(', ')}.',
              accent: tokens.brandCyan,
            ),
            _workflowLayerCard(
              context,
              tokens,
              textTheme,
              label: 'Who: Personal Focus Roles',
              body: 'Private user roles stay separate from workspace RBAC '
                  'member roles and inherit cleanly down the hierarchy.',
              accent: tokens.brandGreen,
            ),
            _workflowLayerCard(
              context,
              tokens,
              textTheme,
              label: 'Why: Strategic Goals',
              body: 'Goals live in a dedicated tree and link to Projects, '
                  'Lists, or Tasks across Personal, Team, and App workspaces.',
              accent: tokens.brandPurple,
            ),
          ],
        ),
      ],
    );
  }

  Widget _workflowLayerCard(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required String label,
    required String body,
    required Color accent,
  }) {
    return AsodyaCard(
      maxWidth: 560,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: accent,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            body,
            style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildApiTab(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TasksSectionHeader(
          eyebrow: 'Gateway Contract',
          title: 'Public API and Privacy Guardrails',
          subtitle:
              'Every request routes through api.asodya.com with Rule 28 Option 2 envelopes.',
          trailing: AsodyaButton(
            label: 'Open API Docs',
            variant: AsodyaButtonVariant.secondary,
            trailing: const AsodyaIcon(AsodyaIcons.externalLink, size: 14),
            onPressed: () => onOpenUri(settings.apiDocsUri),
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            AsodyaCard(
              maxWidth: 560,
              accentEdge: AsodyaAccentEdge.left,
              accentColor: tokens.brandCyan,
              padding: const EdgeInsets.all(AsodyaSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Canonical Endpoints',
                    style: textTheme.titleMedium?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  CommandCopyBox(
                    label: 'Tasks API v1 Base',
                    value: '${settings.apiBaseUrl}${AppSettings.tasksApiPrefix}',
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  CommandCopyBox(
                    label: 'Public Read-Only Task Share',
                    value:
                        '${settings.apiBaseUrl}${AppSettings.tasksApiPrefix}/public/tasks/{public_share_id}',
                  ),
                ],
              ),
            ),
            AsodyaCard(
              maxWidth: 560,
              accentEdge: AsodyaAccentEdge.left,
              accentColor: tokens.brandGreen,
              padding: const EdgeInsets.all(AsodyaSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Minimal Public Allowlist',
                    style: textTheme.titleMedium?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  Text(
                    'Public shares return only title, fixed status, updated timestamp, '
                    'and opted-in description or subtasks. Account IDs, emails, workspace '
                    'members, comments, life roles, goals, and AI drafts stay private.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
