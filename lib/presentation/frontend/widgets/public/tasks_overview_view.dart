/// Dedicated `/overview` view with `Features | Workflow | API` sub-tabs.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/tasks_strings.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/schedule_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';
import 'tasks_landing_visuals.dart';

/// Airy editorial overview for `tasks.asodya.com/overview`.
class TasksOverviewView extends StatelessWidget {
  const TasksOverviewView({
    super.key,
    required this.activeSubTab,
    required this.settings,
    required this.isSignedIn,
    required this.onPrimaryCta,
    required this.onOpenUri,
    this.strings,
  });

  final String activeSubTab;
  final AppSettings settings;
  final bool isSignedIn;
  final VoidCallback onPrimaryCta;
  final ValueChanged<Uri> onOpenUri;
  final TasksStrings? strings;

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
    final TasksStrings copy = strings ?? TasksStrings.forCode('en');
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);
    final double sectionGap = isPhone ? 48.0 : 72.0;

    const List<({
      String title,
      String body,
      AsodyaCyber3dIconId iconId,
    })> stages = <({
      String title,
      String body,
      AsodyaCyber3dIconId iconId,
    })>[
      (
        title: 'Simple To-Do List',
        body:
            'Begin with a task title and organize Today, Week, and Semester horizons.',
        iconId: AsodyaCyber3dIconId.note,
      ),
      (
        title: 'Goals and Life Roles',
        body:
            'Align daily tasks with private focus roles and measurable goal progress.',
        iconId: AsodyaCyber3dIconId.chart,
      ),
      (
        title: 'Projects and Kanban Boards',
        body:
            'Promote any task into Projects, 5-state Kanban columns, and subtasks anytime.',
        iconId: AsodyaCyber3dIconId.folder,
      ),
      (
        title: 'Workspaces and AI Drafts',
        body:
            'Switch across Personal, Team, and Annotations workspaces and review AI drafts safely.',
        iconId: AsodyaCyber3dIconId.shield,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(height: isPhone ? 8 : 16),
        _buildPageHeader(
          context,
          tokens,
          textTheme,
          isPhone: isPhone,
          title: copy.overviewTitle,
          lead: copy.overviewLead,
          trailing: AsodyaButton(
            label: isSignedIn ? copy.openWorkspaceCta : copy.signInCta,
            size: AsodyaButtonSize.medium,
            onPressed: onPrimaryCta,
          ),
        ),
        SizedBox(height: sectionGap),
        for (int i = 0; i < stages.length; i++) ...<Widget>[
          if (i > 0) ...<Widget>[
            Divider(height: 1, thickness: 1, color: tokens.border),
            SizedBox(height: isPhone ? 36 : 48),
          ],
          _EditorialVisualRow(
            visualRight: i.isEven,
            title: stages[i].title,
            body: stages[i].body,
            iconId: stages[i].iconId,
          ),
          if (i < stages.length - 1) SizedBox(height: isPhone ? 36 : 48),
        ],
        SizedBox(height: isPhone ? 16 : 24),
      ],
    );
  }

  Widget _buildWorkflowTab(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TasksStrings copy = strings ?? TasksStrings.forCode('en');
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);
    final double sectionGap = isPhone ? 48.0 : 72.0;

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

    final List<({String title, String body, String? detail})> layers =
        <({String title, String body, String? detail})>[
      (
        title: 'What: Execution Tree',
        body:
            'Workspace, Project, List, Task, and Subtasks where only Workspace and Task are required.',
        detail: null,
      ),
      (
        title: 'When: Flexible Recurrence and Alarms',
        body:
            '${describeScheduleSpec(customDatesExample)} or ${describeScheduleSpec(customCycleExample)}.',
        detail: 'Next dates: ${customPreview.map(formatUtcDateYmd).join(', ')}',
      ),
      (
        title: 'Who: Personal Focus Roles',
        body:
            'Private user roles stay separate from workspace RBAC permissions and inherit cleanly.',
        detail: null,
      ),
      (
        title: 'Why: Strategic Goals',
        body:
            'Goals live in a dedicated tree and link to Projects, Lists, or Tasks across workspaces.',
        detail: null,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(height: isPhone ? 8 : 16),
        _buildPageHeader(
          context,
          tokens,
          textTheme,
          isPhone: isPhone,
          title: copy.workflowTitle,
          lead:
              'Each layer is optional so simple tasks never carry unwanted overhead.',
        ),
        SizedBox(height: sectionGap),
        for (int i = 0; i < layers.length; i++) ...<Widget>[
          if (i > 0) Divider(height: 1, thickness: 1, color: tokens.border),
          Padding(
            padding: EdgeInsets.symmetric(vertical: isPhone ? 24 : 32),
            child: _EditorialLayerRow(
              title: layers[i].title,
              body: layers[i].body,
              detail: layers[i].detail,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildApiTab(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);
    final double sectionGap = isPhone ? 48.0 : 72.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(height: isPhone ? 8 : 16),
        _buildPageHeader(
          context,
          tokens,
          textTheme,
          isPhone: isPhone,
          title: 'Public API and Privacy Guardrails',
          lead:
              'Every request routes through api.asodya.com with Rule 28 Option 2 envelopes.',
          trailing: AsodyaButton(
            label: 'Open API Docs',
            variant: AsodyaButtonVariant.secondary,
            trailing: const AsodyaIcon(AsodyaIcons.externalLink, size: 14),
            onPressed: () => onOpenUri(settings.apiDocsUri),
          ),
        ),
        SizedBox(height: sectionGap),
        Container(
          padding: EdgeInsets.all(isPhone ? 20 : 28),
          decoration: BoxDecoration(
            color: tokens.surfaceL1,
            borderRadius: AsodyaRadius.cardBorder,
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Canonical Endpoints',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              CommandCopyBox(
                label: 'Tasks API v1 Base',
                value: '${settings.apiBaseUrl}${AppSettings.tasksApiPrefix}',
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              CommandCopyBox(
                label: 'Public Read-Only Task Share',
                value:
                    '${settings.apiBaseUrl}${AppSettings.tasksApiPrefix}/public/tasks/{public_share_id}',
              ),
            ],
          ),
        ),
        SizedBox(height: isPhone ? 32 : 48),
        Text(
          'Minimal Public Allowlist',
          style: textTheme.headlineSmall?.copyWith(
            color: tokens.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Text(
            'Public shares return only title, fixed status, updated timestamp, '
            'and opted-in description or subtasks. Account IDs, emails, workspace '
            'members, comments, life roles, goals, and AI drafts stay private.',
            style: textTheme.bodyLarge?.copyWith(
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPageHeader(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme, {
    required bool isPhone,
    required String title,
    required String lead,
    Widget? trailing,
  }) {
    final Widget copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.displaySmall?.copyWith(
                fontSize: isPhone ? 30 : 40,
                height: 1.12,
                letterSpacing: -0.4,
                color: tokens.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Text(
            lead,
            style: textTheme.bodyLarge?.copyWith(
              fontSize: isPhone ? 16 : 18,
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ),
      ],
    );

    if (trailing == null) {
      return copy;
    }

    if (isPhone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          copy,
          const SizedBox(height: 24),
          trailing,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(child: copy),
        const SizedBox(width: AsodyaSpacing.xl),
        trailing,
      ],
    );
  }
}

class _EditorialVisualRow extends StatelessWidget {
  const _EditorialVisualRow({
    required this.visualRight,
    required this.title,
    required this.body,
    required this.iconId,
  });

  final bool visualRight;
  final String title;
  final String body;
  final AsodyaCyber3dIconId iconId;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);

    final Widget textColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: textTheme.headlineSmall?.copyWith(
              fontSize: isPhone ? 20 : 24,
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            body,
            style: textTheme.bodyLarge?.copyWith(
              fontSize: isPhone ? 15 : 17,
              color: tokens.inkMuted,
              height: 1.5,
            ),
          ),
        ),
      ],
    );

    final Widget visual = Center(
      child: TasksCyber3dIcon(
        iconId,
        size: isPhone ? 72 : 96,
        semanticLabel: title,
      ),
    );

    if (isPhone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          visual,
          const SizedBox(height: 20),
          textColumn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: visualRight
          ? <Widget>[
              Expanded(flex: 3, child: textColumn),
              const SizedBox(width: 48),
              Expanded(flex: 2, child: visual),
            ]
          : <Widget>[
              Expanded(flex: 2, child: visual),
              const SizedBox(width: 48),
              Expanded(flex: 3, child: textColumn),
            ],
    );
  }
}

class _EditorialLayerRow extends StatelessWidget {
  const _EditorialLayerRow({
    required this.title,
    required this.body,
    this.detail,
  });

  final String title;
  final String body;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isPhone =
        AsodyaSpacing.isMobile(MediaQuery.sizeOf(context).width);

    final Widget titleWidget = Text(
      title,
      style: textTheme.titleLarge?.copyWith(
        color: tokens.inkPrimary,
        fontWeight: FontWeight.w700,
      ),
    );

    final Widget bodyWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          body,
          style: textTheme.bodyLarge?.copyWith(
            color: tokens.inkMuted,
            height: 1.5,
          ),
        ),
        if (detail != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            detail!,
            style: AsodyaTypography.monoStyle(
              fontSize: 12.5,
              color: tokens.brandCyan,
            ),
          ),
        ],
      ],
    );

    if (isPhone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          titleWidget,
          const SizedBox(height: 8),
          bodyWidget,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(flex: 2, child: titleWidget),
        const SizedBox(width: 48),
        Expanded(flex: 3, child: bodyWidget),
      ],
    );
  }
}
