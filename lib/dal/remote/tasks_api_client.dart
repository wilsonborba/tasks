/// Complete typed REST client for `tasks_api` v1 routes exposed through
/// `https://api.asodya.com/apps/tasks/v1/...` (Rule 24 & Rule 28).
library;

import 'dart:typed_data';

import '../../core/api_envelope.dart';
import '../../core/settings.dart';
import '../../domain/models/draft_models.dart';
import '../../domain/models/planning_models.dart';
import '../../domain/models/schedule_models.dart';
import '../../domain/models/task_models.dart';
import '../../domain/models/workspace_models.dart';
import 'http_transport.dart';

/// Client covering every `tasks_api` v1 endpoint using Rule 28 Option 2
/// response envelope decoding.
class TasksApiClient {
  const TasksApiClient({
    required this.settings,
    required this.transport,
  });

  final AppSettings settings;
  final GatewayHttpTransport transport;

  String _seg(String value) => Uri.encodeComponent(value);

  // ---------------------------------------------------------------------------
  // System operational endpoints
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getHealth() async {
    final ApiEnvelope<Map<String, dynamic>> env =
        await transport.getEnvelope<Map<String, dynamic>>(
      settings.tasksApiUri('/health'),
      (Object? raw) => requireJsonMap(raw, 'health'),
      authenticated: false,
    );
    return env.data;
  }

