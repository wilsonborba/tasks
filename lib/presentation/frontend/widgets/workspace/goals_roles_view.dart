/// Personal Life Roles (`user_roles`, `user_role_bindings`) and Strategic
/// Goals & Vision (`goals`, `goal_links`) management view (T2.14, T2.15).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/api_envelope.dart';
import '../../../../domain/models/planning_models.dart';
import '../../../../domain/models/task_models.dart';
import '../../../../domain/models/workspace_models.dart';
import '../../../../domain/services/recurrence_engine.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Displays personal Focus Roles, Role Bindings, Role planning buckets, and
/// separate Strategic Goals with numeric or linked-task progress rollups.
class GoalsRolesView extends StatefulWidget {
  const GoalsRolesView({
    super.key,
    required this.workspaceId,
    required this.planningController,
    required this.workspacesController,
    required this.tasksController,
    this.searchQuery = '',
  });

  static const Key addRoleButtonKey = ValueKey<String>('goals_add_role_button');
  static const Key addGoalButtonKey = ValueKey<String>('goals_add_goal_button');

  final String workspaceId;
  final PlanningController planningController;
  final WorkspacesController workspacesController;
  final TasksController tasksController;
  final String searchQuery;

  @override
  State<GoalsRolesView> createState() => _GoalsRolesViewState();
}

