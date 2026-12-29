/// Domain models for synchronized `ai_task_drafts` review, edit, apply, and
/// discard flows (T2.12).
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';
import 'task_models.dart';

/// Lifecycle status of an AI task proposal draft.
enum DraftStatus {
  pendingReview('pending_review'),
  applied('applied'),
  discarded('discarded'),
  expired('expired');

  const DraftStatus(this.value);
  final String value;

  bool get isEditable => this == DraftStatus.pendingReview;

  static DraftStatus parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'applied':
        return DraftStatus.applied;
      case 'discarded':
        return DraftStatus.discarded;
      case 'expired':
        return DraftStatus.expired;
      default:
        return DraftStatus.pendingReview;
    }
  }
}

/// One proposed 1-level subtask stored inside a v3 AI draft item.
@immutable
class DraftSubtaskItem {
  const DraftSubtaskItem({
    required this.title,
    this.description,
    this.suggestedDueDate,
    this.priority,
    this.isImportant,
  });

  factory DraftSubtaskItem.fromJson(Map<String, dynamic> json) {
    return DraftSubtaskItem(
      title: '${json['title'] ?? ''}',
      description: _optString(json['description']),
      suggestedDueDate: _optString(json['suggested_due_date']),
      priority: _optInt(json['priority']),
      isImportant: json['is_important'] as bool?,
    );
  }

  final String title;
  final String? description;
  final String? suggestedDueDate;
  final int? priority;
  final bool? isImportant;

  DraftSubtaskItem copyWith({
    String? title,
    String? description,
    bool clearDescription = false,
    String? suggestedDueDate,
    bool clearSuggestedDueDate = false,
    int? priority,
    bool clearPriority = false,
    bool? isImportant,
  }) {
    return DraftSubtaskItem(
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      suggestedDueDate: clearSuggestedDueDate
          ? null
          : (suggestedDueDate ?? this.suggestedDueDate),
      priority: clearPriority ? null : (priority ?? this.priority),
      isImportant: isImportant ?? this.isImportant,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        if (description != null) 'description': description,
        if (suggestedDueDate != null) 'suggested_due_date': suggestedDueDate,
        if (priority != null) 'priority': priority,
        if (isImportant != null) 'is_important': isImportant,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DraftSubtaskItem &&
        other.title == title &&
        other.description == description &&
        other.suggestedDueDate == suggestedDueDate &&
        other.priority == priority &&
        other.isImportant == isImportant;
  }

  @override
  int get hashCode => Object.hash(
        title,
        description,
        suggestedDueDate,
        priority,
        isImportant,
      );
}

/// One existing catalog entity suggested by deterministic semantic linking.
@immutable
class DraftLinkCandidate {
  const DraftLinkCandidate({
    required this.entityType,
    required this.entityId,
    required this.label,
    required this.score,
    this.workspaceId,
    this.projectId,
    this.listGroupId,
  });

  factory DraftLinkCandidate.fromJson(Map<String, dynamic> json) {
    return DraftLinkCandidate(
      entityType: '${json['entity_type'] ?? ''}',
      entityId: '${json['entity_id'] ?? ''}',
      label: '${json['label'] ?? ''}',
      score: _optDouble(json['score']) ?? 0.0,
      workspaceId: _optString(json['workspace_id']),
      projectId: _optString(json['project_id']),
      listGroupId: _optString(json['list_group_id']),
    );
  }

  final String entityType;
  final String entityId;
  final String label;
  final double score;
  final String? workspaceId;
  final String? projectId;
  final String? listGroupId;

  int get scorePercent => (score.clamp(0.0, 1.0) * 100).round();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'entity_type': entityType,
        'entity_id': entityId,
        'label': label,
        'score': score,
        if (workspaceId != null) 'workspace_id': workspaceId,
        if (projectId != null) 'project_id': projectId,
        if (listGroupId != null) 'list_group_id': listGroupId,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DraftLinkCandidate &&
        other.entityType == entityType &&
        other.entityId == entityId &&
        other.label == label &&
        other.score == score &&
        other.workspaceId == workspaceId &&
        other.projectId == projectId &&
        other.listGroupId == listGroupId;
  }

  @override
  int get hashCode => Object.hash(
        entityType,
        entityId,
        label,
        score,
        workspaceId,
        projectId,
        listGroupId,
      );
}

