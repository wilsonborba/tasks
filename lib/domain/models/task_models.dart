/// Domain models for tasks, subtasks, smart views, attachments, public share
/// projections, assignees, dependencies, comments, and activity logs.
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';

/// Polymorphic actor kind performing or assigned to an operation (T2.16.B).
enum ActorType {
  human('human'),
  agent('agent'),
  app('app');

  const ActorType(this.value);
  final String value;

  static ActorType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'agent':
        return ActorType.agent;
      case 'app':
        return ActorType.app;
      default:
        return ActorType.human;
    }
  }
}

/// Polymorphic actor attribution attached to tasks, comments, and activity.
@immutable
class Actor {
  const Actor({
    required this.actorType,
    required this.actorId,
    this.onBehalfOfUserUuidId,
  });

  factory Actor.fromJson(Map<String, dynamic> json) {
    return Actor(
      actorType: ActorType.parse(json['actor_type'] as String?),
      actorId: '${json['actor_id'] ?? ''}',
      onBehalfOfUserUuidId: _optString(json['on_behalf_of_user_uuid_id']),
    );
  }

  final ActorType actorType;
  final String actorId;
  final String? onBehalfOfUserUuidId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'actor_type': actorType.value,
        'actor_id': actorId,
        if (onBehalfOfUserUuidId != null)
          'on_behalf_of_user_uuid_id': onBehalfOfUserUuidId,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Actor &&
        other.actorType == actorType &&
        other.actorId == actorId &&
        other.onBehalfOfUserUuidId == onBehalfOfUserUuidId;
  }

  @override
  int get hashCode => Object.hash(actorType, actorId, onBehalfOfUserUuidId);
}

/// Fixed 5 core statuses enforced across the entire Tasks platform (T2.7.C).
enum TaskStatus {
  idea('idea'),
  todo('todo'),
  inProgress('in_progress'),
  completed('completed'),
  cancelled('cancelled');

  const TaskStatus(this.value);
  final String value;

  bool get isClosed =>
      this == TaskStatus.completed || this == TaskStatus.cancelled;

  static TaskStatus parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'idea':
        return TaskStatus.idea;
      case 'in_progress':
        return TaskStatus.inProgress;
      case 'completed':
        return TaskStatus.completed;
      case 'cancelled':
      case 'canceled':
        return TaskStatus.cancelled;
      default:
        return TaskStatus.todo;
    }
  }
}

/// Progressive disclosure mode on a single unified task model (T2.7.E).
enum TaskKind {
  todo('todo'),
  workItem('work_item');

  const TaskKind(this.value);
  final String value;

  static TaskKind parse(String? raw) {
    return raw?.trim().toLowerCase() == 'work_item'
        ? TaskKind.workItem
        : TaskKind.todo;
  }
}

/// Supported planning horizon scopes (T2.20.B).
enum TaskHorizon {
  day('day'),
  week('week'),
  month('month'),
  quarter('quarter'),
  semester('semester'),
  year('year');

  const TaskHorizon(this.value);
  final String value;

  static TaskHorizon? parseNullable(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'day':
        return TaskHorizon.day;
      case 'week':
        return TaskHorizon.week;
      case 'month':
        return TaskHorizon.month;
      case 'quarter':
        return TaskHorizon.quarter;
      case 'semester':
        return TaskHorizon.semester;
      case 'year':
        return TaskHorizon.year;
      default:
        return null;
    }
  }
}

/// Built-in Microsoft To Do smart view modes (T2.7.A).
enum SmartView {
  all('all'),
  myDay('my_day'),
  important('important'),
  planned('planned'),
  assignedToMe('assigned_to_me'),
  inbox('inbox'),
  completed('completed');

  const SmartView(this.value);
  final String value;

  static SmartView parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'my_day':
        return SmartView.myDay;
      case 'important':
        return SmartView.important;
      case 'planned':
        return SmartView.planned;
      case 'assigned_to_me':
        return SmartView.assignedToMe;
      case 'inbox':
        return SmartView.inbox;
      case 'completed':
        return SmartView.completed;
      default:
        return SmartView.all;
    }
  }
}

/// Task dependency relation kind (`blocks`, `blocked_by`, `relates_to`,
/// `duplicates`).
enum TaskLinkType {
  blocks('blocks'),
  blockedBy('blocked_by'),
  relatesTo('relates_to'),
  duplicates('duplicates');

