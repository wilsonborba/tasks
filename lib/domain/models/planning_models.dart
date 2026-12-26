/// Domain models for Life Roles, Goals, Cycles, Milestones, Saved Views,
/// Workspace Agents, and Webhooks.
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';
import 'task_models.dart';
import 'workspace_models.dart';

/// Supported target types for `user_role_bindings` (T2.15.B).
enum RoleTargetType {
  workspace('workspace'),
  project('project'),
  list('list'),
  task('task');

  const RoleTargetType(this.value);
  final String value;

  static RoleTargetType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'workspace':
        return RoleTargetType.workspace;
      case 'project':
        return RoleTargetType.project;
      case 'list':
        return RoleTargetType.list;
      default:
        return RoleTargetType.task;
    }
  }
}

/// Supported target types for `goal_links` (T2.14.B).
enum GoalTargetType {
  project('project'),
  list('list'),
  task('task');

  const GoalTargetType(this.value);
  final String value;

  static GoalTargetType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'project':
        return GoalTargetType.project;
      case 'list':
        return GoalTargetType.list;
      default:
        return GoalTargetType.task;
    }
  }
}

/// User-private personal focus / life role (distinct from `member_role`).
@immutable
class UserRole {
  const UserRole({
    required this.id,
    required this.userUuidId,
    required this.name,
    required this.createdAt,
    this.description,
  });