  Future<Map<String, dynamic>> getBackendVersion() async {
    final ApiEnvelope<Map<String, dynamic>> env =
        await transport.getEnvelope<Map<String, dynamic>>(
      settings.tasksApiUri('/version'),
      (Object? raw) => requireJsonMap(raw, 'version'),
      authenticated: false,
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // Workspaces, App-to-App bindings, RBAC members, and invite links
  // ---------------------------------------------------------------------------

  Future<List<Workspace>> listWorkspaces() async {
    final ApiEnvelope<List<Workspace>> env =
        await transport.getEnvelope<List<Workspace>>(
      settings.tasksApiUri('/workspaces'),
      (Object? raw) => parseJsonList<Workspace>(
        requireJsonMap(raw)['workspaces'],
        Workspace.fromJson,
      ),
    );
    return env.data;
  }

  Future<Workspace> createWorkspace(CreateWorkspaceRequest request) async {
    final ApiEnvelope<Workspace> env = await transport.postEnvelope<Workspace>(
      settings.tasksApiUri('/workspaces'),
      (Object? raw) => Workspace.fromJson(
        requireJsonMap(requireJsonMap(raw)['workspace'], 'workspace'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  /// Convenience helper for App-to-App workspace bindings (`kind = "app"`).
  Future<Workspace> createAppWorkspaceBinding({
    required String name,
    required String ownerAppId,
    bool allowTasksAppWrites = true,
    bool allowPublicTaskSharing = false,
  }) {
    return createWorkspace(
      CreateWorkspaceRequest(
        name: name,
        kind: WorkspaceKind.app,
        ownerAppId: ownerAppId,
        allowTasksAppWrites: allowTasksAppWrites,
        allowPublicTaskSharing: allowPublicTaskSharing,
      ),
    );
  }

  Future<Workspace> getWorkspace(String workspaceId) async {
    final ApiEnvelope<Workspace> env = await transport.getEnvelope<Workspace>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}'),
      (Object? raw) => Workspace.fromJson(
        requireJsonMap(requireJsonMap(raw)['workspace'], 'workspace'),
      ),
    );
    return env.data;
  }

  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  ) async {
    final ApiEnvelope<Workspace> env = await transport.patchEnvelope<Workspace>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}'),
      (Object? raw) => Workspace.fromJson(
        requireJsonMap(requireJsonMap(raw)['workspace'], 'workspace'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<void> deleteWorkspace(String workspaceId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}'),
      (Object? raw) => raw,
    );
  }

  Future<List<WorkspaceMember>> listWorkspaceMembers(String workspaceId) async {
    final ApiEnvelope<List<WorkspaceMember>> env =
        await transport.getEnvelope<List<WorkspaceMember>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/members'),
      (Object? raw) => parseJsonList<WorkspaceMember>(
        requireJsonMap(raw)['members'],
        WorkspaceMember.fromJson,
      ),
    );
    return env.data;
  }

  Future<WorkspaceMember> addWorkspaceMember({
    required String workspaceId,
    required String userUuidId,
    required WorkspaceMemberRole memberRole,
  }) async {
    final ApiEnvelope<WorkspaceMember> env =
        await transport.postEnvelope<WorkspaceMember>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/members'),
      (Object? raw) => WorkspaceMember.fromJson(
        requireJsonMap(requireJsonMap(raw)['member'], 'member'),
      ),
      body: <String, dynamic>{
        'user_uuid_id': userUuidId,
        'member_role': memberRole.value,
      },
    );
    return env.data;
  }

  Future<WorkspaceMember> updateWorkspaceMemberRole({
    required String workspaceId,
    required String userUuidId,
    required WorkspaceMemberRole memberRole,
  }) async {
    final ApiEnvelope<WorkspaceMember> env =
        await transport.patchEnvelope<WorkspaceMember>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/members/${_seg(userUuidId)}',
      ),
      (Object? raw) => WorkspaceMember.fromJson(
        requireJsonMap(requireJsonMap(raw)['member'], 'member'),
      ),
      body: <String, dynamic>{'member_role': memberRole.value},
    );
    return env.data;
  }

  Future<void> removeWorkspaceMember({
    required String workspaceId,
    required String userUuidId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/members/${_seg(userUuidId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<WorkspaceInvite>> listWorkspaceInvites(String workspaceId) async {
    final ApiEnvelope<List<WorkspaceInvite>> env =
        await transport.getEnvelope<List<WorkspaceInvite>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/invites'),
      (Object? raw) => parseJsonList<WorkspaceInvite>(
        requireJsonMap(raw)['invites'],
        WorkspaceInvite.fromJson,
      ),
    );
    return env.data;
  }

  Future<CreatedWorkspaceInvite> createWorkspaceInvite({
    required String workspaceId,
    required WorkspaceMemberRole targetMemberRole,
    String? expiresAt,
    int? maxUses,
  }) async {
    final ApiEnvelope<CreatedWorkspaceInvite> env =
        await transport.postEnvelope<CreatedWorkspaceInvite>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/invites'),
      (Object? raw) => CreatedWorkspaceInvite.fromJson(requireJsonMap(raw)),
      body: <String, dynamic>{
        'target_member_role': targetMemberRole.value,
        'expires_at': ?expiresAt,
        'max_uses': ?maxUses,
      },
    );
    return env.data;
  }

  Future<void> revokeWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/invites/${_seg(inviteId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<AcceptedInvite> acceptInvite(String token) async {
    final ApiEnvelope<AcceptedInvite> env =
        await transport.postEnvelope<AcceptedInvite>(
      settings.tasksApiUri('/invites/${_seg(token)}/accept'),
      (Object? raw) => AcceptedInvite.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // List Groups & Lists
  // ---------------------------------------------------------------------------

  Future<List<ListGroup>> listListGroups(String workspaceId) async {
    final ApiEnvelope<List<ListGroup>> env =
        await transport.getEnvelope<List<ListGroup>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/list-groups'),
      (Object? raw) => parseJsonList<ListGroup>(
        requireJsonMap(raw)['list_groups'],
        ListGroup.fromJson,
      ),
    );
    return env.data;
  }

  Future<ListGroup> createListGroup({
    required String workspaceId,
    required String name,
    String? projectId,
    int? position,
  }) async {
    final ApiEnvelope<ListGroup> env = await transport.postEnvelope<ListGroup>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/list-groups'),
      (Object? raw) => ListGroup.fromJson(
        requireJsonMap(requireJsonMap(raw)['list_group'], 'list_group'),
      ),
      body: <String, dynamic>{
        'name': name,
        'project_id': ?projectId,
        'position': ?position,
      },
    );
    return env.data;
  }

  Future<ListGroup> updateListGroup({
    required String workspaceId,
    required String groupId,
    String? name,
    int? position,
  }) async {
    final ApiEnvelope<ListGroup> env = await transport.patchEnvelope<ListGroup>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/list-groups/${_seg(groupId)}',
      ),
      (Object? raw) => ListGroup.fromJson(
        requireJsonMap(requireJsonMap(raw)['list_group'], 'list_group'),
      ),
      body: <String, dynamic>{
        'name': ?name,
        'position': ?position,
      },
    );
    return env.data;
  }

  Future<void> deleteListGroup({
    required String workspaceId,
    required String groupId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/list-groups/${_seg(groupId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<TaskList>> listLists(String workspaceId) async {
    final ApiEnvelope<List<TaskList>> env =
        await transport.getEnvelope<List<TaskList>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/lists'),
      (Object? raw) => parseJsonList<TaskList>(
        requireJsonMap(raw)['lists'],
        TaskList.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskList> createList(
    String workspaceId,
    CreateListRequest request,
  ) async {
    final ApiEnvelope<TaskList> env = await transport.postEnvelope<TaskList>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/lists'),
      (Object? raw) => TaskList.fromJson(
        requireJsonMap(requireJsonMap(raw)['list'], 'list'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<TaskList> updateList(
    String workspaceId,
    String listId,
    UpdateListRequest request,
  ) async {
    final ApiEnvelope<TaskList> env = await transport.patchEnvelope<TaskList>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/lists/${_seg(listId)}',
      ),
      (Object? raw) => TaskList.fromJson(
        requireJsonMap(requireJsonMap(raw)['list'], 'list'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<void> deleteList(String workspaceId, String listId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/lists/${_seg(listId)}',
      ),
      (Object? raw) => raw,
    );
  }

  // ---------------------------------------------------------------------------
  // Projects, Sections, Workflow Flags, Tags, Custom Field Schemas
  // ---------------------------------------------------------------------------

  Future<List<Project>> listProjects(String workspaceId) async {
    final ApiEnvelope<List<Project>> env =
        await transport.getEnvelope<List<Project>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/projects'),
      (Object? raw) => parseJsonList<Project>(
        requireJsonMap(raw)['projects'],
        Project.fromJson,
      ),
    );
    return env.data;
  }

  Future<Project> getProject(String workspaceId, String projectId) async {
    final ApiEnvelope<Project> env = await transport.getEnvelope<Project>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}',
      ),
      (Object? raw) => Project.fromJson(
        requireJsonMap(requireJsonMap(raw)['project'], 'project'),
      ),
    );
    return env.data;
  }

  Future<Project> createProject(
    String workspaceId,
    CreateProjectRequest request,
  ) async {
    final ApiEnvelope<Project> env = await transport.postEnvelope<Project>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/projects'),
      (Object? raw) => Project.fromJson(
        requireJsonMap(requireJsonMap(raw)['project'], 'project'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<Project> updateProject(
    String workspaceId,
    String projectId,
    UpdateProjectRequest request,
  ) async {
    final ApiEnvelope<Project> env = await transport.patchEnvelope<Project>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}',
      ),
      (Object? raw) => Project.fromJson(
        requireJsonMap(requireJsonMap(raw)['project'], 'project'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<void> deleteProject(String workspaceId, String projectId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<Section>> listSections(
    String workspaceId,
    String projectId,
  ) async {
    final ApiEnvelope<List<Section>> env =
        await transport.getEnvelope<List<Section>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}/sections',
      ),
      (Object? raw) => parseJsonList<Section>(
        requireJsonMap(raw)['sections'],
        Section.fromJson,
      ),
    );
    return env.data;
  }

  Future<Section> createSection({
    required String workspaceId,
    required String projectId,
    required String name,
    String? listGroupId,
    String? visibility,
    int? position,
  }) async {
    final ApiEnvelope<Section> env = await transport.postEnvelope<Section>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}/sections',
      ),
      (Object? raw) => Section.fromJson(
        requireJsonMap(requireJsonMap(raw)['section'], 'section'),
      ),
      body: <String, dynamic>{
        'name': name,
        'list_group_id': ?listGroupId,
        'visibility': ?visibility,
        'position': ?position,
      },
    );
    return env.data;
  }

  Future<Section> updateSection({
    required String workspaceId,
    required String projectId,
    required String sectionId,
    String? name,
    String? visibility,
    int? position,
  }) async {
    final ApiEnvelope<Section> env = await transport.patchEnvelope<Section>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}/sections/${_seg(sectionId)}',
      ),
      (Object? raw) => Section.fromJson(
        requireJsonMap(requireJsonMap(raw)['section'], 'section'),
      ),
      body: <String, dynamic>{
        'name': ?name,
        'visibility': ?visibility,
        'position': ?position,
      },
    );
    return env.data;
  }

  Future<void> deleteSection({
    required String workspaceId,
    required String projectId,
    required String sectionId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/projects/${_seg(projectId)}/sections/${_seg(sectionId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<WorkflowFlag>> listWorkflowFlags(String workspaceId) async {
    final ApiEnvelope<List<WorkflowFlag>> env =
        await transport.getEnvelope<List<WorkflowFlag>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/workflow-flags'),
      (Object? raw) => parseJsonList<WorkflowFlag>(
        requireJsonMap(raw)['workflow_flags'],
        WorkflowFlag.fromJson,
      ),
    );
    return env.data;
  }

  Future<WorkflowFlag> createWorkflowFlag({
    required String workspaceId,
    required String name,
    TaskStatus? boundStatus,
    int? position,
  }) async {
    final ApiEnvelope<WorkflowFlag> env =
        await transport.postEnvelope<WorkflowFlag>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/workflow-flags'),
      (Object? raw) => WorkflowFlag.fromJson(
        requireJsonMap(requireJsonMap(raw)['workflow_flag'], 'workflow_flag'),
      ),
      body: <String, dynamic>{
        'name': name,
        if (boundStatus != null) 'bound_status': boundStatus.value,
        'position': ?position,
      },
    );
    return env.data;
  }

  Future<WorkflowFlag> updateWorkflowFlag({
    required String workspaceId,
    required String flagId,
    String? name,
    PatchValue<TaskStatus> boundStatus = const PatchValue<TaskStatus>.absent(),
    int? position,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'name': ?name,
      'position': ?position,
    };
    boundStatus.applyTo(body, 'bound_status', (TaskStatus s) => s.value);

    final ApiEnvelope<WorkflowFlag> env =
        await transport.patchEnvelope<WorkflowFlag>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/workflow-flags/${_seg(flagId)}',
      ),
      (Object? raw) => WorkflowFlag.fromJson(
        requireJsonMap(requireJsonMap(raw)['workflow_flag'], 'workflow_flag'),
      ),
      body: body,
    );
    return env.data;
  }

  Future<void> deleteWorkflowFlag(String workspaceId, String flagId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/workflow-flags/${_seg(flagId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<Tag>> listTags(String workspaceId) async {
    final ApiEnvelope<List<Tag>> env = await transport.getEnvelope<List<Tag>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/tags'),
      (Object? raw) => parseJsonList<Tag>(
        requireJsonMap(raw)['tags'],
        Tag.fromJson,
      ),
    );
    return env.data;
  }

  Future<Tag> createTag(String workspaceId, String name) async {
    final ApiEnvelope<Tag> env = await transport.postEnvelope<Tag>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/tags'),
      (Object? raw) => Tag.fromJson(
        requireJsonMap(requireJsonMap(raw)['tag'], 'tag'),
      ),
      body: <String, dynamic>{'name': name},
    );
    return env.data;
  }

  Future<void> deleteTag(String workspaceId, String tagId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/tags/${_seg(tagId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<CustomFieldSchema?> getCustomFields(String workspaceId) async {
    final ApiEnvelope<CustomFieldSchema?> env =
        await transport.getEnvelope<CustomFieldSchema?>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/custom-fields'),
      (Object? raw) {
        final Object? schema = requireJsonMap(raw)['schema'];
        if (schema == null) {
          return null;
        }
        return CustomFieldSchema.fromJson(requireJsonMap(schema, 'schema'));
      },
    );
    return env.data;
  }

  Future<CustomFieldSchema> publishCustomFields({
    required String workspaceId,
    required List<SchemaField> fields,
    String? description,
  }) async {
    final ApiEnvelope<CustomFieldSchema> env =
        await transport.putEnvelope<CustomFieldSchema>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/custom-fields'),
      (Object? raw) => CustomFieldSchema.fromJson(
        requireJsonMap(requireJsonMap(raw)['schema'], 'schema'),
      ),
      body: <String, dynamic>{
        'description': ?description,
        'fields': fields.map((SchemaField f) => f.toJson()).toList(),
      },
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // Tasks, Subtasks, Promotion, Tags, Assignees, Dependencies, Comments,
  // Activity, External Links, Attachments, and Public Sharing (T2.25)
  // ---------------------------------------------------------------------------

  Future<TaskPage> listUnifiedTasks([TaskListQuery? query]) async {
    final ApiEnvelope<TaskPage> env = await transport.getEnvelope<TaskPage>(
      settings.tasksApiUri(
        '/tasks',
        queryParameters: query?.toQueryParameters(),
      ),
      (Object? raw) => TaskPage.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  /// On-demand paginated task search via `GET /tasks/search` (supports
  /// workspace scope, keyword filter, cursor pagination, and subtree exclusion).
  Future<TaskSearchPage> searchTasks({
    String? query,
    String? workspaceId,
    String? excludeTaskId,
    int limit = 25,
    String? cursor,
  }) async {
    final Map<String, String> params = <String, String>{
      'limit': '$limit',
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (workspaceId != null && workspaceId.trim().isNotEmpty)
        'workspace_id': workspaceId.trim(),
      if (excludeTaskId != null && excludeTaskId.trim().isNotEmpty)
        'exclude_task_id': excludeTaskId.trim(),
      if (cursor != null && cursor.trim().isNotEmpty) 'cursor': cursor.trim(),
    };
    final ApiEnvelope<TaskSearchPage> env =
        await transport.getEnvelope<TaskSearchPage>(
      settings.tasksApiUri('/tasks/search', queryParameters: params),
      (Object? raw) => TaskSearchPage.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  /// Alias for cross-workspace aggregation via `GET /tasks`.
  Future<TaskPage> listTasks([TaskListQuery? query]) =>
      listUnifiedTasks(query);

  /// Alias for cross-workspace aggregation via `GET /tasks`.
  Future<TaskPage> listCrossWorkspaceTasks([TaskListQuery? query]) =>
      listUnifiedTasks(query);

  Future<TaskPage> listWorkspaceTasks(
    String workspaceId, [
    TaskListQuery? query,
  ]) async {
    final ApiEnvelope<TaskPage> env = await transport.getEnvelope<TaskPage>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/tasks',
        queryParameters: query?.toQueryParameters(),
      ),
      (Object? raw) => TaskPage.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  Future<TaskDetail> createTask(
    String workspaceId,
    CreateTaskRequest request,
  ) async {
    final ApiEnvelope<TaskDetail> env = await transport.postEnvelope<TaskDetail>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/tasks'),
      (Object? raw) => TaskDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['task'], 'task'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<TaskDetail> getTask(String taskId) async {
    final ApiEnvelope<TaskDetail> env = await transport.getEnvelope<TaskDetail>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}'),
      (Object? raw) => TaskDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['task'], 'task'),
      ),
    );
    return env.data;
  }

  Future<TaskDetail> updateTask(
    String taskId,
    UpdateTaskRequest request,
  ) async {
    final ApiEnvelope<TaskDetail> env =
        await transport.patchEnvelope<TaskDetail>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}'),
      (Object? raw) => TaskDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['task'], 'task'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<void> deleteTask(String taskId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}'),
      (Object? raw) => raw,
    );
  }

  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  }) async {
    final String path = workspaceId != null
        ? '/workspaces/${_seg(workspaceId)}/tasks/${_seg(taskId)}/promote'
        : '/tasks/${_seg(taskId)}/promote';
    final ApiEnvelope<TaskDetail> env = await transport.postEnvelope<TaskDetail>(
      settings.tasksApiUri(path),
      (Object? raw) => TaskDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['task'], 'task'),
      ),
      body: request?.toJson(),
    );
    return env.data;
  }

  Future<List<Tag>> listTaskTags(String taskId) async {
    final ApiEnvelope<List<Tag>> env = await transport.getEnvelope<List<Tag>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/tags'),
      (Object? raw) => parseJsonList<Tag>(
        requireJsonMap(raw)['tags'],
        Tag.fromJson,
      ),
    );
    return env.data;
  }

  Future<Tag> attachTaskTag(
    String taskId, {
    String? tagId,
    String? name,
  }) async {
    final ApiEnvelope<Tag> env = await transport.postEnvelope<Tag>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/tags'),
      (Object? raw) => Tag.fromJson(
        requireJsonMap(requireJsonMap(raw)['tag'], 'tag'),
      ),
      body: <String, dynamic>{
        'tag_id': ?tagId,
        'name': ?name,
      },
    );
    return env.data;
  }

  Future<void> detachTaskTag(String taskId, String tagId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/tags/${_seg(tagId)}'),
      (Object? raw) => raw,
    );
  }

  Future<List<TaskAssignee>> listAssignees(String taskId) async {
    final ApiEnvelope<List<TaskAssignee>> env =
        await transport.getEnvelope<List<TaskAssignee>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/assignees'),
      (Object? raw) => parseJsonList<TaskAssignee>(
        requireJsonMap(raw)['assignees'],
        TaskAssignee.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskAssignee> assignActor({
    required String taskId,
    required Actor actor,
  }) async {
    final ApiEnvelope<TaskAssignee> env =
        await transport.postEnvelope<TaskAssignee>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/assignees'),
      (Object? raw) => TaskAssignee.fromJson(
        requireJsonMap(requireJsonMap(raw)['assignee'], 'assignee'),
      ),
      body: actor.toJson(),
    );
    return env.data;
  }

  Future<void> unassignActor({
    required String taskId,
    required ActorType actorType,
    required String actorId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/tasks/${_seg(taskId)}/assignees/${_seg(actorType.value)}/${_seg(actorId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<TaskLink>> listTaskLinks(String taskId) async {
    final ApiEnvelope<List<TaskLink>> env =
        await transport.getEnvelope<List<TaskLink>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/links'),
      (Object? raw) => parseJsonList<TaskLink>(
        requireJsonMap(raw)['links'],
        TaskLink.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskLink> addTaskLink({
    required String taskId,
    required String targetTaskId,
    required TaskLinkType linkType,
  }) async {
    final ApiEnvelope<TaskLink> env = await transport.postEnvelope<TaskLink>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/links'),
      (Object? raw) => TaskLink.fromJson(
        requireJsonMap(requireJsonMap(raw)['link'], 'link'),
      ),
      body: <String, dynamic>{
        'target_task_id': targetTaskId,
        'link_type': linkType.value,
      },
    );
    return env.data;
  }

  Future<void> removeTaskLink({
    required String taskId,
    required TaskLinkType linkType,
    required String targetTaskId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/tasks/${_seg(taskId)}/links/${_seg(linkType.value)}/${_seg(targetTaskId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<TaskComment>> listComments(String taskId) async {
    final ApiEnvelope<List<TaskComment>> env =
        await transport.getEnvelope<List<TaskComment>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/comments'),
      (Object? raw) => parseJsonList<TaskComment>(
        requireJsonMap(raw)['comments'],
        TaskComment.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskComment> addComment({
    required String taskId,
    required String body,
    List<String>? mentions,
  }) async {
    final ApiEnvelope<TaskComment> env =
        await transport.postEnvelope<TaskComment>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/comments'),
      (Object? raw) => TaskComment.fromJson(
        requireJsonMap(requireJsonMap(raw)['comment'], 'comment'),
      ),
      body: <String, dynamic>{
        'body': body,
        'mentions': ?mentions,
      },
    );
    return env.data;
  }

  Future<TaskComment> updateComment({
    required String commentId,
    required String body,
    List<String>? mentions,
  }) async {
    final ApiEnvelope<TaskComment> env =
        await transport.patchEnvelope<TaskComment>(
      settings.tasksApiUri('/comments/${_seg(commentId)}'),
      (Object? raw) => TaskComment.fromJson(
        requireJsonMap(requireJsonMap(raw)['comment'], 'comment'),
      ),
      body: <String, dynamic>{
        'body': body,
        'mentions': ?mentions,
      },
    );
    return env.data;
  }

  Future<void> deleteComment(String commentId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/comments/${_seg(commentId)}'),
      (Object? raw) => raw,
    );
  }

  Future<List<ActivityEntry>> listTaskActivity(String taskId) async {
    final ApiEnvelope<List<ActivityEntry>> env =
        await transport.getEnvelope<List<ActivityEntry>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/activity'),
      (Object? raw) => parseJsonList<ActivityEntry>(
        requireJsonMap(raw)['activity'],
        ActivityEntry.fromJson,
      ),
    );
    return env.data;
  }

  Future<List<ActivityEntry>> listWorkspaceActivity(String workspaceId) async {
    final ApiEnvelope<List<ActivityEntry>> env =
        await transport.getEnvelope<List<ActivityEntry>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/activity'),
      (Object? raw) => parseJsonList<ActivityEntry>(
        requireJsonMap(raw)['activity'],
        ActivityEntry.fromJson,
      ),
    );
    return env.data;
  }

  Future<List<LabeledExternalLink>> listExternalLinks(String taskId) async {
    final ApiEnvelope<List<LabeledExternalLink>> env =
        await transport.getEnvelope<List<LabeledExternalLink>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/external-links'),
      (Object? raw) => parseJsonList<LabeledExternalLink>(
        requireJsonMap(raw)['external_links'],
        LabeledExternalLink.fromJson,
      ),
    );
    return env.data;
  }

  Future<LabeledExternalLink> addExternalLink({
    required String taskId,
    required String sourceApp,
    required String resourceType,
    required String resourceId,
    String? label,
  }) async {
    final ApiEnvelope<LabeledExternalLink> env =
        await transport.postEnvelope<LabeledExternalLink>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/external-links'),
      (Object? raw) => LabeledExternalLink.fromJson(
        requireJsonMap(requireJsonMap(raw)['external_link'], 'external_link'),
      ),
      body: <String, dynamic>{
        'source_app': sourceApp,
        'resource_type': resourceType,
        'resource_id': resourceId,
        'label': ?label,
      },
    );
    return env.data;
  }

  Future<void> deleteExternalLink(String taskId, String linkId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/tasks/${_seg(taskId)}/external-links/${_seg(linkId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<Attachment>> listAttachments(String taskId) async {
    final ApiEnvelope<List<Attachment>> env =
        await transport.getEnvelope<List<Attachment>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/attachments'),
      (Object? raw) => parseJsonList<Attachment>(
        requireJsonMap(raw)['attachments'],
        Attachment.fromJson,
      ),
    );
    return env.data;
  }

  Future<Attachment> uploadAttachment({
    required String taskId,
    required String filename,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) async {
    final ApiEnvelope<Attachment> env =
        await transport.postMultipartEnvelope<Attachment>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/attachments'),
      filename: filename,
      bytes: bytes,
      contentType: contentType,
      parser: (Object? raw) => Attachment.fromJson(
        requireJsonMap(requireJsonMap(raw)['attachment'], 'attachment'),
      ),
    );
    return env.data;
  }

  Future<void> deleteAttachment(String attachmentId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/attachments/${_seg(attachmentId)}'),
      (Object? raw) => raw,
    );
  }

  Future<PublicTaskView> getPublicPreview(
    String taskId, {
    bool? includeDescription,
    bool? includeSubtasks,
  }) async {
    final ApiEnvelope<PublicTaskView> env =
        await transport.getEnvelope<PublicTaskView>(
      settings.tasksApiUri(
        '/tasks/${_seg(taskId)}/public-preview',
        queryParameters: <String, String>{
          if (includeDescription != null)
            'include_description': '$includeDescription',
          if (includeSubtasks != null) 'include_subtasks': '$includeSubtasks',
        },
      ),
      (Object? raw) => PublicTaskView.fromJson(
        requireJsonMap(requireJsonMap(raw)['public_task'], 'public_task'),
      ),
    );
    return env.data;
  }

  Future<TaskVisibilityState> updateTaskVisibility(
    String taskId,
    UpdateTaskVisibilityRequest request,
  ) async {
    final ApiEnvelope<TaskVisibilityState> env =
        await transport.patchEnvelope<TaskVisibilityState>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/visibility'),
      (Object? raw) => TaskVisibilityState.fromJson(requireJsonMap(raw)),
      body: request.toJson(),
    );
    return env.data;
  }

  /// Anonymous public task read (`GET /public/tasks/{public_share_id}`).
  Future<PublicTaskView> getPublicTask(String publicShareId) async {
    final ApiEnvelope<PublicTaskView> env =
        await transport.getEnvelope<PublicTaskView>(
      settings.tasksApiUri('/public/tasks/${_seg(publicShareId)}'),
      (Object? raw) => PublicTaskView.fromJson(
        requireJsonMap(requireJsonMap(raw)['public_task'], 'public_task'),
      ),
      authenticated: false,
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // Schedules, Recurrence Occurrence Rollover, and Reminders (T2.19)
  // ---------------------------------------------------------------------------

  Future<TaskScheduleState> getSchedule(String taskId) async {
    final ApiEnvelope<TaskScheduleState> env =
        await transport.getEnvelope<TaskScheduleState>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/schedule'),
      (Object? raw) => TaskScheduleState.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  Future<TaskScheduleState> setSchedule(
    String taskId,
    ScheduleSpec spec,
  ) async {
    final ApiEnvelope<TaskScheduleState> env =
        await transport.putEnvelope<TaskScheduleState>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/schedule'),
      (Object? raw) => TaskScheduleState.fromJson(requireJsonMap(raw)),
      body: spec.toJson(),
    );
    return env.data;
  }

  Future<TaskScheduleState> completeOccurrence(
    String taskId, {
    String? completedAt,
  }) async {
    final ApiEnvelope<TaskScheduleState> env =
        await transport.postEnvelope<TaskScheduleState>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/complete-occurrence'),
      (Object? raw) => TaskScheduleState.fromJson(requireJsonMap(raw)),
      body: completedAt == null
          ? null
          : <String, dynamic>{'completed_at': completedAt},
    );
    return env.data;
  }

  Future<List<TaskReminder>> listTaskReminders(String taskId) async {
    final ApiEnvelope<List<TaskReminder>> env =
        await transport.getEnvelope<List<TaskReminder>>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/reminders'),
      (Object? raw) => parseJsonList<TaskReminder>(
        requireJsonMap(raw)['reminders'],
        TaskReminder.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskReminder> createReminder({
    required String taskId,
    required String remindAt,
    ReminderKind kind = ReminderKind.notification,
  }) async {
    final ApiEnvelope<TaskReminder> env =
        await transport.postEnvelope<TaskReminder>(
      settings.tasksApiUri('/tasks/${_seg(taskId)}/reminders'),
      (Object? raw) => TaskReminder.fromJson(
        requireJsonMap(requireJsonMap(raw)['reminder'], 'reminder'),
      ),
      body: <String, dynamic>{
        'remind_at': remindAt,
        'kind': kind.value,
      },
    );
    return env.data;
  }

  Future<List<TaskReminder>> listDueReminders({String? asOf}) async {
    final ApiEnvelope<List<TaskReminder>> env =
        await transport.getEnvelope<List<TaskReminder>>(
      settings.tasksApiUri(
        '/reminders/due',
        queryParameters: asOf != null ? <String, String>{'as_of': asOf} : null,
      ),
      (Object? raw) => parseJsonList<TaskReminder>(
        requireJsonMap(raw)['reminders'],
        TaskReminder.fromJson,
      ),
    );
    return env.data;
  }

  Future<TaskReminder> updateReminder({
    required String reminderId,
    String? remindAt,
    ReminderStatus? status,
  }) async {
    final ApiEnvelope<TaskReminder> env =
        await transport.patchEnvelope<TaskReminder>(
      settings.tasksApiUri('/reminders/${_seg(reminderId)}'),
      (Object? raw) => TaskReminder.fromJson(
        requireJsonMap(requireJsonMap(raw)['reminder'], 'reminder'),
      ),
      body: <String, dynamic>{
        'remind_at': ?remindAt,
        if (status != null) 'status': status.value,
      },
    );
    return env.data;
  }

  Future<void> deleteReminder(String reminderId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/reminders/${_seg(reminderId)}'),
      (Object? raw) => raw,
    );
  }

  // ---------------------------------------------------------------------------
  // Personal Focus / Life Roles and Planning by Role (T2.15)
  // ---------------------------------------------------------------------------

  Future<List<UserRole>> listRoles() async {
    final ApiEnvelope<List<UserRole>> env =
        await transport.getEnvelope<List<UserRole>>(
      settings.tasksApiUri('/roles'),
      (Object? raw) => parseJsonList<UserRole>(
        requireJsonMap(raw)['roles'],
        UserRole.fromJson,
      ),
    );
    return env.data;
  }

  Future<UserRole> createRole({
    required String name,
    String? description,
  }) async {
    final ApiEnvelope<UserRole> env = await transport.postEnvelope<UserRole>(
      settings.tasksApiUri('/roles'),
      (Object? raw) => UserRole.fromJson(
        requireJsonMap(requireJsonMap(raw)['role'], 'role'),
      ),
      body: <String, dynamic>{
        'name': name,
        'description': ?description,
      },
    );
    return env.data;
  }

  Future<UserRole> updateRole({
    required String roleId,
    String? name,
    PatchValue<String> description = const PatchValue<String>.absent(),
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'name': ?name,
    };
    description.applyTo(body, 'description');
    final ApiEnvelope<UserRole> env = await transport.patchEnvelope<UserRole>(
      settings.tasksApiUri('/roles/${_seg(roleId)}'),
      (Object? raw) => UserRole.fromJson(
        requireJsonMap(requireJsonMap(raw)['role'], 'role'),
      ),
      body: body,
    );
    return env.data;
  }

  Future<void> deleteRole(String roleId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/roles/${_seg(roleId)}'),
      (Object? raw) => raw,
    );
  }

  Future<List<UserRoleBinding>> listRoleBindings() async {
    final ApiEnvelope<List<UserRoleBinding>> env =
        await transport.getEnvelope<List<UserRoleBinding>>(
      settings.tasksApiUri('/roles/bindings'),
      (Object? raw) => parseJsonList<UserRoleBinding>(
        requireJsonMap(raw)['bindings'],
        UserRoleBinding.fromJson,
      ),
    );
    return env.data;
  }

  Future<UserRoleBinding> setRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  }) async {
    final ApiEnvelope<UserRoleBinding> env =
        await transport.putEnvelope<UserRoleBinding>(
      settings.tasksApiUri('/roles/bindings'),
      (Object? raw) => UserRoleBinding.fromJson(
        requireJsonMap(requireJsonMap(raw)['binding'], 'binding'),
      ),
      body: <String, dynamic>{
        'target_type': targetType.value,
        'target_id': targetId,
        'user_role_id': userRoleId,
      },
    );
    return env.data;
  }

  Future<void> removeRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/roles/bindings/${_seg(targetType.value)}/${_seg(targetId)}',
      ),
      (Object? raw) => raw,
    );
  }

  Future<List<RolePlanningBucket>> getPlanningByRole({
    TaskHorizon? horizon,
    String? horizonKey,
  }) async {
    final ApiEnvelope<List<RolePlanningBucket>> env =
        await transport.getEnvelope<List<RolePlanningBucket>>(
      settings.tasksApiUri(
        '/planning/by-role',
        queryParameters: <String, String>{
          if (horizon != null) 'horizon': horizon.value,
          'horizon_key': ?horizonKey,
        },
      ),
      (Object? raw) => parseJsonList<RolePlanningBucket>(
        requireJsonMap(raw)['buckets'],
        RolePlanningBucket.fromJson,
      ),
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // Goals & Goal Links (T2.14)
  // ---------------------------------------------------------------------------

  Future<List<GoalSummary>> listGoals({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  }) async {
    final ApiEnvelope<List<GoalSummary>> env =
        await transport.getEnvelope<List<GoalSummary>>(
      settings.tasksApiUri(
        '/goals',
        queryParameters: <String, String>{
          'workspace_id': ?workspaceId,
          if (horizon != null) 'horizon': horizon.value,
          'horizon_key': ?horizonKey,
        },
      ),
      (Object? raw) => parseJsonList<GoalSummary>(
        requireJsonMap(raw)['goals'],
        GoalSummary.fromJson,
      ),
    );
    return env.data;
  }

  Future<GoalDetail> createGoal(CreateGoalRequest request) async {
    final ApiEnvelope<GoalDetail> env = await transport.postEnvelope<GoalDetail>(
      settings.tasksApiUri('/goals'),
      (Object? raw) => GoalDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['goal'], 'goal'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<GoalDetail> getGoal(String goalId) async {
    final ApiEnvelope<GoalDetail> env = await transport.getEnvelope<GoalDetail>(
      settings.tasksApiUri('/goals/${_seg(goalId)}'),
      (Object? raw) => GoalDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['goal'], 'goal'),
      ),
    );
    return env.data;
  }

  Future<GoalDetail> updateGoal(
    String goalId,
    UpdateGoalRequest request,
  ) async {
    final ApiEnvelope<GoalDetail> env =
        await transport.patchEnvelope<GoalDetail>(
      settings.tasksApiUri('/goals/${_seg(goalId)}'),
      (Object? raw) => GoalDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['goal'], 'goal'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<void> deleteGoal(String goalId) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri('/goals/${_seg(goalId)}'),
      (Object? raw) => raw,
    );
  }

  Future<List<GoalLink>> listGoalLinks(String goalId) async {
    final ApiEnvelope<List<GoalLink>> env =
        await transport.getEnvelope<List<GoalLink>>(
      settings.tasksApiUri('/goals/${_seg(goalId)}/links'),
      (Object? raw) => parseJsonList<GoalLink>(
        requireJsonMap(raw)['links'],
        GoalLink.fromJson,
      ),
    );
    return env.data;
  }

  Future<GoalLink> addGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async {
    final ApiEnvelope<GoalLink> env = await transport.postEnvelope<GoalLink>(
      settings.tasksApiUri('/goals/${_seg(goalId)}/links'),
      (Object? raw) => GoalLink.fromJson(
        requireJsonMap(requireJsonMap(raw)['link'], 'link'),
      ),
      body: <String, dynamic>{
        'target_type': targetType.value,
        'target_id': targetId,
      },
    );
    return env.data;
  }

  Future<void> removeGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async {
    await transport.deleteEnvelope<Object?>(
      settings.tasksApiUri(
        '/goals/${_seg(goalId)}/links/${_seg(targetType.value)}/${_seg(targetId)}',
      ),
      (Object? raw) => raw,
    );
  }

  // ---------------------------------------------------------------------------
  // AI Drafts Review / Edit / Apply / Discard (T2.12)
  // ---------------------------------------------------------------------------

  Future<List<AiDraftSummary>> listDrafts({DraftStatus? status}) async {
    final ApiEnvelope<List<AiDraftSummary>> env =
        await transport.getEnvelope<List<AiDraftSummary>>(
      settings.tasksApiUri(
        '/drafts',
        queryParameters:
            status != null ? <String, String>{'status': status.value} : null,
      ),
      (Object? raw) => parseJsonList<AiDraftSummary>(
        requireJsonMap(raw)['drafts'],
        AiDraftSummary.fromJson,
      ),
    );
    return env.data;
  }

  Future<AiDraftDetail> createDraft(CreateDraftRequest request) async {
    final ApiEnvelope<AiDraftDetail> env =
        await transport.postEnvelope<AiDraftDetail>(
      settings.tasksApiUri('/drafts'),
      (Object? raw) => AiDraftDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['draft'], 'draft'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<AiDraftDetail> getDraft(String draftId) async {
    final ApiEnvelope<AiDraftDetail> env =
        await transport.getEnvelope<AiDraftDetail>(
      settings.tasksApiUri('/drafts/${_seg(draftId)}'),
      (Object? raw) => AiDraftDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['draft'], 'draft'),
      ),
    );
    return env.data;
  }

  Future<AiDraftDetail> updateDraft(
    String draftId,
    UpdateDraftRequest request,
  ) async {
    final ApiEnvelope<AiDraftDetail> env =
        await transport.patchEnvelope<AiDraftDetail>(
      settings.tasksApiUri('/drafts/${_seg(draftId)}'),
      (Object? raw) => AiDraftDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['draft'], 'draft'),
      ),
      body: request.toJson(),
    );
    return env.data;
  }

  Future<ApplyDraftResult> applyDraft(
    String draftId, [
    ApplyDraftRequest? request,
  ]) async {
    final ApiEnvelope<ApplyDraftResult> env =
        await transport.postEnvelope<ApplyDraftResult>(
      settings.tasksApiUri('/drafts/${_seg(draftId)}/apply'),
      (Object? raw) => ApplyDraftResult.fromJson(requireJsonMap(raw)),
      body: request?.toJson(),
    );
    return env.data;
  }

  Future<AiDraftSummary> discardDraft(String draftId) async {
    final ApiEnvelope<AiDraftSummary> env =
        await transport.postEnvelope<AiDraftSummary>(
      settings.tasksApiUri('/drafts/${_seg(draftId)}/discard'),
      (Object? raw) => AiDraftSummary.fromJson(
        requireJsonMap(requireJsonMap(raw)['draft'], 'draft'),
      ),
    );
    return env.data;
  }

  // ---------------------------------------------------------------------------
  // Cycles, Milestones, Saved Views, Workspace Agents, and Webhooks (Phase 4-5)
  // ---------------------------------------------------------------------------

  Future<List<Cycle>> listCycles(
    String workspaceId, {
    String? projectId,
    String? state,
  }) async {
    final ApiEnvelope<List<Cycle>> env =
        await transport.getEnvelope<List<Cycle>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/cycles',
        queryParameters: <String, String>{
          'project_id': ?projectId,
          'state': ?state,
        },
      ),
      (Object? raw) => parseJsonList<Cycle>(
        requireJsonMap(raw)['cycles'],
        Cycle.fromJson,
      ),
    );
    return env.data;
  }

  Future<Cycle> createCycle({
    required String workspaceId,
    required String name,
    required String startDate,
    required String endDate,
    String? projectId,
    String? description,
    String? state,
  }) async {
    final ApiEnvelope<Cycle> env = await transport.postEnvelope<Cycle>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/cycles'),
      (Object? raw) => Cycle.fromJson(
        requireJsonMap(requireJsonMap(raw)['cycle'], 'cycle'),
      ),
      body: <String, dynamic>{
        'name': name,
        'start_date': startDate,
        'end_date': endDate,
        'project_id': ?projectId,
        'description': ?description,
        'state': ?state,
      },
    );
    return env.data;
  }

  Future<List<TaskSummary>> listCycleTasks({
    required String workspaceId,
    required String cycleId,
  }) async {
    final ApiEnvelope<List<TaskSummary>> env =
        await transport.getEnvelope<List<TaskSummary>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/cycles/${_seg(cycleId)}/tasks',
      ),
      (Object? raw) => parseJsonList<TaskSummary>(
        requireJsonMap(raw)['tasks'],
        TaskSummary.fromJson,
      ),
    );
    return env.data;
  }

  Future<Cycle> assignCycleTasks({
    required String workspaceId,
    required String cycleId,
    required List<String> taskIds,
  }) async {
    final ApiEnvelope<Cycle> env = await transport.postEnvelope<Cycle>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/cycles/${_seg(cycleId)}/tasks',
      ),
      (Object? raw) => Cycle.fromJson(
        requireJsonMap(requireJsonMap(raw)['cycle'], 'cycle'),
      ),
      body: <String, dynamic>{'task_ids': taskIds},
    );
    return env.data;
  }

  Future<List<Milestone>> listMilestones(
    String workspaceId, {
    String? projectId,
    String? state,
  }) async {
    final ApiEnvelope<List<Milestone>> env =
        await transport.getEnvelope<List<Milestone>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/milestones',
        queryParameters: <String, String>{
          'project_id': ?projectId,
          'state': ?state,
        },
      ),
      (Object? raw) => parseJsonList<Milestone>(
        requireJsonMap(raw)['milestones'],
        Milestone.fromJson,
      ),
    );
    return env.data;
  }

  Future<Milestone> createMilestone({
    required String workspaceId,
    required String name,
    required String targetDate,
    String? projectId,
    String? description,
    String? state,
  }) async {
    final ApiEnvelope<Milestone> env = await transport.postEnvelope<Milestone>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/milestones'),
      (Object? raw) => Milestone.fromJson(
        requireJsonMap(requireJsonMap(raw)['milestone'], 'milestone'),
      ),
      body: <String, dynamic>{
        'name': name,
        'target_date': targetDate,
        'project_id': ?projectId,
        'description': ?description,
        'state': ?state,
      },
    );
    return env.data;
  }

  Future<List<SavedViewHeader>> listSavedViews(
    String workspaceId, {
    String? projectId,
    SavedViewType? viewType,
  }) async {
    final ApiEnvelope<List<SavedViewHeader>> env =
        await transport.getEnvelope<List<SavedViewHeader>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/views',
        queryParameters: <String, String>{
          'project_id': ?projectId,
          if (viewType != null) 'view_type': viewType.value,
        },
      ),
      (Object? raw) => parseJsonList<SavedViewHeader>(
        requireJsonMap(raw)['views'],
        SavedViewHeader.fromJson,
      ),
    );
    return env.data;
  }

  Future<SavedViewDetail> createSavedView({
    required String workspaceId,
    required String name,
    required SavedViewType viewType,
    required Map<String, dynamic> spec,
    String? projectId,
  }) async {
    final ApiEnvelope<SavedViewDetail> env =
        await transport.postEnvelope<SavedViewDetail>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/views'),
      (Object? raw) => SavedViewDetail.fromJson(
        requireJsonMap(requireJsonMap(raw)['view'], 'view'),
      ),
      body: <String, dynamic>{
        'name': name,
        'view_type': viewType.value,
        'spec': spec,
        'project_id': ?projectId,
      },
    );
    return env.data;
  }

  Future<SavedViewExecution> executeSavedView({
    required String workspaceId,
    required String viewId,
    String? cursor,
    int? limit,
  }) async {
    final ApiEnvelope<SavedViewExecution> env =
        await transport.getEnvelope<SavedViewExecution>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/views/${_seg(viewId)}/execute',
        queryParameters: <String, String>{
          'cursor': ?cursor,
          if (limit != null) 'limit': '$limit',
        },
      ),
      (Object? raw) => SavedViewExecution.fromJson(
        requireJsonMap(requireJsonMap(raw)['result'], 'result'),
      ),
    );
    return env.data;
  }

  Future<List<WorkspaceAgent>> listWorkspaceAgents(String workspaceId) async {
    final ApiEnvelope<List<WorkspaceAgent>> env =
        await transport.getEnvelope<List<WorkspaceAgent>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/agents'),
      (Object? raw) => parseJsonList<WorkspaceAgent>(
        requireJsonMap(raw)['agents'],
        WorkspaceAgent.fromJson,
      ),
    );
    return env.data;
  }

  Future<IssuedWorkspaceAgent> registerWorkspaceAgent({
    required String workspaceId,
    required String name,
    required WorkspaceMemberRole memberRole,
    String? agentId,
    String? ownerUserUuidId,
  }) async {
    final ApiEnvelope<IssuedWorkspaceAgent> env =
        await transport.postEnvelope<IssuedWorkspaceAgent>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/agents'),
      (Object? raw) => IssuedWorkspaceAgent.fromJson(requireJsonMap(raw)),
      body: <String, dynamic>{
        'agent_id': ?agentId,
        'name': name,
        'owner_user_uuid_id': ?ownerUserUuidId,
        'member_role': memberRole.value,
      },
    );
    return env.data;
  }

  Future<IssuedWorkspaceAgent> rotateWorkspaceAgentToken({
    required String workspaceId,
    required String agentId,
  }) async {
    final ApiEnvelope<IssuedWorkspaceAgent> env =
        await transport.postEnvelope<IssuedWorkspaceAgent>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/agents/${_seg(agentId)}/rotate',
      ),
      (Object? raw) => IssuedWorkspaceAgent.fromJson(requireJsonMap(raw)),
    );
    return env.data;
  }

  Future<WorkspaceAgent> revokeWorkspaceAgent({
    required String workspaceId,
    required String agentId,
  }) async {
    final ApiEnvelope<WorkspaceAgent> env =
        await transport.postEnvelope<WorkspaceAgent>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/agents/${_seg(agentId)}/revoke',
      ),
      (Object? raw) => WorkspaceAgent.fromJson(
        requireJsonMap(requireJsonMap(raw)['agent'], 'agent'),
      ),
    );
    return env.data;
  }

  Future<List<WorkspaceWebhook>> listWebhooks(String workspaceId) async {
    final ApiEnvelope<List<WorkspaceWebhook>> env =
        await transport.getEnvelope<List<WorkspaceWebhook>>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/webhooks'),
      (Object? raw) => parseJsonList<WorkspaceWebhook>(
        requireJsonMap(raw)['webhooks'],
        WorkspaceWebhook.fromJson,
      ),
    );
    return env.data;
  }

  Future<CreatedWorkspaceWebhook> createWebhook({
    required String workspaceId,
    required String name,
    required String url,
    required List<String> events,
    String? signingSecret,
    bool isActive = true,
  }) async {
    final ApiEnvelope<CreatedWorkspaceWebhook> env =
        await transport.postEnvelope<CreatedWorkspaceWebhook>(
      settings.tasksApiUri('/workspaces/${_seg(workspaceId)}/webhooks'),
      (Object? raw) => CreatedWorkspaceWebhook.fromJson(requireJsonMap(raw)),
      body: <String, dynamic>{
        'name': name,
        'url': url,
        'events': events,
        'signing_secret': ?signingSecret,
        'is_active': isActive,
      },
    );
    return env.data;
  }

  Future<List<WebhookDeliveryRecord>> listWebhookDeliveries({
    required String workspaceId,
    required String webhookId,
  }) async {
    final ApiEnvelope<List<WebhookDeliveryRecord>> env =
        await transport.getEnvelope<List<WebhookDeliveryRecord>>(
      settings.tasksApiUri(
        '/workspaces/${_seg(workspaceId)}/webhooks/${_seg(webhookId)}/deliveries',
      ),
      (Object? raw) => parseJsonList<WebhookDeliveryRecord>(
        requireJsonMap(raw)['deliveries'],
        WebhookDeliveryRecord.fromJson,
      ),
    );
    return env.data;
  }
}