  const TaskLinkType(this.value);
  final String value;

  static TaskLinkType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'blocks':
        return TaskLinkType.blocks;
      case 'blocked_by':
        return TaskLinkType.blockedBy;
      case 'duplicates':
        return TaskLinkType.duplicates;
      default:
        return TaskLinkType.relatesTo;
    }
  }
}

/// Checklist entry stored inside the validated CouchDB `task_payload` document.
@immutable
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.title,
    required this.completed,
  });

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      completed: json['completed'] == true,
    );
  }

  final String id;
  final String title;
  final bool completed;

  ChecklistItem copyWith({String? id, String? title, bool? completed}) {
    return ChecklistItem(
      id: id ?? this.id,
      title: title ?? this.title,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'completed': completed,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ChecklistItem &&
        other.id == id &&
        other.title == title &&
        other.completed == completed;
  }

  @override
  int get hashCode => Object.hash(id, title, completed);
}

/// Thin card projection returned on list and smart-view endpoints.
@immutable
class TaskSummary {
  const TaskSummary({
    required this.id,
    required this.workspaceId,
    required this.title,
    required this.ownerAppId,
    required this.createdViaAppId,
    required this.actor,
    required this.taskKind,
    required this.status,
    required this.priority,
    required this.isImportant,
    required this.position,
    required this.visibility,
    required this.revision,
    required this.hasBody,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
    this.listId,
    this.parentTaskId,
    this.taskKey,
    this.workflowFlagId,
    this.myDayDate,
    this.horizon,
    this.horizonKey,
    this.startDate,
    this.dueDate,
    this.nextDueAt,
    this.schemaName,
    this.schemaVersion,
    this.completedAt,
  });

