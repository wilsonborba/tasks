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
        other.isImportant == isImportant;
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
      );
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
