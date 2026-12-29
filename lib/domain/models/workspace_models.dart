/// Domain models for workspaces, RBAC members, invites, list groups, lists,
/// structured projects, sections, workflow flags, tags, and custom field schemas.
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';

/// Workspace ownership kind (`personal`, `app`, or `team`).
enum WorkspaceKind {
  personal('personal'),
  app('app'),
  team('team');

  const WorkspaceKind(this.value);
  final String value;

  static WorkspaceKind parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'personal':
        return WorkspaceKind.personal;
      case 'app':
        return WorkspaceKind.app;
      default:
        return WorkspaceKind.team;
    }
  }
}

/// Workspace RBAC role distinct from personal focus `user_roles` (Rule 25).
enum WorkspaceMemberRole {
  owner('owner'),
  admin('admin'),
  member('member'),
  viewer('viewer');

  const WorkspaceMemberRole(this.value);
  final String value;

  bool get canWrite =>
      this == WorkspaceMemberRole.owner ||
      this == WorkspaceMemberRole.admin ||
      this == WorkspaceMemberRole.member;

  bool get canManage =>
      this == WorkspaceMemberRole.owner || this == WorkspaceMemberRole.admin;

  static WorkspaceMemberRole parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'owner':
        return WorkspaceMemberRole.owner;
      case 'admin':
        return WorkspaceMemberRole.admin;
      case 'member':
        return WorkspaceMemberRole.member;
      default:
        return WorkspaceMemberRole.viewer;
    }
  }
}

/// Workspace record returned by `tasks_api` (`/workspaces`).
@immutable
class Workspace {
  const Workspace({
    required this.id,
    required this.slug,
    required this.name,
    required this.kind,
    required this.ownerAppId,
    required this.allowTasksAppWrites,
    required this.allowPublicTaskSharing,
    required this.visibility,
    required this.createdAt,
    required this.updatedAt,
    this.ownerUserUuidId,
  });

  factory Workspace.fromJson(Map<String, dynamic> json) {
    return Workspace(
      id: '${json['id'] ?? ''}',
      slug: '${json['slug'] ?? ''}',
      name: '${json['name'] ?? ''}',
      kind: WorkspaceKind.parse(json['kind'] as String?),
      ownerAppId: '${json['owner_app_id'] ?? 'tasks'}',
      ownerUserUuidId: _optString(json['owner_user_uuid_id']),
      allowTasksAppWrites: json['allow_tasks_app_writes'] == true,
      allowPublicTaskSharing: json['allow_public_task_sharing'] == true,
      visibility: '${json['visibility'] ?? 'private'}',
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String slug;
  final String name;
  final WorkspaceKind kind;
  final String ownerAppId;
  final String? ownerUserUuidId;
  final bool allowTasksAppWrites;
  final bool allowPublicTaskSharing;
  final String visibility;
  final String createdAt;
  final String updatedAt;

  bool get isAppBinding => kind == WorkspaceKind.app;
  bool get isPersonal => kind == WorkspaceKind.personal;
  bool get isTeam => kind == WorkspaceKind.team;

  /// Integration workspaces (`owner_app_id != 'tasks'` or `kind == 'app'`) and
  /// personal workspaces are required by Asodya apps and cannot be deleted by
  /// users or admins.
  bool get isIntegrationProtected =>
      isPersonal || isAppBinding || ownerAppId.trim().toLowerCase() != 'tasks';

  /// Only user-created Tasks workspaces can be deleted.
  bool get canDelete => !isIntegrationProtected;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'slug': slug,
        'name': name,
        'kind': kind.value,
        'owner_app_id': ownerAppId,
        'owner_user_uuid_id': ownerUserUuidId,
        'allow_tasks_app_writes': allowTasksAppWrites,
        'allow_public_task_sharing': allowPublicTaskSharing,
        'visibility': visibility,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Workspace &&
        other.id == id &&
        other.slug == slug &&
        other.name == name &&
        other.kind == kind &&
        other.ownerAppId == ownerAppId &&
        other.ownerUserUuidId == ownerUserUuidId &&
        other.allowTasksAppWrites == allowTasksAppWrites &&
        other.allowPublicTaskSharing == allowPublicTaskSharing &&
        other.visibility == visibility &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        slug,
        name,
        kind,
        ownerAppId,
        ownerUserUuidId,
        allowTasksAppWrites,
        allowPublicTaskSharing,
        visibility,
        createdAt,
        updatedAt,
      );
}

/// Request payload for `POST /workspaces`.
@immutable
class CreateWorkspaceRequest {
  const CreateWorkspaceRequest({
    required this.name,
    this.kind,
    this.ownerAppId,
    this.allowTasksAppWrites,
    this.allowPublicTaskSharing,
  });