  factory TaskSummary.fromJson(Map<String, dynamic> json) {
    return TaskSummary(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      listId: _optString(json['list_id']),
      parentTaskId: _optString(json['parent_task_id']),
      taskKey: _optString(json['task_key']),
      title: '${json['title'] ?? ''}',
      ownerAppId: '${json['owner_app_id'] ?? 'tasks'}',
      createdViaAppId: '${json['created_via_app_id'] ?? 'tasks'}',
      actor: Actor.fromJson(json),
      taskKind: TaskKind.parse(json['task_kind'] as String?),
      status: TaskStatus.parse(json['status'] as String?),
      workflowFlagId: _optString(json['workflow_flag_id']),
      priority: _optInt(json['priority']) ?? 0,
      isImportant: json['is_important'] == true,
      myDayDate: _optString(json['my_day_date']),
      horizon: TaskHorizon.parseNullable(json['horizon'] as String?),
      horizonKey: _optString(json['horizon_key']),
      startDate: _optString(json['start_date']),
      dueDate: _optString(json['due_date']),
      nextDueAt: _optString(json['next_due_at']),
      position: _optInt(json['position']) ?? 0,
      visibility: '${json['visibility'] ?? 'private'}',
      revision: _optInt(json['revision']) ?? 1,
      hasBody: json['has_body'] == true,
      schemaName: _optString(json['schema_name']),
      schemaVersion: _optInt(json['schema_version']),
      completedAt: _optString(json['completed_at']),
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String? listId;
  final String? parentTaskId;
  final String? taskKey;
  final String title;
  final String ownerAppId;
  final String createdViaAppId;
  final Actor actor;
  final TaskKind taskKind;
  final TaskStatus status;
  final String? workflowFlagId;
  final int priority;
  final bool isImportant;
  final String? myDayDate;
  final TaskHorizon? horizon;
  final String? horizonKey;
  final String? startDate;
  final String? dueDate;
  final String? nextDueAt;
  final int position;
  final String visibility;
  final int revision;
  final bool hasBody;
  final String? schemaName;
  final int? schemaVersion;
  final String? completedAt;
  final String createdAt;
  final String updatedAt;

  bool get isSubtask => parentTaskId != null && parentTaskId!.isNotEmpty;
  bool get isPublic => visibility == 'public';
  bool get isCompleted => status == TaskStatus.completed;

  TaskSummary copyWithContainer({
    String? workspaceId,
    String? projectId,
    bool clearProjectId = false,
    String? listId,
    bool clearListId = false,
  }) {
    return TaskSummary(
      id: id,
      workspaceId: workspaceId ?? this.workspaceId,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      listId: clearListId ? null : (listId ?? this.listId),
      parentTaskId: parentTaskId,
      taskKey: taskKey,
      title: title,
      ownerAppId: ownerAppId,
      createdViaAppId: createdViaAppId,
      actor: actor,
      taskKind: taskKind,
      status: status,
      workflowFlagId: workflowFlagId,
      priority: priority,
      isImportant: isImportant,
      myDayDate: myDayDate,
      horizon: horizon,
      horizonKey: horizonKey,
      startDate: startDate,
      dueDate: dueDate,
      nextDueAt: nextDueAt,
      position: position,
      visibility: visibility,
      revision: revision,
      hasBody: hasBody,
      schemaName: schemaName,
      schemaVersion: schemaVersion,
      completedAt: completedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'workspace_id': workspaceId,
        'project_id': projectId,
        'list_id': listId,
        'parent_task_id': parentTaskId,
        'task_key': taskKey,
        'title': title,
        'owner_app_id': ownerAppId,
        'created_via_app_id': createdViaAppId,
        'actor_type': actor.actorType.value,
        'actor_id': actor.actorId,
        'on_behalf_of_user_uuid_id': actor.onBehalfOfUserUuidId,
        'task_kind': taskKind.value,
        'status': status.value,
        'workflow_flag_id': workflowFlagId,
        'priority': priority,
        'is_important': isImportant,
        'my_day_date': myDayDate,
        'horizon': horizon?.value,
        'horizon_key': horizonKey,
        'start_date': startDate,
        'due_date': dueDate,
        'next_due_at': nextDueAt,
        'position': position,
        'visibility': visibility,
        'revision': revision,
        'has_body': hasBody,
        'schema_name': schemaName,
        'schema_version': schemaVersion,
        'completed_at': completedAt,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is TaskSummary &&
        other.id == id &&
        other.workspaceId == workspaceId &&
        other.projectId == projectId &&
        other.listId == listId &&
        other.parentTaskId == parentTaskId &&
        other.taskKey == taskKey &&
        other.title == title &&
        other.ownerAppId == ownerAppId &&
        other.createdViaAppId == createdViaAppId &&
        other.actor == actor &&
        other.taskKind == taskKind &&
        other.status == status &&
        other.workflowFlagId == workflowFlagId &&
        other.priority == priority &&
        other.isImportant == isImportant &&
        other.myDayDate == myDayDate &&
        other.horizon == horizon &&
        other.horizonKey == horizonKey &&
        other.startDate == startDate &&
        other.dueDate == dueDate &&
        other.nextDueAt == nextDueAt &&
        other.position == position &&
        other.visibility == visibility &&
        other.revision == revision &&
        other.hasBody == hasBody &&
        other.schemaName == schemaName &&
        other.schemaVersion == schemaVersion &&
        other.completedAt == completedAt &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        id,
        workspaceId,
        projectId,
        listId,
        parentTaskId,
        taskKey,
        title,
        ownerAppId,
        createdViaAppId,
        actor,
        taskKind,
        status,
        workflowFlagId,
        priority,
        isImportant,
        myDayDate,
        horizon,
        horizonKey,
        startDate,
        dueDate,
        nextDueAt,
        position,
        visibility,
        revision,
        hasBody,
        schemaName,
        schemaVersion,
        completedAt,
        createdAt,
        updatedAt,
      ]);
}

/// Full task representation hydrated with CouchDB body on `GET /tasks/{task_id}`.
@immutable
class TaskDetail {
  const TaskDetail({
    required this.summary,
    this.description,
    this.checklist = const <ChecklistItem>[],
    this.customFields,
  });

  factory TaskDetail.fromJson(Map<String, dynamic> json) {
    final Object? rawCustom = json['custom_fields'];
    return TaskDetail(
      summary: TaskSummary.fromJson(json),
      description: _optString(json['description']),
      checklist: parseJsonList<ChecklistItem>(
        json['checklist'],
        ChecklistItem.fromJson,
      ),
      customFields: rawCustom is Map
          ? Map<String, dynamic>.unmodifiable(
              Map<String, dynamic>.from(rawCustom),
            )
          : null,
    );
  }

  final TaskSummary summary;
  final String? description;
  final List<ChecklistItem> checklist;
  final Map<String, dynamic>? customFields;

  String get id => summary.id;
  String get title => summary.title;
  int get revision => summary.revision;

  TaskDetail copyWithSummary(TaskSummary nextSummary) => TaskDetail(
        summary: nextSummary,
        description: description,
        checklist: checklist,
        customFields: customFields,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...summary.toJson(),
        'description': description,
        'checklist': checklist.map((ChecklistItem c) => c.toJson()).toList(),
        if (customFields != null) 'custom_fields': customFields,
      };
}

/// Cursor-paginated slice of thin task card projections.
@immutable
class TaskPage {
  const TaskPage({
    required this.items,
    required this.hasMore,
    this.nextCursor,
    this.suggestions,
  });

  factory TaskPage.fromJson(Map<String, dynamic> json) {
    return TaskPage(
      items: parseJsonList<TaskSummary>(json['items'], TaskSummary.fromJson),
      nextCursor: _optString(json['next_cursor']),
      hasMore: json['has_more'] == true,
      suggestions: json['suggestions'] == null
          ? null
          : parseJsonList<TaskSummary>(
              json['suggestions'],
              TaskSummary.fromJson,
            ),
    );
  }

  final List<TaskSummary> items;
  final String? nextCursor;
  final bool hasMore;
  final List<TaskSummary>? suggestions;
}

/// Query parameters for `GET /tasks` and `GET /workspaces/{workspace_id}/tasks`.
@immutable
class TaskListQuery {
  const TaskListQuery({
    this.view,
    this.date,
    this.includeSuggestions = false,
    this.projectId,
    this.listId,
    this.parentTaskId,
    this.taskKind,
    this.status,
    this.workflowFlagId,
    this.tagId,
    this.horizon,
    this.horizonKey,
    this.cursor,
    this.limit,
  });

  final SmartView? view;
  final String? date;
  final bool includeSuggestions;
  final String? projectId;
  final String? listId;
  final String? parentTaskId;
  final TaskKind? taskKind;
  final TaskStatus? status;
  final String? workflowFlagId;
  final String? tagId;
  final TaskHorizon? horizon;
  final String? horizonKey;
  final String? cursor;
  final int? limit;

  Map<String, String> toQueryParameters() => <String, String>{
        if (view != null) 'view': view!.value,
        'date': ?date,
        if (includeSuggestions) 'include_suggestions': 'true',
        'project_id': ?projectId,
        'list_id': ?listId,
        'parent_task_id': ?parentTaskId,
        if (taskKind != null) 'task_kind': taskKind!.value,
        if (status != null) 'status': status!.value,
        'workflow_flag_id': ?workflowFlagId,
        'tag_id': ?tagId,
        if (horizon != null) 'horizon': horizon!.value,
        'horizon_key': ?horizonKey,
        'cursor': ?cursor,
        if (limit != null) 'limit': '$limit',
      };
}

/// Request payload for `POST /workspaces/{workspace_id}/tasks`.
@immutable
class CreateTaskRequest {
  const CreateTaskRequest({
    required this.title,
    this.projectId,
    this.listId,
    this.parentTaskId,
    this.taskKind,
    this.status,
    this.workflowFlagId,
    this.priority,
    this.isImportant,
    this.myDayDate,
    this.horizon,
    this.horizonKey,
    this.startDate,
    this.dueDate,
    this.position,
    this.description,
    this.checklist,
    this.customFields,
  });

  final String title;
  final String? projectId;
  final String? listId;
  final String? parentTaskId;
  final TaskKind? taskKind;
  final TaskStatus? status;
  final String? workflowFlagId;
  final int? priority;
  final bool? isImportant;
  final String? myDayDate;
  final TaskHorizon? horizon;
  final String? horizonKey;
  final String? startDate;
  final String? dueDate;
  final int? position;
  final String? description;
  final List<ChecklistItem>? checklist;
  final Map<String, dynamic>? customFields;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        if (projectId != null) 'project_id': projectId,
        if (listId != null) 'list_id': listId,
        if (parentTaskId != null) 'parent_task_id': parentTaskId,
        if (taskKind != null) 'task_kind': taskKind!.value,
        if (status != null) 'status': status!.value,
        if (workflowFlagId != null) 'workflow_flag_id': workflowFlagId,
        if (priority != null) 'priority': priority,
        if (isImportant != null) 'is_important': isImportant,
        if (myDayDate != null) 'my_day_date': myDayDate,
        if (horizon != null) 'horizon': horizon!.value,
        if (horizonKey != null) 'horizon_key': horizonKey,
        if (startDate != null) 'start_date': startDate,
        if (dueDate != null) 'due_date': dueDate,
        if (position != null) 'position': position,
        if (description != null) 'description': description,
        if (checklist != null)
          'checklist': checklist!.map((ChecklistItem i) => i.toJson()).toList(),
        if (customFields != null) 'custom_fields': customFields,
      };
}

/// Request payload for `PATCH /tasks/{task_id}` supporting optimistic
/// concurrency (`revision`) and explicit null clearing via [PatchValue].
@immutable
class UpdateTaskRequest {
  const UpdateTaskRequest({
    this.workspaceId,
    this.title,
    this.projectId = const PatchValue<String>.absent(),
    this.listId = const PatchValue<String>.absent(),
    this.parentTaskId = const PatchValue<String>.absent(),
    this.taskKind,
    this.status,
    this.workflowFlagId = const PatchValue<String>.absent(),
    this.priority,
    this.isImportant,
    this.myDayDate = const PatchValue<String>.absent(),
    this.horizon = const PatchValue<TaskHorizon>.absent(),
    this.horizonKey = const PatchValue<String>.absent(),
    this.startDate = const PatchValue<String>.absent(),
    this.dueDate = const PatchValue<String>.absent(),
    this.position,
    this.description = const PatchValue<String>.absent(),
    this.checklist,
    this.customFields = const PatchValue<Map<String, dynamic>>.absent(),
    this.revision,
  });