  factory UserRole.fromJson(Map<String, dynamic> json) {
    return UserRole(
      id: '${json['id'] ?? ''}',
      userUuidId: '${json['user_uuid_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      description: _optString(json['description']),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String userUuidId;
  final String name;
  final String? description;
  final String createdAt;
}

/// User-private binding attaching a `user_role_id` to an execution container.
@immutable
class UserRoleBinding {
  const UserRoleBinding({
    required this.userUuidId,
    required this.targetType,
    required this.targetId,
    required this.userRoleId,
    required this.createdAt,
  });

  factory UserRoleBinding.fromJson(Map<String, dynamic> json) {
    return UserRoleBinding(
      userUuidId: '${json['user_uuid_id'] ?? ''}',
      targetType: RoleTargetType.parse(json['target_type'] as String?),
      targetId: '${json['target_id'] ?? ''}',
      userRoleId: '${json['user_role_id'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String userUuidId;
  final RoleTargetType targetType;
  final String targetId;
  final String userRoleId;
  final String createdAt;
}

/// Milestone entry inside a CouchDB `goal_payload`.
@immutable
class GoalMilestone {
  const GoalMilestone({
    required this.title,
    required this.completed,
    this.targetDate,
  });

  factory GoalMilestone.fromJson(Map<String, dynamic> json) {
    return GoalMilestone(
      title: '${json['title'] ?? ''}',
      targetDate: _optString(json['target_date']),
      completed: json['completed'] == true,
    );
  }

  final String title;
  final String? targetDate;
  final bool completed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        if (targetDate != null) 'target_date': targetDate,
        'completed': completed,
      };
}

/// Computed progress rollup for a Goal (T2.14.A).
@immutable
class GoalProgress {
  const GoalProgress({
    required this.progressPercent,
    required this.linkedTasksTotal,
    required this.linkedTasksCompleted,
    required this.childGoalsCount,
  });

  factory GoalProgress.fromJson(Map<String, dynamic> json) {
    return GoalProgress(
      progressPercent: _optDouble(json['progress_percent']) ?? 0.0,
      linkedTasksTotal: _optInt(json['linked_tasks_total']) ?? 0,
      linkedTasksCompleted: _optInt(json['linked_tasks_completed']) ?? 0,
      childGoalsCount: _optInt(json['child_goals_count']) ?? 0,
    );
  }

  final double progressPercent;
  final int linkedTasksTotal;
  final int linkedTasksCompleted;
  final int childGoalsCount;
}

/// Summary projection of a strategic Goal including progress rollup.
@immutable
class GoalSummary {
  const GoalSummary({
    required this.id,
    required this.ownerUserUuidId,
    required this.title,
    required this.visibility,
    required this.hasBody,
    required this.progress,
    required this.createdAt,
    required this.updatedAt,
    this.workspaceId,
    this.parentGoalId,
    this.userRoleId,
    this.horizon,
    this.horizonKey,
    this.targetValue,
    this.currentValue,
    this.unit,
    this.schemaName,
    this.schemaVersion,
  });

  factory GoalSummary.fromJson(Map<String, dynamic> json) {
    return GoalSummary(
      id: '${json['id'] ?? ''}',
      workspaceId: _optString(json['workspace_id']),
      ownerUserUuidId: '${json['owner_user_uuid_id'] ?? ''}',
      parentGoalId: _optString(json['parent_goal_id']),
      userRoleId: _optString(json['user_role_id']),
      title: '${json['title'] ?? ''}',
      horizon: TaskHorizon.parseNullable(json['horizon'] as String?),
      horizonKey: _optString(json['horizon_key']),
      targetValue: _optDouble(json['target_value']),
      currentValue: _optDouble(json['current_value']),
      unit: _optString(json['unit']),
      visibility: '${json['visibility'] ?? 'private'}',
      hasBody: json['has_body'] == true,
      schemaName: _optString(json['schema_name']),
      schemaVersion: _optInt(json['schema_version']),
      progress: json['progress'] is Map
          ? GoalProgress.fromJson(
              Map<String, dynamic>.from(json['progress'] as Map),
            )
          : const GoalProgress(
              progressPercent: 0,
              linkedTasksTotal: 0,
              linkedTasksCompleted: 0,
              childGoalsCount: 0,
            ),
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String? workspaceId;
  final String ownerUserUuidId;
  final String? parentGoalId;
  final String? userRoleId;
  final String title;
  final TaskHorizon? horizon;
  final String? horizonKey;
  final double? targetValue;
  final double? currentValue;
  final String? unit;
  final String visibility;
  final bool hasBody;
  final String? schemaName;
  final int? schemaVersion;
  final GoalProgress progress;
  final String createdAt;
  final String updatedAt;
}

/// Full Goal detail hydrated with vision, success criteria, and milestones.
@immutable
class GoalDetail {
  const GoalDetail({
    required this.summary,
    this.vision,
    this.successCriteria,
    this.milestones = const <GoalMilestone>[],
  });

  factory GoalDetail.fromJson(Map<String, dynamic> json) {
    return GoalDetail(
      summary: GoalSummary.fromJson(json),
      vision: _optString(json['vision']),
      successCriteria: _optString(json['success_criteria']),
      milestones: parseJsonList<GoalMilestone>(
        json['milestones'],
        GoalMilestone.fromJson,
      ),
    );
  }

  final GoalSummary summary;
  final String? vision;
  final String? successCriteria;
  final List<GoalMilestone> milestones;
}

/// Request payload for `POST /goals`.
@immutable
class CreateGoalRequest {
  const CreateGoalRequest({
    required this.title,
    this.workspaceId,
    this.parentGoalId,
    this.userRoleId,
    this.horizon,
    this.horizonKey,
    this.targetValue,
    this.currentValue,
    this.unit,
    this.vision,
    this.successCriteria,
    this.milestones,
  });

  final String title;
  final String? workspaceId;
  final String? parentGoalId;
  final String? userRoleId;
  final TaskHorizon? horizon;
  final String? horizonKey;
  final double? targetValue;
  final double? currentValue;
  final String? unit;
  final String? vision;
  final String? successCriteria;
  final List<GoalMilestone>? milestones;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        if (workspaceId != null) 'workspace_id': workspaceId,
        if (parentGoalId != null) 'parent_goal_id': parentGoalId,
        if (userRoleId != null) 'user_role_id': userRoleId,
        if (horizon != null) 'horizon': horizon!.value,
        if (horizonKey != null) 'horizon_key': horizonKey,
        if (targetValue != null) 'target_value': targetValue,
        if (currentValue != null) 'current_value': currentValue,
        if (unit != null) 'unit': unit,
        if (vision != null) 'vision': vision,
        if (successCriteria != null) 'success_criteria': successCriteria,
        if (milestones != null)
          'milestones':
              milestones!.map((GoalMilestone m) => m.toJson()).toList(),
      };
}

/// Request payload for `PATCH /goals/{goal_id}`.
@immutable
class UpdateGoalRequest {
  const UpdateGoalRequest({
    this.title,
    this.parentGoalId = const PatchValue<String>.absent(),
    this.userRoleId = const PatchValue<String>.absent(),
    this.horizon = const PatchValue<TaskHorizon>.absent(),
    this.horizonKey = const PatchValue<String>.absent(),
    this.targetValue = const PatchValue<double>.absent(),
    this.currentValue = const PatchValue<double>.absent(),
    this.unit = const PatchValue<String>.absent(),
    this.vision = const PatchValue<String>.absent(),
    this.successCriteria = const PatchValue<String>.absent(),
    this.milestones,
  });

  final String? title;
  final PatchValue<String> parentGoalId;
  final PatchValue<String> userRoleId;
  final PatchValue<TaskHorizon> horizon;
  final PatchValue<String> horizonKey;
  final PatchValue<double> targetValue;
  final PatchValue<double> currentValue;
  final PatchValue<String> unit;
  final PatchValue<String> vision;
  final PatchValue<String> successCriteria;
  final List<GoalMilestone>? milestones;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = <String, dynamic>{
      if (title != null) 'title': title,
      if (milestones != null)
        'milestones': milestones!.map((GoalMilestone m) => m.toJson()).toList(),
    };
    parentGoalId.applyTo(map, 'parent_goal_id');
    userRoleId.applyTo(map, 'user_role_id');
    horizon.applyTo(map, 'horizon', (TaskHorizon h) => h.value);
    horizonKey.applyTo(map, 'horizon_key');
    targetValue.applyTo(map, 'target_value');
    currentValue.applyTo(map, 'current_value');
    unit.applyTo(map, 'unit');
    vision.applyTo(map, 'vision');
    successCriteria.applyTo(map, 'success_criteria');
    return map;
  }
}

/// Link attaching a Goal to a Project, List, or Task.
@immutable
class GoalLink {
  const GoalLink({
    required this.goalId,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
  });

  factory GoalLink.fromJson(Map<String, dynamic> json) {
    return GoalLink(
      goalId: '${json['goal_id'] ?? ''}',
      targetType: GoalTargetType.parse(json['target_type'] as String?),
      targetId: '${json['target_id'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String goalId;
  final GoalTargetType targetType;
  final String targetId;
  final String createdAt;
}

/// Tasks and goals grouped by effective personal focus role (`GET /planning/by-role`).
@immutable
class RolePlanningBucket {
  const RolePlanningBucket({
    required this.roleKey,
    required this.tasks,
    required this.goals,
    this.userRole,
  });

  factory RolePlanningBucket.fromJson(Map<String, dynamic> json) {
    return RolePlanningBucket(
      roleKey: '${json['role_key'] ?? ''}',
      userRole: json['user_role'] is Map
          ? UserRole.fromJson(
              Map<String, dynamic>.from(json['user_role'] as Map),
            )
          : null,
      tasks: parseJsonList<TaskSummary>(json['tasks'], TaskSummary.fromJson),
      goals: parseJsonList<GoalSummary>(json['goals'], GoalSummary.fromJson),
    );
  }

  final String roleKey;
  final UserRole? userRole;
  final List<TaskSummary> tasks;
  final List<GoalSummary> goals;
}

/// Task progress rollup shared by Cycles and Milestones.
@immutable
class PlanningRollup {
  const PlanningRollup({
    required this.totalTasks,
    required this.completedTasks,
    required this.inProgressTasks,
    required this.completionPercent,
  });

  factory PlanningRollup.fromJson(Map<String, dynamic> json) {
    return PlanningRollup(
      totalTasks: _optInt(json['total_tasks']) ?? 0,
      completedTasks: _optInt(json['completed_tasks']) ?? 0,
      inProgressTasks: _optInt(json['in_progress_tasks']) ?? 0,
      completionPercent: _optDouble(json['completion_percent']) ?? 0.0,
    );
  }

  final int totalTasks;
  final int completedTasks;
  final int inProgressTasks;
  final double completionPercent;
}

/// Sprint / Cycle header with task rollup.
@immutable
class Cycle {
  const Cycle({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.state,
    required this.rollup,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
    this.description,
  });

  factory Cycle.fromJson(Map<String, dynamic> json) {
    return Cycle(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      name: '${json['name'] ?? ''}',
      description: _optString(json['description']),
      startDate: '${json['start_date'] ?? ''}',
      endDate: '${json['end_date'] ?? ''}',
      state: '${json['state'] ?? 'planned'}',
      rollup: json['rollup'] is Map
          ? PlanningRollup.fromJson(
              Map<String, dynamic>.from(json['rollup'] as Map),
            )
          : const PlanningRollup(
              totalTasks: 0,
              completedTasks: 0,
              inProgressTasks: 0,
              completionPercent: 0,
            ),
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String name;
  final String? description;
  final String startDate;
  final String endDate;
  final String state;
  final PlanningRollup rollup;
  final String createdAt;
  final String updatedAt;
}

/// Module / Milestone header with task rollup.
@immutable
class Milestone {
  const Milestone({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.targetDate,
    required this.state,
    required this.rollup,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
    this.description,
  });

  factory Milestone.fromJson(Map<String, dynamic> json) {
    return Milestone(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      name: '${json['name'] ?? ''}',
      description: _optString(json['description']),
      targetDate: '${json['target_date'] ?? ''}',
      state: '${json['state'] ?? 'open'}',
      rollup: json['rollup'] is Map
          ? PlanningRollup.fromJson(
              Map<String, dynamic>.from(json['rollup'] as Map),
            )
          : const PlanningRollup(
              totalTasks: 0,
              completedTasks: 0,
              inProgressTasks: 0,
              completionPercent: 0,
            ),
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String name;
  final String? description;
  final String targetDate;
  final String state;
  final PlanningRollup rollup;
  final String createdAt;
  final String updatedAt;
}

/// Supported saved view presentation layouts.
enum SavedViewType {
  list('list'),
  board('board'),
  calendar('calendar'),
  timeline('timeline');

  const SavedViewType(this.value);
  final String value;

  static SavedViewType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'board':
        return SavedViewType.board;
      case 'calendar':
        return SavedViewType.calendar;
      case 'timeline':
        return SavedViewType.timeline;
      default:
        return SavedViewType.list;
    }
  }
}

/// Saved view header metadata.
@immutable
class SavedViewHeader {
  const SavedViewHeader({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.viewType,
    required this.schemaName,
    required this.schemaVersion,
    required this.createdByActorType,
    required this.createdByActorId,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
  });

  factory SavedViewHeader.fromJson(Map<String, dynamic> json) {
    return SavedViewHeader(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      name: '${json['name'] ?? ''}',
      viewType: SavedViewType.parse(json['view_type'] as String?),
      schemaName: '${json['schema_name'] ?? ''}',
      schemaVersion: _optInt(json['schema_version']) ?? 1,
      createdByActorType: ActorType.parse(
        json['created_by_actor_type'] as String?,
      ),
      createdByActorId: '${json['created_by_actor_id'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String name;
  final SavedViewType viewType;
  final String schemaName;
  final int schemaVersion;
  final ActorType createdByActorType;
  final String createdByActorId;
  final String createdAt;
  final String updatedAt;
}

/// Saved view header plus CouchDB query preset `spec`.
@immutable
class SavedViewDetail {
  const SavedViewDetail({
    required this.header,
    required this.spec,
  });

  factory SavedViewDetail.fromJson(Map<String, dynamic> json) {
    return SavedViewDetail(
      header: SavedViewHeader.fromJson(json),
      spec: json['spec'] is Map
          ? Map<String, dynamic>.unmodifiable(
              Map<String, dynamic>.from(json['spec'] as Map),
            )
          : const <String, dynamic>{},
    );
  }

  final SavedViewHeader header;
  final Map<String, dynamic> spec;
}

/// One column in an executed `board` saved view.
@immutable
class BoardColumn {
  const BoardColumn({
    required this.key,
    required this.label,
    required this.count,
    required this.items,
  });

  factory BoardColumn.fromJson(Map<String, dynamic> json) {
    return BoardColumn(
      key: '${json['key'] ?? ''}',
      label: '${json['label'] ?? ''}',
      count: _optInt(json['count']) ?? 0,
      items: parseJsonList<TaskSummary>(json['items'], TaskSummary.fromJson),
    );
  }

  final String key;
  final String label;
  final int count;
  final List<TaskSummary> items;
}

/// One dated bucket in an executed `calendar` saved view.
@immutable
class CalendarBucket {
  const CalendarBucket({
    required this.date,
    required this.items,
  });

  factory CalendarBucket.fromJson(Map<String, dynamic> json) {
    return CalendarBucket(
      date: '${json['date'] ?? ''}',
      items: parseJsonList<TaskSummary>(json['items'], TaskSummary.fromJson),
    );
  }

  final String date;
  final List<TaskSummary> items;
}

/// One span item in an executed `timeline` saved view.
@immutable
class TimelineItem {
  const TimelineItem({
    required this.task,
    this.startDate,
    this.endDate,
  });

  factory TimelineItem.fromJson(Map<String, dynamic> json) {
    return TimelineItem(
      task: TaskSummary.fromJson(requireJsonMap(json['task'], 'task')),
      startDate: _optString(json['start_date']),
      endDate: _optString(json['end_date']),
    );
  }

  final TaskSummary task;
  final String? startDate;
  final String? endDate;
}

/// Discriminated result returned by `GET /workspaces/{ws}/views/{id}/execute`.
sealed class SavedViewExecution {
  const SavedViewExecution({
    required this.viewId,
    required this.workspaceId,
    required this.name,
    required this.totalCount,
    required this.viewType,
  });

  factory SavedViewExecution.fromJson(Map<String, dynamic> json) {
    final SavedViewType type = SavedViewType.parse(json['view_type'] as String?);
    final String viewId = '${json['view_id'] ?? ''}';
    final String workspaceId = '${json['workspace_id'] ?? ''}';
    final String name = '${json['name'] ?? ''}';
    final int totalCount = _optInt(json['total_count']) ?? 0;

    switch (type) {
      case SavedViewType.list:
        return ListSavedViewExecution(
          viewId: viewId,
          workspaceId: workspaceId,
          name: name,
          totalCount: totalCount,
          items: parseJsonList<TaskSummary>(
            json['items'],
            TaskSummary.fromJson,
          ),
          nextCursor: _optString(json['next_cursor']),
          hasMore: json['has_more'] == true,
        );
      case SavedViewType.board:
        return BoardSavedViewExecution(
          viewId: viewId,
          workspaceId: workspaceId,
          name: name,
          totalCount: totalCount,
          groupBy: '${json['group_by'] ?? 'status'}',
          columns: parseJsonList<BoardColumn>(
            json['columns'],
            BoardColumn.fromJson,
          ),
        );
      case SavedViewType.calendar:
        return CalendarSavedViewExecution(
          viewId: viewId,
          workspaceId: workspaceId,
          name: name,
          totalCount: totalCount,
          dateField: '${json['date_field'] ?? 'due_date'}',
          buckets: parseJsonList<CalendarBucket>(
            json['buckets'],
            CalendarBucket.fromJson,
          ),
          undated: parseJsonList<TaskSummary>(
            json['undated'],
            TaskSummary.fromJson,
          ),
        );
      case SavedViewType.timeline:
        return TimelineSavedViewExecution(
          viewId: viewId,
          workspaceId: workspaceId,
          name: name,
          totalCount: totalCount,
          items: parseJsonList<TimelineItem>(
            json['items'],
            TimelineItem.fromJson,
          ),
          unscheduled: parseJsonList<TaskSummary>(
            json['unscheduled'],
            TaskSummary.fromJson,
          ),
        );
    }
  }

  final String viewId;
  final String workspaceId;
  final String name;
  final int totalCount;
  final SavedViewType viewType;
}

final class ListSavedViewExecution extends SavedViewExecution {
  const ListSavedViewExecution({
    required super.viewId,
    required super.workspaceId,
    required super.name,
    required super.totalCount,
    required this.items,
    required this.hasMore,
    this.nextCursor,
  }) : super(viewType: SavedViewType.list);

  final List<TaskSummary> items;
  final String? nextCursor;
  final bool hasMore;
}

final class BoardSavedViewExecution extends SavedViewExecution {
  const BoardSavedViewExecution({
    required super.viewId,
    required super.workspaceId,
    required super.name,
    required super.totalCount,
    required this.groupBy,
    required this.columns,
  }) : super(viewType: SavedViewType.board);

  final String groupBy;
  final List<BoardColumn> columns;
}

final class CalendarSavedViewExecution extends SavedViewExecution {
  const CalendarSavedViewExecution({
    required super.viewId,
    required super.workspaceId,
    required super.name,
    required super.totalCount,
    required this.dateField,
    required this.buckets,
    required this.undated,
  }) : super(viewType: SavedViewType.calendar);

  final String dateField;
  final List<CalendarBucket> buckets;
  final List<TaskSummary> undated;
}

final class TimelineSavedViewExecution extends SavedViewExecution {
  const TimelineSavedViewExecution({
    required super.viewId,
    required super.workspaceId,
    required super.name,
    required super.totalCount,
    required this.items,
    required this.unscheduled,
  }) : super(viewType: SavedViewType.timeline);

  final List<TimelineItem> items;
  final List<TaskSummary> unscheduled;
}

/// Registered workspace AI agent metadata (T2.16.A).
@immutable
class WorkspaceAgent {
  const WorkspaceAgent({
    required this.agentId,
    required this.workspaceId,
    required this.name,
    required this.ownerUserUuidId,
    required this.memberRole,
    required this.isRevoked,
    required this.createdAt,
    this.revokedAt,
  });

  factory WorkspaceAgent.fromJson(Map<String, dynamic> json) {
    return WorkspaceAgent(
      agentId: '${json['agent_id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      ownerUserUuidId: '${json['owner_user_uuid_id'] ?? ''}',
      memberRole: WorkspaceMemberRole.parse(json['member_role'] as String?),
      isRevoked: json['is_revoked'] == true,
      revokedAt: _optString(json['revoked_at']),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String agentId;
  final String workspaceId;
  final String name;
  final String ownerUserUuidId;
  final WorkspaceMemberRole memberRole;
  final bool isRevoked;
  final String? revokedAt;
  final String createdAt;
}

/// One-time response when registering or rotating a workspace agent token.
@immutable
class IssuedWorkspaceAgent {
  const IssuedWorkspaceAgent({
    required this.agent,
    required this.agentToken,
  });

  factory IssuedWorkspaceAgent.fromJson(Map<String, dynamic> json) {
    return IssuedWorkspaceAgent(
      agent: WorkspaceAgent.fromJson(requireJsonMap(json['agent'], 'agent')),
      agentToken: '${json['agent_token'] ?? ''}',
    );
  }

  final WorkspaceAgent agent;
  final String agentToken;
}

/// Public-safe workspace webhook view.
@immutable
class WorkspaceWebhook {
  const WorkspaceWebhook({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.url,
    required this.events,
    required this.isActive,
    required this.createdByUserUuidId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory WorkspaceWebhook.fromJson(Map<String, dynamic> json) {
    final Object? rawEvents = json['events'];
    return WorkspaceWebhook(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      url: '${json['url'] ?? ''}',
      events: rawEvents is List
          ? List<String>.unmodifiable(rawEvents.map((Object? e) => '$e'))
          : const <String>[],
      isActive: json['is_active'] == true,
      createdByUserUuidId: '${json['created_by_user_uuid_id'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String name;
  final String url;
  final List<String> events;
  final bool isActive;
  final String createdByUserUuidId;
  final String createdAt;
  final String updatedAt;
}

/// One-time creation payload returning the HMAC signing secret.
@immutable
class CreatedWorkspaceWebhook {
  const CreatedWorkspaceWebhook({
    required this.webhook,
    required this.signingSecret,
  });

  factory CreatedWorkspaceWebhook.fromJson(Map<String, dynamic> json) {
    return CreatedWorkspaceWebhook(
      webhook: WorkspaceWebhook.fromJson(
        requireJsonMap(json['webhook'], 'webhook'),
      ),
      signingSecret: '${json['signing_secret'] ?? ''}',
    );
  }

  final WorkspaceWebhook webhook;
  final String signingSecret;
}

/// Recorded webhook delivery attempt summary.
@immutable
class WebhookDeliveryRecord {
  const WebhookDeliveryRecord({
    required this.id,
    required this.webhookId,
    required this.workspaceId,
    required this.eventId,
    required this.eventType,
    required this.attemptCount,
    required this.status,
    required this.deliveredAt,
    this.responseStatus,
    this.errorMessage,
  });

  factory WebhookDeliveryRecord.fromJson(Map<String, dynamic> json) {
    return WebhookDeliveryRecord(
      id: '${json['id'] ?? ''}',
      webhookId: '${json['webhook_id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      eventId: '${json['event_id'] ?? ''}',
      eventType: '${json['event_type'] ?? ''}',
      attemptCount: _optInt(json['attempt_count']) ?? 0,
      status: '${json['status'] ?? ''}',
      responseStatus: _optInt(json['response_status']),
      errorMessage: _optString(json['error_message']),
      deliveredAt: '${json['delivered_at'] ?? ''}',
    );
  }

  final String id;
  final String webhookId;
  final String workspaceId;
  final String eventId;
  final String eventType;
  final int attemptCount;
  final String status;
  final int? responseStatus;
  final String? errorMessage;
  final String deliveredAt;
}

String? _optString(Object? value) {
  if (value == null) {
    return null;
  }
  final String text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int? _optInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

double? _optDouble(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}