  final String name;
  final WorkspaceKind? kind;
  final String? ownerAppId;
  final bool? allowTasksAppWrites;
  final bool? allowPublicTaskSharing;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        if (kind != null) 'kind': kind!.value,
        if (ownerAppId != null) 'owner_app_id': ownerAppId,
        if (allowTasksAppWrites != null)
          'allow_tasks_app_writes': allowTasksAppWrites,
        if (allowPublicTaskSharing != null)
          'allow_public_task_sharing': allowPublicTaskSharing,
      };
}

/// Request payload for `PATCH /workspaces/{workspace_id}`.
@immutable
class UpdateWorkspaceRequest {
  const UpdateWorkspaceRequest({
    this.name,
    this.allowTasksAppWrites,
    this.allowPublicTaskSharing,
    this.visibility,
  });

  final String? name;
  final bool? allowTasksAppWrites;
  final bool? allowPublicTaskSharing;
  final String? visibility;

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (name != null) 'name': name,
        if (allowTasksAppWrites != null)
          'allow_tasks_app_writes': allowTasksAppWrites,
        if (allowPublicTaskSharing != null)
          'allow_public_task_sharing': allowPublicTaskSharing,
        if (visibility != null) 'visibility': visibility,
      };
}

/// Workspace membership record with RBAC `member_role`.
@immutable
class WorkspaceMember {
  const WorkspaceMember({
    required this.workspaceId,
    required this.userUuidId,
    required this.memberRole,
    required this.createdAt,
  });

  factory WorkspaceMember.fromJson(Map<String, dynamic> json) {
    return WorkspaceMember(
      workspaceId: '${json['workspace_id'] ?? ''}',
      userUuidId: '${json['user_uuid_id'] ?? ''}',
      memberRole: WorkspaceMemberRole.parse(json['member_role'] as String?),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String workspaceId;
  final String userUuidId;
  final WorkspaceMemberRole memberRole;
  final String createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'workspace_id': workspaceId,
        'user_uuid_id': userUuidId,
        'member_role': memberRole.value,
        'created_at': createdAt,
      };
}

/// Public-safe invite metadata.
@immutable
class WorkspaceInvite {
  const WorkspaceInvite({
    required this.id,
    required this.workspaceId,
    required this.targetMemberRole,
    required this.createdByUserUuidId,
    required this.useCount,
    required this.createdAt,
    this.maxUses,
    this.expiresAt,
    this.revokedAt,
  });