  final String? workspaceId;
  final String? title;
  final PatchValue<String> projectId;
  final PatchValue<String> listId;
  final PatchValue<String> parentTaskId;
  final TaskKind? taskKind;
  final TaskStatus? status;
  final PatchValue<String> workflowFlagId;
  final int? priority;
  final bool? isImportant;
  final PatchValue<String> myDayDate;
  final PatchValue<TaskHorizon> horizon;
  final PatchValue<String> horizonKey;
  final PatchValue<String> startDate;
  final PatchValue<String> dueDate;
  final int? position;
  final PatchValue<String> description;
  final List<ChecklistItem>? checklist;
  final PatchValue<Map<String, dynamic>> customFields;
  final int? revision;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = <String, dynamic>{
      if (workspaceId != null) 'workspace_id': workspaceId,
      if (title != null) 'title': title,
      if (taskKind != null) 'task_kind': taskKind!.value,
      if (status != null) 'status': status!.value,
      if (priority != null) 'priority': priority,
      if (isImportant != null) 'is_important': isImportant,
      if (position != null) 'position': position,
      if (checklist != null)
        'checklist': checklist!.map((ChecklistItem i) => i.toJson()).toList(),
      if (revision != null) 'revision': revision,
    };
    projectId.applyTo(map, 'project_id');
    listId.applyTo(map, 'list_id');
    parentTaskId.applyTo(map, 'parent_task_id');
    workflowFlagId.applyTo(map, 'workflow_flag_id');
    myDayDate.applyTo(map, 'my_day_date');
    horizon.applyTo(map, 'horizon', (TaskHorizon h) => h.value);
    horizonKey.applyTo(map, 'horizon_key');
    startDate.applyTo(map, 'start_date');
    dueDate.applyTo(map, 'due_date');
    description.applyTo(map, 'description');
    customFields.applyTo(map, 'custom_fields');
    return map;
  }
}