/// One proposed task item stored inside a schema-validated AI draft payload.
@immutable
class DraftTaskItem {
  const DraftTaskItem({
    required this.title,
    this.description,
    this.suggestedStartDate,
    this.suggestedDueDate,
    this.sourceExcerpt,
    this.confidence,
    this.priority,
    this.isImportant,
    this.subtasks = const <DraftSubtaskItem>[],
    this.targetWorkspaceId,
    this.targetProjectId,
    this.targetListId,
    this.targetListGroupId,
    this.targetParentTaskId,
    this.roleIds = const <String>[],
    this.goalIds = const <String>[],
    this.linkConfidence,
    this.linkReason,
    this.linkCandidates = const <DraftLinkCandidate>[],
  });

  factory DraftTaskItem.fromJson(Map<String, dynamic> json) {
    return DraftTaskItem(
      title: '${json['title'] ?? ''}',
      description: _optString(json['description']),
      suggestedStartDate: _optString(json['suggested_start_date']),
      suggestedDueDate: _optString(json['suggested_due_date']),
      sourceExcerpt: _optString(json['source_excerpt']),
      confidence: _optDouble(json['confidence']),
      priority: _optInt(json['priority']),
      isImportant: json['is_important'] as bool?,
      subtasks: parseJsonList<DraftSubtaskItem>(
        json['subtasks'],
        DraftSubtaskItem.fromJson,
      ),
      targetWorkspaceId: _optString(json['target_workspace_id']),
      targetProjectId: _optString(json['target_project_id']),
      targetListId: _optString(json['target_list_id']),
      targetListGroupId: _optString(json['target_list_group_id']),
      targetParentTaskId: _optString(json['target_parent_task_id']),
      roleIds: _optStringList(json['role_ids']),
      goalIds: _optStringList(json['goal_ids']),
      linkConfidence: _optDouble(json['link_confidence']),
      linkReason: _optString(json['link_reason']),
      linkCandidates: parseJsonList<DraftLinkCandidate>(
        json['link_candidates'],
        DraftLinkCandidate.fromJson,
      ),
    );
  }

  final String title;
  final String? description;
  final String? suggestedStartDate;
  final String? suggestedDueDate;
  final String? sourceExcerpt;
  final double? confidence;
  final int? priority;
  final bool? isImportant;
  final List<DraftSubtaskItem> subtasks;
  final String? targetWorkspaceId;
  final String? targetProjectId;
  final String? targetListId;
  final String? targetListGroupId;
  final String? targetParentTaskId;
  final List<String> roleIds;
  final List<String> goalIds;
  final double? linkConfidence;
  final String? linkReason;
  final List<DraftLinkCandidate> linkCandidates;

  bool get hasContainerAllocation =>
      (targetWorkspaceId != null && targetWorkspaceId!.isNotEmpty) ||
      (targetProjectId != null && targetProjectId!.isNotEmpty) ||
      (targetListId != null && targetListId!.isNotEmpty) ||
      (targetParentTaskId != null && targetParentTaskId!.isNotEmpty);

  bool get isAutoMatched =>
      hasContainerAllocation && (linkConfidence ?? 0.0) >= 0.72;

  bool get needsAllocation => !hasContainerAllocation;

  List<DraftLinkCandidate> get parentTaskCandidates => linkCandidates
      .where((DraftLinkCandidate c) => c.entityType == 'parent_task')
      .toList(growable: false);