  factory WorkspaceInvite.fromJson(Map<String, dynamic> json) {
    return WorkspaceInvite(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      targetMemberRole: WorkspaceMemberRole.parse(
        json['target_member_role'] as String?,
      ),
      createdByUserUuidId: '${json['created_by_user_uuid_id'] ?? ''}',
      maxUses: _optInt(json['max_uses']),
      useCount: _optInt(json['use_count']) ?? 0,
      expiresAt: _optString(json['expires_at']),
      revokedAt: _optString(json['revoked_at']),
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final WorkspaceMemberRole targetMemberRole;
  final String createdByUserUuidId;
  final int? maxUses;
  final int useCount;
  final String? expiresAt;
  final String? revokedAt;
  final String createdAt;
}

/// One-time invite creation response carrying the opaque `invite_token`.
@immutable
class CreatedWorkspaceInvite {
  const CreatedWorkspaceInvite({
    required this.invite,
    required this.inviteToken,
  });

  factory CreatedWorkspaceInvite.fromJson(Map<String, dynamic> json) {
    return CreatedWorkspaceInvite(
      invite: WorkspaceInvite.fromJson(
        requireJsonMap(json['invite'], 'invite'),
      ),
      inviteToken: '${json['invite_token'] ?? ''}',
    );
  }

  final WorkspaceInvite invite;
  final String inviteToken;
}

/// Result returned when an authenticated user accepts a workspace invite link.
@immutable
class AcceptedInvite {
  const AcceptedInvite({
    required this.workspace,
    required this.member,
  });

  factory AcceptedInvite.fromJson(Map<String, dynamic> json) {
    return AcceptedInvite(
      workspace: Workspace.fromJson(
        requireJsonMap(json['workspace'], 'workspace'),
      ),
      member: WorkspaceMember.fromJson(
        requireJsonMap(json['member'], 'member'),
      ),
    );
  }

  final Workspace workspace;
  final WorkspaceMember member;
}

/// Collapsible list group inside a workspace or project.
@immutable
class ListGroup {
  const ListGroup({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
  });

  factory ListGroup.fromJson(Map<String, dynamic> json) {
    return ListGroup(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      name: '${json['name'] ?? ''}',
      position: _optInt(json['position']) ?? 0,
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String name;
  final int position;
  final String createdAt;
  final String updatedAt;
}

/// Task list (including auto-created default `Tasks` inbox list).
@immutable
class TaskList {
  const TaskList({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.visibility,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
    this.listGroupId,
  });

  factory TaskList.fromJson(Map<String, dynamic> json) {
    return TaskList(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: _optString(json['project_id']),
      listGroupId: _optString(json['list_group_id']),
      name: '${json['name'] ?? ''}',
      visibility: '${json['visibility'] ?? 'private'}',
      position: _optInt(json['position']) ?? 0,
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? projectId;
  final String? listGroupId;
  final String name;
  final String visibility;
  final int position;
  final String createdAt;
  final String updatedAt;

  /// True when this list is a protected personal inbox or integration-bound
  /// default list that cannot be deleted by users or admins.
  bool isProtected({
    required Workspace? workspace,
    required List<TaskList> allWorkspaceLists,
  }) {
    if (projectId != null && projectId!.trim().isNotEmpty) {
      return false;
    }
    if (workspace == null || !workspace.isIntegrationProtected) {
      return false;
    }
    final int topLevelCount = allWorkspaceLists
        .where((TaskList l) => l.projectId == null || l.projectId!.trim().isEmpty)
        .length;
    if (topLevelCount <= 1) {
      return true;
    }
    final String normalized = name.trim().toLowerCase();
    if (workspace.isPersonal && normalized == 'tasks') {
      return true;
    }
    if ((workspace.isAppBinding ||
            workspace.ownerAppId.trim().toLowerCase() != 'tasks') &&
        (normalized == 'annotations' || normalized.startsWith('annotations '))) {
      return true;
    }
    return false;
  }
}

/// Request payload for `POST /workspaces/{workspace_id}/lists`.
@immutable
class CreateListRequest {
  const CreateListRequest({
    required this.name,
    this.projectId,
    this.listGroupId,
    this.visibility,
    this.position,
  });

  final String name;
  final String? projectId;
  final String? listGroupId;
  final String? visibility;
  final int? position;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        if (projectId != null) 'project_id': projectId,
        if (listGroupId != null) 'list_group_id': listGroupId,
        if (visibility != null) 'visibility': visibility,
        if (position != null) 'position': position,
      };
}

/// Request payload for `PATCH /workspaces/{workspace_id}/lists/{list_id}`.
@immutable
class UpdateListRequest {
  const UpdateListRequest({
    this.name,
    this.projectId = const PatchValue<String>.absent(),
    this.listGroupId = const PatchValue<String>.absent(),
    this.visibility,
    this.position,
  });

  final String? name;
  final PatchValue<String> projectId;
  final PatchValue<String> listGroupId;
  final String? visibility;
  final int? position;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = <String, dynamic>{
      if (name != null) 'name': name,
      if (visibility != null) 'visibility': visibility,
      if (position != null) 'position': position,
    };
    projectId.applyTo(map, 'project_id');
    listGroupId.applyTo(map, 'list_group_id');
    return map;
  }
}

/// Structured project inside a workspace with optional unique `key_prefix`.
@immutable
class Project {
  const Project({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.visibility,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.keyPrefix,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      keyPrefix: _optString(json['key_prefix']),
      name: '${json['name'] ?? ''}',
      visibility: '${json['visibility'] ?? 'private'}',
      position: _optInt(json['position']) ?? 0,
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String? keyPrefix;
  final String name;
  final String visibility;
  final int position;
  final String createdAt;
  final String updatedAt;
}

/// Request payload for `POST /workspaces/{workspace_id}/projects`.
@immutable
class CreateProjectRequest {
  const CreateProjectRequest({
    required this.name,
    this.keyPrefix,
    this.visibility,
    this.position,
  });

  final String name;
  final String? keyPrefix;
  final String? visibility;
  final int? position;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        if (keyPrefix != null) 'key_prefix': keyPrefix,
        if (visibility != null) 'visibility': visibility,
        if (position != null) 'position': position,
      };
}

/// Request payload for `PATCH /workspaces/{workspace_id}/projects/{project_id}`.
@immutable
class UpdateProjectRequest {
  const UpdateProjectRequest({
    this.name,
    this.keyPrefix = const PatchValue<String>.absent(),
    this.visibility,
    this.position,
  });

  final String? name;
  final PatchValue<String> keyPrefix;
  final String? visibility;
  final int? position;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> map = <String, dynamic>{
      if (name != null) 'name': name,
      if (visibility != null) 'visibility': visibility,
      if (position != null) 'position': position,
    };
    keyPrefix.applyTo(map, 'key_prefix');
    return map;
  }
}

/// Project section inside a structured project.
@immutable
class Section {
  const Section({
    required this.id,
    required this.workspaceId,
    required this.projectId,
    required this.name,
    required this.visibility,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.listGroupId,
  });

  factory Section.fromJson(Map<String, dynamic> json) {
    return Section(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      projectId: '${json['project_id'] ?? ''}',
      listGroupId: _optString(json['list_group_id']),
      name: '${json['name'] ?? ''}',
      visibility: '${json['visibility'] ?? 'private'}',
      position: _optInt(json['position']) ?? 0,
      createdAt: '${json['created_at'] ?? ''}',
      updatedAt: '${json['updated_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String projectId;
  final String? listGroupId;
  final String name;
  final String visibility;
  final int position;
  final String createdAt;
  final String updatedAt;
}

/// Custom workflow flag optionally bound to one of the 5 fixed core statuses.
@immutable
class WorkflowFlag {
  const WorkflowFlag({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.position,
    required this.createdAt,
    this.boundStatus,
  });

  factory WorkflowFlag.fromJson(Map<String, dynamic> json) {
    return WorkflowFlag(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      boundStatus: _optString(json['bound_status']),
      position: _optInt(json['position']) ?? 0,
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String name;
  final String? boundStatus;
  final int position;
  final String createdAt;
}

/// Workspace topic tag attachable to tasks.
@immutable
class Tag {
  const Tag({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.createdAt,
  });

  factory Tag.fromJson(Map<String, dynamic> json) {
    return Tag(
      id: '${json['id'] ?? ''}',
      workspaceId: '${json['workspace_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      createdAt: '${json['created_at'] ?? ''}',
    );
  }

  final String id;
  final String workspaceId;
  final String name;
  final String createdAt;
}

/// One field definition inside a versioned custom field schema (T2.8.G).
@immutable
class SchemaField {
  const SchemaField({
    required this.path,
    required this.type,
    this.required = false,
    this.description,
  });

  factory SchemaField.fromJson(Map<String, dynamic> json) {
    return SchemaField(
      path: '${json['path'] ?? ''}',
      type: '${json['type'] ?? 'string'}',
      required: json['required'] == true,
      description: _optString(json['description']),
    );
  }

  final String path;
  final String type;
  final bool required;
  final String? description;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'path': path,
        'type': type,
        'required': required,
        if (description != null) 'description': description,
      };
}

/// Auto-versioned workspace custom field schema for structured work items.
@immutable
class CustomFieldSchema {
  const CustomFieldSchema({
    required this.workspaceId,
    required this.schemaName,
    required this.version,
    required this.status,
    required this.fields,
    this.description,
    this.publishedAt,
  });

  factory CustomFieldSchema.fromJson(Map<String, dynamic> json) {
    return CustomFieldSchema(
      workspaceId: '${json['workspace_id'] ?? ''}',
      schemaName: '${json['schema_name'] ?? ''}',
      version: _optInt(json['version']) ?? 1,
      status: '${json['status'] ?? 'published'}',
      description: _optString(json['description']),
      fields: parseJsonList<SchemaField>(json['fields'], SchemaField.fromJson),
      publishedAt: _optString(json['published_at']),
    );
  }

  final String workspaceId;
  final String schemaName;
  final int version;
  final String status;
  final String? description;
  final List<SchemaField> fields;
  final String? publishedAt;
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