/// Request payload for promoting a `todo` to a `work_item` or vice versa.
@immutable
class PromoteTaskRequest {
  const PromoteTaskRequest({
    this.targetKind,
    this.projectId,
    this.listId,
    this.workflowFlagId,
    this.customFields,
  });

  final TaskKind? targetKind;
  final String? projectId;
  final String? listId;
  final String? workflowFlagId;
  final Map<String, dynamic>? customFields;

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (targetKind != null) 'target_kind': targetKind!.value,
        if (projectId != null) 'project_id': projectId,
        if (listId != null) 'list_id': listId,
        if (workflowFlagId != null) 'workflow_flag_id': workflowFlagId,
        if (customFields != null) 'custom_fields': customFields,
      };
}

/// Public-safe attachment metadata (`fsm_key` stays server-side only).
@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.workspaceId,
    required this.filename,
    required this.contentType,
    required this.sizeBytes,
    required this.actor,
    required this.createdAt,
    this.taskId,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      taskId: _optString(json['task_id']),
      filename: '${json['filename'] ?? ''}',
      contentType: '${json['content_type'] ?? 'application/octet-stream'}',
      sizeBytes: _optInt(json['size_bytes']) ?? 0,
      actor: Actor.fromJson(json),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? taskId;
  final String filename;
  final String contentType;
  final int sizeBytes;
  final Actor actor;
  final String createdAt;
}