  DraftTaskItem copyWith({
    String? title,
    String? description,
    bool clearDescription = false,
    String? suggestedStartDate,
    bool clearSuggestedStartDate = false,
    String? suggestedDueDate,
    bool clearSuggestedDueDate = false,
    String? sourceExcerpt,
    double? confidence,
    int? priority,
    bool clearPriority = false,
    bool? isImportant,
    List<DraftSubtaskItem>? subtasks,
    String? targetWorkspaceId,
    bool clearTargetWorkspaceId = false,
    String? targetProjectId,
    bool clearTargetProjectId = false,
    String? targetListId,
    bool clearTargetListId = false,
    String? targetListGroupId,
    bool clearTargetListGroupId = false,
    String? targetParentTaskId,
    bool clearTargetParentTaskId = false,
    List<String>? roleIds,
    List<String>? goalIds,
    double? linkConfidence,
    bool clearLinkConfidence = false,
    String? linkReason,
    bool clearLinkReason = false,
    List<DraftLinkCandidate>? linkCandidates,
  }) {
    return DraftTaskItem(
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      suggestedStartDate: clearSuggestedStartDate
          ? null
          : (suggestedStartDate ?? this.suggestedStartDate),
      suggestedDueDate: clearSuggestedDueDate
          ? null
          : (suggestedDueDate ?? this.suggestedDueDate),
      sourceExcerpt: sourceExcerpt ?? this.sourceExcerpt,
      confidence: confidence ?? this.confidence,
      priority: clearPriority ? null : (priority ?? this.priority),
      isImportant: isImportant ?? this.isImportant,
      subtasks: subtasks ?? this.subtasks,
      targetWorkspaceId: clearTargetWorkspaceId
          ? null
          : (targetWorkspaceId ?? this.targetWorkspaceId),
      targetProjectId: clearTargetProjectId
          ? null
          : (targetProjectId ?? this.targetProjectId),
      targetListId:
          clearTargetListId ? null : (targetListId ?? this.targetListId),
      targetListGroupId: clearTargetListGroupId
          ? null
          : (targetListGroupId ?? this.targetListGroupId),
      targetParentTaskId: clearTargetParentTaskId
          ? null
          : (targetParentTaskId ?? this.targetParentTaskId),
      roleIds: roleIds ?? this.roleIds,
      goalIds: goalIds ?? this.goalIds,
      linkConfidence: clearLinkConfidence
          ? null
          : (linkConfidence ?? this.linkConfidence),
      linkReason: clearLinkReason ? null : (linkReason ?? this.linkReason),
      linkCandidates: linkCandidates ?? this.linkCandidates,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        if (description != null) 'description': description,
        if (suggestedStartDate != null)
          'suggested_start_date': suggestedStartDate,
        if (suggestedDueDate != null) 'suggested_due_date': suggestedDueDate,
        if (sourceExcerpt != null) 'source_excerpt': sourceExcerpt,
        if (confidence != null) 'confidence': confidence,
        if (priority != null) 'priority': priority,
        if (isImportant != null) 'is_important': isImportant,
        if (subtasks.isNotEmpty)
          'subtasks':
              subtasks.map((DraftSubtaskItem s) => s.toJson()).toList(),
        if (targetWorkspaceId != null)
          'target_workspace_id': targetWorkspaceId,
        if (targetProjectId != null) 'target_project_id': targetProjectId,
        if (targetListId != null) 'target_list_id': targetListId,
        if (targetListGroupId != null)
          'target_list_group_id': targetListGroupId,
        if (targetParentTaskId != null)
          'target_parent_task_id': targetParentTaskId,
        if (roleIds.isNotEmpty) 'role_ids': roleIds,
        if (goalIds.isNotEmpty) 'goal_ids': goalIds,
        if (linkConfidence != null) 'link_confidence': linkConfidence,
        if (linkReason != null) 'link_reason': linkReason,
        if (linkCandidates.isNotEmpty)
          'link_candidates':
              linkCandidates.map((DraftLinkCandidate c) => c.toJson()).toList(),
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DraftTaskItem &&
        other.title == title &&
        other.description == description &&
        other.suggestedStartDate == suggestedStartDate &&
        other.suggestedDueDate == suggestedDueDate &&
        other.sourceExcerpt == sourceExcerpt &&
        other.confidence == confidence &&
        other.priority == priority &&
        other.isImportant == isImportant &&
        listEquals(other.subtasks, subtasks) &&
        other.targetWorkspaceId == targetWorkspaceId &&
        other.targetProjectId == targetProjectId &&
        other.targetListId == targetListId &&
        other.targetListGroupId == targetListGroupId &&
        other.targetParentTaskId == targetParentTaskId &&
        listEquals(other.roleIds, roleIds) &&
        listEquals(other.goalIds, goalIds) &&
        other.linkConfidence == linkConfidence &&
        other.linkReason == linkReason &&
        listEquals(other.linkCandidates, linkCandidates);
  }

  @override
  int get hashCode => Object.hash(
        title,
        description,
        suggestedStartDate,
        suggestedDueDate,
        sourceExcerpt,
        confidence,
        priority,
        isImportant,
        Object.hashAll(subtasks),
        targetWorkspaceId,
        targetProjectId,
        targetListId,
        targetListGroupId,
        targetParentTaskId,
        Object.hashAll(roleIds),
        Object.hashAll(goalIds),
        linkConfidence,
        linkReason,
        Object.hashAll(linkCandidates),
      );
}

/// Paginated task search result returned by `GET /tasks/search`.
@immutable
class TaskSearchItem {
  const TaskSearchItem({
    required this.id,
    required this.workspaceId,
    required this.workspaceName,
    required this.title,
    required this.status,
    required this.updatedAt,
    this.projectId,
    this.projectName,
    this.listId,
    this.listName,
    this.parentTaskId,
    this.dueDate,
  });