class _GoalsRolesViewState extends State<GoalsRolesView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _preloadAllContainers());
  }

  Future<void> _preloadAllContainers() async {
    for (final Workspace ws in widget.workspacesController.workspaces) {
      await widget.workspacesController.ensureWorkspaceLoaded(ws.id);
    }
  }

  String _workspaceName(String workspaceId) {
    for (final Workspace w in widget.workspacesController.workspaces) {
      if (w.id == workspaceId) return w.name;
    }
    return '';
  }

  String _resolveRoleTargetLabel(UserRoleBinding binding) {
    switch (binding.targetType) {
      case RoleTargetType.workspace:
        final String name = _workspaceName(binding.targetId);
        return 'Workspace: ${name.isEmpty ? binding.targetId : name}';
      case RoleTargetType.project:
        for (final Project p in widget.workspacesController.allProjects) {
          if (p.id == binding.targetId) return 'Project: ${p.name}';
        }
        for (final Project p in widget.workspacesController.projects) {
          if (p.id == binding.targetId) return 'Project: ${p.name}';
        }
        return 'Project: ${binding.targetId}';
      case RoleTargetType.list:
        for (final TaskList l in widget.workspacesController.allLists) {
          if (l.id == binding.targetId) return 'List: ${l.name}';
        }
        for (final TaskList l in widget.workspacesController.lists) {
          if (l.id == binding.targetId) return 'List: ${l.name}';
        }
        return 'List: ${binding.targetId}';
      case RoleTargetType.task:
        for (final TaskSummary t in widget.tasksController.allLoadedTasks) {
          if (t.id == binding.targetId) return 'Task: ${t.title}';
        }
        return 'Task: ${binding.targetId}';
    }
  }

  String _resolveGoalLinkLabel(GoalLink link) {
    switch (link.targetType) {
      case GoalTargetType.project:
        for (final Project p in widget.workspacesController.allProjects) {
          if (p.id == link.targetId) return 'Project: ${p.name}';
        }
        for (final Project p in widget.workspacesController.projects) {
          if (p.id == link.targetId) return 'Project: ${p.name}';
        }
        return 'Project: ${link.targetId}';
      case GoalTargetType.list:
        for (final TaskList l in widget.workspacesController.allLists) {
          if (l.id == link.targetId) return 'List: ${l.name}';
        }
        for (final TaskList l in widget.workspacesController.lists) {
          if (l.id == link.targetId) return 'List: ${l.name}';
        }
        return 'List: ${link.targetId}';
      case GoalTargetType.task:
        for (final TaskSummary t in widget.tasksController.allLoadedTasks) {
          if (t.id == link.targetId) return 'Task: ${t.title}';
        }
        return 'Task: ${link.targetId}';
    }
  }

  List<(String, String)> _projectsWithLabels() {
    final Map<String, Project> byId = <String, Project>{
      for (final Project p in widget.workspacesController.projects) p.id: p,
      for (final Project p in widget.workspacesController.allProjects) p.id: p,
    };
    return byId.values.map((Project p) {
      final String ws = _workspaceName(p.workspaceId);
      return (p.id, ws.isEmpty ? p.name : '$ws / ${p.name}');
    }).toList(growable: false);
  }

  List<(String, String)> _listsWithLabels() {
    final Map<String, TaskList> byId = <String, TaskList>{
      for (final TaskList l in widget.workspacesController.lists) l.id: l,
      for (final TaskList l in widget.workspacesController.allLists) l.id: l,
    };
    return byId.values.map((TaskList l) {
      final String ws = _workspaceName(l.workspaceId);
      return (l.id, ws.isEmpty ? l.name : '$ws / ${l.name}');
    }).toList(growable: false);
  }

  Future<void> _openCreateRoleDialog() async {
    String name = '';
    String desc = '';
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('New Life Role'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Role name (e.g. Worker, Husband, Sportsman)',
                ),
                autofocus: true,
                onChanged: (String value) => name = value,
              ),
              const SizedBox(height: AsodyaSpacing.md),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
                onChanged: (String value) => desc = value,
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
            label: 'Create Role',
            size: AsodyaButtonSize.small,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String cleanName = name.trim();
    final String cleanDesc = desc.trim();
    if (ok == true && cleanName.isNotEmpty) {
      await widget.planningController.createRole(
        name: cleanName,
        description: cleanDesc.isEmpty ? null : cleanDesc,
      );
    }
  }

  Future<void> _openBindRoleDialog(UserRole role) async {
    await _preloadAllContainers();
    if (!mounted) return;

    RoleTargetType targetType = RoleTargetType.workspace;
    String targetId = widget.workspaceId;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext innerCtx, StateSetter setDialogState) {
            final List<(String, String)> targetChoices = <(String, String)>[
              if (targetType == RoleTargetType.workspace)
                for (final Workspace w in widget.workspacesController.workspaces)
                  (w.id, w.name),
              if (targetType == RoleTargetType.project)
                ..._projectsWithLabels(),
              if (targetType == RoleTargetType.list) ..._listsWithLabels(),
              if (targetType == RoleTargetType.task)
                for (final TaskSummary t in widget.tasksController.allLoadedTasks)
                  (t.id, t.title),
            ];
            if (targetChoices.isNotEmpty &&
                !targetChoices.any(((String, String) c) => c.$1 == targetId)) {
              targetId = targetChoices.first.$1;
            }
            return AlertDialog(
              title: Text('Bind "${role.name}" Role'),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DropdownButtonFormField<RoleTargetType>(
                      initialValue: targetType,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Bind to'),
                      items: RoleTargetType.values
                          .map(
                            (RoleTargetType t) =>
                                DropdownMenuItem<RoleTargetType>(
                              value: t,
                              child: Text(t.value),
                            ),
                          )
                          .toList(),
                      onChanged: (RoleTargetType? next) {
                        if (next != null) {
                          setDialogState(() => targetType = next);
                        }
                      },
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    if (targetChoices.isEmpty)
                      const Text('No items available for this target type.')
                    else
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>(
                          'role_target_${targetType.value}_$targetId',
                        ),
                        initialValue: targetId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Item'),
                        items: targetChoices
                            .map(
                              ((String, String) c) => DropdownMenuItem<String>(
                                value: c.$1,
                                child: Text(
                                  c.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (String? next) {
                          if (next != null) {
                            setDialogState(() => targetId = next);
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
                  label: 'Bind Role',
                  size: AsodyaButtonSize.small,
                  onPressed: targetChoices.isEmpty
                      ? null
                      : () => Navigator.of(ctx).pop(true),
                ),
              ],
            );
          },
        );
      },
    );

    if (ok == true && targetId.isNotEmpty) {
      await widget.planningController.bindRole(
        targetType: targetType,
        targetId: targetId,
        userRoleId: role.id,
      );
    }
  }

  Future<void> _openCreateGoalDialog() async {
    String rawTitle = '';
    String rawVision = '';
    String rawTarget = '';
    String rawUnit = '';
    String? selectedRoleId;
    TaskHorizon selectedHorizon = TaskHorizon.semester;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext innerCtx, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('New Strategic Goal'),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextFormField(
                        decoration:
                            const InputDecoration(labelText: 'Goal title'),
                        autofocus: true,
                        onChanged: (String v) => rawTitle = v,
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      TextFormField(
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Vision (optional)',
                        ),
                        onChanged: (String v) => rawVision = v,
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      DropdownButtonFormField<TaskHorizon>(
                        initialValue: selectedHorizon,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Horizon'),
                        items: TaskHorizon.values
                            .map(
                              (TaskHorizon h) => DropdownMenuItem<TaskHorizon>(
                                value: h,
                                child: Text(taskHorizonLabel(h)),
                              ),
                            )
                            .toList(),
                        onChanged: (TaskHorizon? next) {
                          if (next != null) {
                            setDialogState(() => selectedHorizon = next);
                          }
                        },
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      DropdownButtonFormField<String?>(
                        initialValue: selectedRoleId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Personal Life Role (optional)',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Whole-life goal'),
                          ),
                          for (final UserRole r
                              in widget.planningController.roles)
                            DropdownMenuItem<String?>(
                              value: r.id,
                              child: Text(r.name),
                            ),
                        ],
                        onChanged: (String? next) =>
                            setDialogState(() => selectedRoleId = next),
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextFormField(
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Target (optional)',
                              ),
                              onChanged: (String v) => rawTarget = v,
                            ),
                          ),
                          const SizedBox(width: AsodyaSpacing.sm),
                          Expanded(
                            child: TextFormField(
                              decoration: const InputDecoration(
                                labelText: 'Unit (e.g. km, books)',
                              ),
                              onChanged: (String v) => rawUnit = v,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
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
                  label: 'Create Goal',
                  size: AsodyaButtonSize.small,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            );
          },
        );
      },
    );

    final String title = rawTitle.trim();
    final String vision = rawVision.trim();
    final double? targetValue = double.tryParse(rawTarget.trim());
    final String unit = rawUnit.trim();

    if (ok == true && title.isNotEmpty) {
      await widget.planningController.createGoal(
        CreateGoalRequest(
          title: title,
          workspaceId: widget.workspaceId,
          userRoleId: selectedRoleId,
          horizon: selectedHorizon,
          horizonKey: RecurrenceEngine.horizonKeyFor(
            selectedHorizon,
            DateTime.now().toUtc(),
          ),
          targetValue: targetValue,
          currentValue: targetValue != null ? 0 : null,
          unit: unit.isEmpty ? null : unit,
          vision: vision.isEmpty ? null : vision,
        ),
      );
    }
  }

  Future<void> _assignGoalRoleDialog(GoalSummary goal) async {
    final List<UserRole> roles = widget.planningController.roles;
    String? selectedRoleId = goal.userRoleId;
    if (selectedRoleId != null &&
        !roles.any((UserRole r) => r.id == selectedRoleId)) {
      selectedRoleId = null;
    }

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext innerCtx, StateSetter setDialogState) =>
            AlertDialog(
          title: Text('Life Role for "${goal.title}"'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: DropdownButtonFormField<String?>(
              initialValue: selectedRoleId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Life Role'),
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Whole-life goal (no role)'),
                ),
                for (final UserRole r in roles)
                  DropdownMenuItem<String?>(
                    value: r.id,
                    child: Text(r.name),
                  ),
              ],
              onChanged: (String? next) =>
                  setDialogState(() => selectedRoleId = next),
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
              label: 'Save Role',
              size: AsodyaButtonSize.small,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await widget.planningController.updateGoal(
        goal.id,
        UpdateGoalRequest(
          userRoleId: selectedRoleId == null
              ? const PatchValue<String>.clear()
              : PatchValue<String>.value(selectedRoleId!),
        ),
      );
    }
  }

  Future<void> _linkItemToGoalDialog(GoalSummary goal) async {
    await _preloadAllContainers();
    if (!mounted) return;

    GoalTargetType targetType = GoalTargetType.task;
    String selectedTargetId = '';

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext innerCtx, StateSetter setDialogState) {
          final List<(String, String)> choices = <(String, String)>[
            if (targetType == GoalTargetType.task)
              for (final TaskSummary t in widget.tasksController.allLoadedTasks)
                (t.id, t.title),
            if (targetType == GoalTargetType.list) ..._listsWithLabels(),
            if (targetType == GoalTargetType.project) ..._projectsWithLabels(),
          ];
          if (choices.isNotEmpty &&
              !choices.any(((String, String) c) => c.$1 == selectedTargetId)) {
            selectedTargetId = choices.first.$1;
          }
          return AlertDialog(
            title: Text('Link Item to "${goal.title}"'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DropdownButtonFormField<GoalTargetType>(
                    initialValue: targetType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Link type'),
                    items: GoalTargetType.values
                        .map(
                          (GoalTargetType t) =>
                              DropdownMenuItem<GoalTargetType>(
                            value: t,
                            child: Text(t.value),
                          ),
                        )
                        .toList(),
                    onChanged: (GoalTargetType? next) {
                      if (next != null) {
                        setDialogState(() => targetType = next);
                      }
                    },
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  if (choices.isEmpty)
                    const Text('No items available for this type.')
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>(
                        'goal_link_${targetType.value}_$selectedTargetId',
                      ),
                      initialValue: selectedTargetId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Select item'),
                      items: choices
                          .map(
                            ((String, String) c) => DropdownMenuItem<String>(
                              value: c.$1,
                              child: Text(
                                c.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? next) {
                        if (next != null) {
                          setDialogState(() => selectedTargetId = next);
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
                label: 'Link Item',
                size: AsodyaButtonSize.small,
                onPressed: choices.isEmpty
                    ? null
                    : () => Navigator.of(ctx).pop(true),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && selectedTargetId.isNotEmpty) {
      await widget.planningController.linkGoalTarget(
        goalId: goal.id,
        targetType: targetType,
        targetId: selectedTargetId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.planningController,
        widget.workspacesController,
        widget.tasksController,
      ]),
      builder: (BuildContext context, Widget? _) {
        final PlanningController ctrl = widget.planningController;

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isDesktop = AsodyaSpacing.isDesktop(
              constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width,
            );

            final Widget rolesSection = _buildRolesSection(
              context,
              tokens,
              textTheme,
              ctrl,
            );
            final Widget goalsSection = _buildGoalsSection(
              context,
              tokens,
              textTheme,
              ctrl,
            );

            final double viewportWidth = MediaQuery.sizeOf(context).width;
            return SingleChildScrollView(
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
                  child: isDesktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(flex: 2, child: rolesSection),
                            const SizedBox(width: AsodyaSpacing.xl),
                            Expanded(flex: 3, child: goalsSection),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            rolesSection,
                            const SizedBox(height: AsodyaSpacing.xl),
                            goalsSection,
                          ],
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRolesSection(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    PlanningController ctrl,
  ) {
    final String q = widget.searchQuery.trim().toLowerCase();
    final List<UserRole> roles = q.isEmpty
        ? ctrl.roles
        : ctrl.roles
            .where(
              (UserRole r) =>
                  r.name.toLowerCase().contains(q) ||
                  (r.description ?? '').toLowerCase().contains(q),
            )
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AsodyaWorkspaceHeader(
          title: 'Life Roles',
          subtitle: 'Bind roles to Workspaces, Projects, Lists, or Tasks.',
          countLabel: '${roles.length}',
          countTone: AsodyaBadgeTone.info,
          bottomSpacing: AsodyaSpacing.md,
          actions: <Widget>[
            AsodyaButton(
              key: GoalsRolesView.addRoleButtonKey,
              label: 'Add Role',
              size: AsodyaButtonSize.small,
              leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
              onPressed: _openCreateRoleDialog,
            ),
          ],
        ),
        if (roles.isEmpty)
          AsodyaEmptyState(
            state: AsodyaVisualState.emptyProjects,
            size: AsodyaStateSize.compact,
            title: 'No Life Roles defined',
            body: 'Create roles like Worker, Husband, Sportsman, or Student.',
            primaryActionLabel: 'Create First Role',
            onPrimaryAction: _openCreateRoleDialog,
          )
        else ...<Widget>[
          Divider(height: 1, color: tokens.border),
          for (final UserRole role in roles) ...<Widget>[
            _buildRoleRow(context, tokens, textTheme, ctrl, role),
            Divider(height: 1, color: tokens.border),
          ],
        ],
      ],
    );
  }

  Widget _buildRoleRow(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    PlanningController ctrl,
    UserRole role,
  ) {
    final List<UserRoleBinding> roleBindings = ctrl.bindings
        .where((UserRoleBinding b) => b.userRoleId == role.id)
        .toList(growable: false);
    RolePlanningBucket? bucket;
    for (final RolePlanningBucket b in ctrl.roleBuckets) {
      if (b.userRole?.id == role.id) {
        bucket = b;
        break;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  role.name,
                  style: textTheme.titleMedium?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AsodyaButton(
                label: 'Bind',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                onPressed: () => _openBindRoleDialog(role),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              IconButton(
                tooltip: 'Delete role',
                visualDensity: VisualDensity.compact,
                onPressed: () => ctrl.deleteRole(role.id),
                icon: AsodyaIcon(
                  AsodyaIcons.delete,
                  size: 14,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
          if (role.description != null && role.description!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.xs),
            Text(
              role.description!,
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ],
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              AsodyaBadge(
                label:
                    '${roleBindings.length} binding${roleBindings.length == 1 ? '' : 's'}',
                tone: AsodyaBadgeTone.info,
              ),
              if (bucket != null) ...<Widget>[
                AsodyaBadge(
                  label: '${bucket.tasks.length} tasks',
                  tone: AsodyaBadgeTone.neutral,
                ),
                AsodyaBadge(
                  label: '${bucket.goals.length} goals',
                  tone: AsodyaBadgeTone.success,
                ),
              ],
            ],
          ),
          if (roleBindings.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.sm),
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                for (final UserRoleBinding b in roleBindings)
                  AsodyaBadge(
                    label: '${_resolveRoleTargetLabel(b)} ×',
                    tone: AsodyaBadgeTone.neutral,
                    onTap: () => ctrl.unbindRole(
                      targetType: b.targetType,
                      targetId: b.targetId,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGoalsSection(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    PlanningController ctrl,
  ) {
    final Map<String, String> roleNames = <String, String>{
      for (final UserRole r in ctrl.roles) r.id: r.name,
    };
    final String q = widget.searchQuery.trim().toLowerCase();
    final List<GoalSummary> goals = q.isEmpty
        ? ctrl.goals
        : ctrl.goals
            .where(
              (GoalSummary g) =>
                  g.title.toLowerCase().contains(q) ||
                  (g.horizonKey ?? '').toLowerCase().contains(q),
            )
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AsodyaWorkspaceHeader(
          title: 'Goals and Vision',
          subtitle:
              'Track long-term targets linked across tasks, lists, and projects.',
          countLabel: '${goals.length}',
          countTone: AsodyaBadgeTone.info,
          bottomSpacing: AsodyaSpacing.md,
          actions: <Widget>[
            AsodyaButton(
              key: GoalsRolesView.addGoalButtonKey,
              label: 'Add Goal',
              size: AsodyaButtonSize.small,
              leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
              onPressed: _openCreateGoalDialog,
            ),
          ],
        ),
        if (goals.isEmpty)
          AsodyaEmptyState(
            state: AsodyaVisualState.analytics,
            title: 'No Goals created yet',
            body:
                'Add a goal for this semester or year and link execution tasks, lists, or projects to roll up progress.',
            primaryActionLabel: 'Create First Goal',
            onPrimaryAction: _openCreateGoalDialog,
          )
        else ...<Widget>[
          Divider(height: 1, color: tokens.border),
          for (final GoalSummary goal in goals) ...<Widget>[
            _buildGoalRow(
              context,
              tokens,
              textTheme,
              ctrl,
              goal,
              roleName: goal.userRoleId == null
                  ? null
                  : roleNames[goal.userRoleId!],
            ),
            Divider(height: 1, color: tokens.border),
          ],
        ],
      ],
    );
  }

  Widget _buildGoalRow(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    PlanningController ctrl,
    GoalSummary goal, {
    String? roleName,
  }) {
    final double ratio = (goal.progress.progressPercent / 100.0).clamp(0.0, 1.0);
    final String progressLabel = goal.targetValue != null
        ? '${goal.currentValue ?? 0} / ${goal.targetValue} ${goal.unit ?? ''}'.trim()
        : '${goal.progress.linkedTasksCompleted} / ${goal.progress.linkedTasksTotal} linked tasks';
    final List<GoalLink> links = ctrl.linksForGoal(goal.id);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  goal.title,
                  style: textTheme.titleMedium?.copyWith(
                    color: tokens.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AsodyaButton(
                label: 'Link Item',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                onPressed: () => _linkItemToGoalDialog(goal),
              ),
              const SizedBox(width: AsodyaSpacing.xs),
              IconButton(
                tooltip: 'Delete goal',
                visualDensity: VisualDensity.compact,
                onPressed: () => ctrl.deleteGoal(goal.id),
                icon: AsodyaIcon(
                  AsodyaIcons.delete,
                  size: 14,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              if (goal.horizon != null)
                AsodyaBadge(
                  label: goal.horizonKey ?? taskHorizonLabel(goal.horizon!),
                  tone: AsodyaBadgeTone.info,
                ),
              AsodyaBadge(
                label: roleName != null ? 'Role: $roleName' : '+ Assign Role',
                tone: roleName != null
                    ? AsodyaBadgeTone.success
                    : AsodyaBadgeTone.neutral,
                onTap: () => _assignGoalRoleDialog(goal),
              ),
              AsodyaBadge(
                label: '${goal.progress.progressPercent.round()}%',
                tone: ratio >= 1.0
                    ? AsodyaBadgeTone.success
                    : AsodyaBadgeTone.neutral,
              ),
            ],
          ),
          if (links.isNotEmpty) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.sm),
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                for (final GoalLink link in links)
                  AsodyaBadge(
                    label: '${_resolveGoalLinkLabel(link)} ×',
                    tone: AsodyaBadgeTone.neutral,
                    onTap: () => ctrl.unlinkGoalTarget(
                      goalId: goal.id,
                      targetType: link.targetType,
                      targetId: link.targetId,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AsodyaSpacing.md),
          ClipRRect(
            borderRadius: AsodyaRadius.tagBorder,
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: tokens.surfaceL2,
              color: ratio >= 1.0 ? tokens.brandGreen : tokens.brandPurple,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            progressLabel,
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        ],
      ),
    );
  }
}