/// Minimal public-safe subtask card exposed only when opted in (T2.25).
@immutable
class PublicSubtaskView {
  const PublicSubtaskView({
    required this.title,
    required this.status,
    required this.isCompleted,
  });

  factory PublicSubtaskView.fromJson(Map<String, dynamic> json) {
    return PublicSubtaskView(
      title: '${json['title'] ?? ''}',
      status: TaskStatus.parse(json['status'] as String?),
      isCompleted: json['is_completed'] == true,
    );
  }

  final String title;
  final TaskStatus status;
  final bool isCompleted;
}

/// Strict minimal allowlist projection exposed by `GET /public/tasks/{id}`
/// and `GET /tasks/{task_id}/public-preview` (T2.25).
@immutable
class PublicTaskView {
  const PublicTaskView({
    required this.publicShareId,
    required this.title,
    required this.status,
    required this.updatedAt,
    this.dueDate,
    this.priority,
    this.workflowFlagName,
    this.tags,
    this.description,
    this.subtasks,
  });

  factory PublicTaskView.fromJson(Map<String, dynamic> json) {
    final Object? rawTags = json['tags'];
    return PublicTaskView(
      publicShareId: '${json['public_share_id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      status: TaskStatus.parse(json['status'] as String?),
      updatedAt: '${json['updated_at'] ?? ''}',
      dueDate: _optString(json['due_date']),
      priority: _optInt(json['priority']),
      workflowFlagName: _optString(json['workflow_flag_name']),
      tags: rawTags is List
          ? List<String>.unmodifiable(rawTags.map((Object? e) => '$e'))
          : null,
      description: _optString(json['description']),
      subtasks: json['subtasks'] == null
          ? null
          : parseJsonList<PublicSubtaskView>(
              json['subtasks'],
              PublicSubtaskView.fromJson,
            ),
    );
  }

  final String publicShareId;
  final String title;
  final TaskStatus status;
  final String updatedAt;
  final String? dueDate;
  final int? priority;
  final String? workflowFlagName;
  final List<String>? tags;
  final String? description;
  final List<PublicSubtaskView>? subtasks;
}

/// Visibility state returned by `PATCH /tasks/{task_id}/visibility` (T2.25).
@immutable
class TaskVisibilityState {
  const TaskVisibilityState({
    required this.taskId,
    required this.visibility,
    required this.publicIncludeDescription,
    required this.publicIncludeSubtasks,
    this.publicShareId,
    this.publicView,
  });

  factory TaskVisibilityState.fromJson(Map<String, dynamic> json) {
    return TaskVisibilityState(
      taskId: '${json['task_id'] ?? ''}',
      visibility: '${json['visibility'] ?? 'private'}',
      publicShareId: _optString(json['public_share_id']),
      publicIncludeDescription: json['public_include_description'] == true,
      publicIncludeSubtasks: json['public_include_subtasks'] == true,
      publicView: json['public_view'] is Map
          ? PublicTaskView.fromJson(
              Map<String, dynamic>.from(json['public_view'] as Map),
            )
          : null,
    );
  }

  final String taskId;
  final String visibility;
  final String? publicShareId;
  final bool publicIncludeDescription;
  final bool publicIncludeSubtasks;
  final PublicTaskView? publicView;

  bool get isPublic => visibility == 'public' && publicShareId != null;
}