  factory TaskSearchItem.fromJson(Map<String, dynamic> json) {
    return TaskSearchItem(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      workspaceName: '${json['workspace_name'] ?? ''}',
      projectId: _optString(json['project_id']),
      projectName: _optString(json['project_name']),
      listId: _optString(json['list_id']),
      listName: _optString(json['list_name']),
      parentTaskId: _optString(json['parent_task_id']),
      title: '${json['title'] ?? ''}',
      status: TaskStatus.parse(json['status'] as String?),
      dueDate: _optString(json['due_date']),
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String workspaceName;
  final String? projectId;
  final String? projectName;
  final String? listId;
  final String? listName;
  final String? parentTaskId;
  final String title;
  final TaskStatus status;
  final String? dueDate;
  final String updatedAt;

  String get breadcrumb {
    final List<String> parts = <String>[
      if (workspaceName.trim().isNotEmpty) workspaceName.trim(),
      if (projectName != null && projectName!.trim().isNotEmpty)
        projectName!.trim(),
      if (listName != null && listName!.trim().isNotEmpty) listName!.trim(),
    ];
    return parts.join(' / ');
  }
}

/// Cursor-paginated response returned by `GET /tasks/search`.
@immutable
class TaskSearchPage {
  const TaskSearchPage({
    required this.items,
    this.nextCursor,
    this.hasMore = false,
  });

  factory TaskSearchPage.fromJson(Map<String, dynamic> json) {
    return TaskSearchPage(
      items: parseJsonList<TaskSearchItem>(
        json['items'],
        TaskSearchItem.fromJson,
      ),
      nextCursor: _optString(json['next_cursor']),
      hasMore: json['has_more'] as bool? ?? false,
    );
  }

  final List<TaskSearchItem> items;
  final String? nextCursor;
  final bool hasMore;
}

/// External resource link attaching a created task back to an originating note.
@immutable
class ExternalResourceLink {
  const ExternalResourceLink({
    required this.id,
    required this.taskId,
    required this.sourceApp,
    required this.resourceType,
    required this.resourceId,
    required this.createdAt,
  });

  factory ExternalResourceLink.fromJson(Map<String, dynamic> json) {
    return ExternalResourceLink(
      id: '${json['id'] ?? ''}',
      taskId: '${json['task_id'] ?? ''}',
      sourceApp: '${json['source_app'] ?? ''}',
      resourceType: '${json['resource_type'] ?? ''}',
      resourceId: '${json['resource_id'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String taskId;
  final String sourceApp;
  final String resourceType;
  final String resourceId;
  final String createdAt;
}

/// Operational header of an AI task draft.
@immutable
class AiDraftSummary {
  const AiDraftSummary({
    required this.id,
    required this.ownerAppId,
    required this.userUuidId,
    required this.status,
    required this.schemaName,
    required this.schemaVersion,
    required this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
    this.sourceNoteId,
  });

  factory AiDraftSummary.fromJson(Map<String, dynamic> json) {
    return AiDraftSummary(
      id: '${json['id'] ?? ''}',
      ownerAppId: '${json['owner_app_id'] ?? ''}',
      userUuidId: '${json['user_uuid_id'] ?? ''}',
      sourceNoteId: _optString(json['source_note_id']),
      status: DraftStatus.parse(json['status'] as String?),
      schemaName: '${json['schema_name'] ?? ''}',
      schemaVersion: _optInt(json['schema_version']) ?? 1,
      expiresAt: '${json['expires_at'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String ownerAppId;
  final String userUuidId;
  final String? sourceNoteId;
  final DraftStatus status;
  final String schemaName;
  final int schemaVersion;
  final String expiresAt;
  final String createdAt;
  final String updatedAt;
}

/// Hydrated AI draft detail combining operational header with proposal items.
@immutable
class AiDraftDetail {
  const AiDraftDetail({
    required this.summary,
    required this.draftKind,
    required this.modelId,
    required this.items,
    this.sourceExcerpt,
  });

  factory AiDraftDetail.fromJson(Map<String, dynamic> json) {
    return AiDraftDetail(
      summary: AiDraftSummary.fromJson(json),
      draftKind: '${json['draft_kind'] ?? 'simple_tasks'}',
      modelId: '${json['model_id'] ?? ''}',
      sourceExcerpt: _optString(json['source_excerpt']),
      items: parseJsonList<DraftTaskItem>(
        json['items'],
        DraftTaskItem.fromJson,
      ),
    );
  }

  final AiDraftSummary summary;
  final String draftKind;
  final String modelId;
  final String? sourceExcerpt;
  final List<DraftTaskItem> items;
}

/// Result returned when applying part or all of a pending draft into tasks.
@immutable
class ApplyDraftResult {
  const ApplyDraftResult({
    required this.draft,
    required this.createdTasks,
    required this.externalLinks,
  });

  factory ApplyDraftResult.fromJson(Map<String, dynamic> json) {
    return ApplyDraftResult(
      draft: AiDraftSummary.fromJson(requireJsonMap(json['draft'], 'draft')),
      createdTasks: parseJsonList<TaskDetail>(
        json['created_tasks'],
        TaskDetail.fromJson,
      ),
      externalLinks: parseJsonList<ExternalResourceLink>(
        json['external_links'],
        ExternalResourceLink.fromJson,
      ),
    );
  }

  final AiDraftSummary draft;
  final List<TaskDetail> createdTasks;
  final List<ExternalResourceLink> externalLinks;
}

/// Request payload for `POST /drafts`.
@immutable
class CreateDraftRequest {
  const CreateDraftRequest({
    required this.modelId,
    required this.items,
    this.draftKind = 'simple_tasks',
    this.sourceNoteId,
    this.sourceExcerpt,
  });

  final String draftKind;
  final String? sourceNoteId;
  final String modelId;
  final String? sourceExcerpt;
  final List<DraftTaskItem> items;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'draft_kind': draftKind,
        if (sourceNoteId != null) 'source_note_id': sourceNoteId,
        'model_id': modelId,
        if (sourceExcerpt != null) 'source_excerpt': sourceExcerpt,
        'items': items.map((DraftTaskItem i) => i.toJson()).toList(),
      };
}

/// Request payload for `PATCH /drafts/{draft_id}`.
@immutable
class UpdateDraftRequest {
  const UpdateDraftRequest({
    this.draftKind,
    this.modelId,
    this.sourceExcerpt = const PatchValue<String>.absent(),
    this.items,
  });

  final String? draftKind;
  final String? modelId;
  final PatchValue<String> sourceExcerpt;
  final List<DraftTaskItem>? items;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = <String, dynamic>{
      if (draftKind != null) 'draft_kind': draftKind,
      if (modelId != null) 'model_id': modelId,
      if (items != null)
        'items': items!.map((DraftTaskItem i) => i.toJson()).toList(),
    };
    sourceExcerpt.applyTo(map, 'source_excerpt');
    return map;
  }
}

/// Request payload for `POST /drafts/{draft_id}/apply`.
@immutable
class ApplyDraftRequest {
  const ApplyDraftRequest({
    this.workspaceId,
    this.listId,
    this.selectedIndices,
  });

  final String? workspaceId;
  final String? listId;
  final List<int>? selectedIndices;

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (workspaceId != null) 'workspace_id': workspaceId,
        if (listId != null) 'list_id': listId,
        if (selectedIndices != null) 'selected_indices': selectedIndices,
      };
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

List<String> _optStringList(Object? value) {
  if (value is! List) {
    return const <String>[];
  }
  final List<String> out = <String>[];
  for (final Object? entry in value) {
    final String? clean = _optString(entry);
    if (clean != null) {
      out.add(clean);
    }
  }
  return List<String>.unmodifiable(out);
}