/// Request payload for `PATCH /tasks/{task_id}/visibility`.
@immutable
class UpdateTaskVisibilityRequest {
  const UpdateTaskVisibilityRequest({
    this.visibility,
    this.confirmPublic,
    this.publicIncludeDescription,
    this.publicIncludeSubtasks,
  });

  final String? visibility;
  final bool? confirmPublic;
  final bool? publicIncludeDescription;
  final bool? publicIncludeSubtasks;

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (visibility != null) 'visibility': visibility,
        if (confirmPublic != null) 'confirm_public': confirmPublic,
        if (publicIncludeDescription != null)
          'public_include_description': publicIncludeDescription,
        if (publicIncludeSubtasks != null)
          'public_include_subtasks': publicIncludeSubtasks,
      };
}

/// Polymorphic task assignee (`human`, `agent`, or `app`).
@immutable
class TaskAssignee {
  const TaskAssignee({
    required this.taskId,
    required this.actor,
    required this.assignedAt,
  });

  factory TaskAssignee.fromJson(Map<String, dynamic> json) {
    return TaskAssignee(
      taskId: '${json['task_id'] ?? ''}',
      actor: Actor.fromJson(json),
      assignedAt: '${json['assigned_at'] ?? ''}',
    );
  }

  final String taskId;
  final Actor actor;
  final String assignedAt;
}

/// Task dependency edge (`blocks`, `blocked_by`, `relates_to`, `duplicates`).
@immutable
class TaskLink {
  const TaskLink({
    required this.sourceTaskId,
    required this.targetTaskId,
    required this.linkType,
    required this.createdAt,
  });

  factory TaskLink.fromJson(Map<String, dynamic> json) {
    return TaskLink(
      sourceTaskId: '${json['source_task_id'] ?? ''}',
      targetTaskId: '${json['target_task_id'] ?? ''}',
      linkType: TaskLinkType.parse(json['link_type'] as String?),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String sourceTaskId;
  final String targetTaskId;
  final TaskLinkType linkType;
  final String createdAt;
}

/// Task comment with actor attribution and optional mentions.
@immutable
class TaskComment {
  const TaskComment({
    required this.id,
    required this.workspaceId,
    required this.taskId,
    required this.actor,
    required this.body,
    required this.mentions,
    required this.schemaName,
    required this.schemaVersion,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskComment.fromJson(Map<String, dynamic> json) {
    final Object? rawMentions = json['mentions'];
    return TaskComment(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      taskId: '${json['task_id'] ?? ''}',
      actor: Actor.fromJson(json),
      body: '${json['body'] ?? ''}',
      mentions: rawMentions is List
          ? List<String>.unmodifiable(rawMentions.map((Object? e) => '$e'))
          : const <String>[],
      schemaName: '${json['schema_name'] ?? ''}',
      schemaVersion: _optInt(json['schema_version']) ?? 1,
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String taskId;
  final Actor actor;
  final String body;
  final List<String> mentions;
  final String schemaName;
  final int schemaVersion;
  final String createdAt;
  final String updatedAt;
}

/// Append-only audit entry in `activity_log`.
@immutable
class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.workspaceId,
    required this.eventType,
    required this.summary,
    required this.actor,
    required this.createdAt,
    this.taskId,
  });

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      taskId: _optString(json['task_id']),
      eventType: '${json['event_type'] ?? ''}',
      summary: '${json['summary'] ?? ''}',
      actor: Actor.fromJson(json),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? taskId;
  final String eventType;
  final String summary;
  final Actor actor;
  final String createdAt;
}

/// External resource link attaching a task to another Asodya application item.
@immutable
class LabeledExternalLink {
  const LabeledExternalLink({
    required this.id,
    required this.taskId,
    required this.sourceApp,
    required this.resourceType,
    required this.resourceId,
    required this.createdAt,
    this.label,
  });

  factory LabeledExternalLink.fromJson(Map<String, dynamic> json) {
    return LabeledExternalLink(
      id: '${json['id'] ?? ''}',
      taskId: '${json['task_id'] ?? ''}',
      sourceApp: '${json['source_app'] ?? ''}',
      resourceType: '${json['resource_type'] ?? ''}',
      resourceId: '${json['resource_id'] ?? ''}',
      label: _optString(json['label']),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String taskId;
  final String sourceApp;
  final String resourceType;
  final String resourceId;
  final String? label;
  final String createdAt;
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
