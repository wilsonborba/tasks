/// Domain repository contracts and remote implementations backed by DAL clients.
library;

import 'dart:typed_data';

import '../../core/api_envelope.dart';
import '../../dal/remote/auth_gateway_client.dart';
import '../../dal/remote/legal_consent_client.dart';
import '../../dal/remote/release_downloads_client.dart';
import '../../dal/remote/tasks_api_client.dart';
import '../models/auth_models.dart';
import '../models/draft_models.dart';
import '../models/planning_models.dart';
import '../models/schedule_models.dart';
import '../models/task_models.dart';
import '../models/workspace_models.dart';

/// Authentication, profile, legal consent, and download catalog repository.
abstract interface class AuthRepository {
  Future<AuthSessionUser?> checkSession();
  Future<UserProfile> getUserProfile();
  Future<bool> exchangeWebToken(String token);
  PendingNativeHandoff prepareNativeHandoff();
  Future<void> savePendingNativeHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  });
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingNativeHandoff();
  Future<void> clearPendingNativeHandoff();
  Future<NativeHandoffResult> finishNativeHandoff(PendingNativeHandoff handoff);
  Future<void> logout();
  String buildAvatarUrl(String userUuidId);
  Future<LegalConsentState> getLegalStatus();
  Future<LegalDocumentStatus> acceptLegalDocument(String documentType);
  Future<PlatformDownloadCatalog> loadDownloadCatalog();
  Future<PlatformReleaseLookup> checkDesktopUpdate(DownloadPlatform platform);
}

/// Workspaces, Projects, Lists, List Groups, Workflow Flags, and Tags repository.
abstract interface class WorkspacesRepository {
  Future<List<Workspace>> listWorkspaces();
  Future<Workspace> createWorkspace(CreateWorkspaceRequest request);
  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  );
  Future<void> deleteWorkspace(String workspaceId);
  Future<List<Project>> listProjects(String workspaceId);
  Future<Project> createProject(
    String workspaceId,
    CreateProjectRequest request,
  );
  Future<Project> updateProject(
    String workspaceId,
    String projectId,
    UpdateProjectRequest request,
  );
  Future<void> deleteProject(String workspaceId, String projectId);
  Future<List<ListGroup>> listListGroups(String workspaceId);
  Future<List<TaskList>> listLists(String workspaceId);
  Future<TaskList> createList(String workspaceId, CreateListRequest request);
  Future<TaskList> updateList(
    String workspaceId,
    String listId,
    UpdateListRequest request,
  );
  Future<void> deleteList(String workspaceId, String listId);
  Future<List<WorkflowFlag>> listWorkflowFlags(String workspaceId);
  Future<List<Tag>> listTags(String workspaceId);
}

/// Tasks, subtasks, schedules, reminders, and public sharing repository.
abstract interface class TasksRepository {
  Future<TaskPage> listUnifiedTasks([TaskListQuery? query]);
  Future<TaskPage> listWorkspaceTasks(
    String workspaceId, [
    TaskListQuery? query,
  ]);
  Future<TaskDetail> createTask(String workspaceId, CreateTaskRequest request);
  Future<TaskDetail> getTask(String taskId);
  Future<TaskDetail> updateTask(String taskId, UpdateTaskRequest request);
  Future<void> deleteTask(String taskId);
  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  });
  Future<TaskScheduleState> getSchedule(String taskId);
  Future<TaskScheduleState> setSchedule(String taskId, ScheduleSpec spec);
  Future<TaskScheduleState> completeOccurrence(
    String taskId, {
    String? completedAt,
  });
  Future<List<TaskReminder>> listTaskReminders(String taskId);
  Future<TaskReminder> createReminder({
    required String taskId,
    required String remindAt,
    ReminderKind kind = ReminderKind.notification,
  });
  Future<PublicTaskView> getPublicPreview(
    String taskId, {
    bool? includeDescription,
    bool? includeSubtasks,
  });
  Future<TaskVisibilityState> updateTaskVisibility(
    String taskId,
    UpdateTaskVisibilityRequest request,
  );
  Future<PublicTaskView> getPublicTask(String publicShareId);
  Future<List<Attachment>> listAttachments(String taskId);
  Future<Attachment> uploadAttachment({
    required String taskId,
    required String filename,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  });
  Future<void> deleteAttachment(String attachmentId);
}

/// Goals, Life Roles, Role Bindings, and Role Planning repository.
abstract interface class PlanningRepository {
  Future<List<GoalSummary>> listGoals({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  });
  Future<GoalDetail> createGoal(CreateGoalRequest request);
  Future<GoalDetail> getGoal(String goalId);
  Future<GoalDetail> updateGoal(String goalId, UpdateGoalRequest request);
  Future<void> deleteGoal(String goalId);
  Future<List<GoalLink>> listGoalLinks(String goalId);
  Future<GoalLink> addGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  });
  Future<void> removeGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  });
  Future<List<UserRole>> listRoles();
  Future<UserRole> createRole({required String name, String? description});
  Future<UserRole> updateRole({
    required String roleId,
    String? name,
    PatchValue<String> description = const PatchValue<String>.absent(),
  });
  Future<void> deleteRole(String roleId);
  Future<List<UserRoleBinding>> listRoleBindings();
  Future<UserRoleBinding> setRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  });
  Future<void> removeRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
  });
  Future<List<RolePlanningBucket>> getPlanningByRole({
    TaskHorizon? horizon,
    String? horizonKey,
  });
}

/// AI task proposal drafts repository (T2.12).
abstract interface class DraftsRepository {
  Future<List<AiDraftSummary>> listDrafts({DraftStatus? status});
  Future<AiDraftDetail> getDraft(String draftId);
  Future<AiDraftDetail> updateDraft(String draftId, UpdateDraftRequest request);
  Future<ApplyDraftResult> applyDraft(
    String draftId, [
    ApplyDraftRequest? request,
  ]);
  Future<AiDraftSummary> discardDraft(String draftId);
}

/// Default remote implementation of [AuthRepository].
class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository({
    required this.authClient,
    required this.legalClient,
    required this.downloadsClient,
  });

  final AuthGatewayClient authClient;
  final LegalConsentClient legalClient;
  final ReleaseDownloadsClient downloadsClient;

  @override
  Future<AuthSessionUser?> checkSession() => authClient.checkSession();

  @override
  Future<UserProfile> getUserProfile() => authClient.getUserProfile();

  @override
  Future<bool> exchangeWebToken(String token) =>
      authClient.exchangeWebToken(token);

  @override
  PendingNativeHandoff prepareNativeHandoff() =>
      authClient.prepareNativeHandoff();

  @override
  Future<void> savePendingNativeHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  }) =>
      authClient.persistPendingHandoff(handoff, signUp: signUp);

  @override
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingNativeHandoff() => authClient.readPendingNativeHandoff();

  @override
  Future<void> clearPendingNativeHandoff() =>
      authClient.clearPendingNativeHandoff();

  @override
  Future<NativeHandoffResult> finishNativeHandoff(
    PendingNativeHandoff handoff,
  ) =>
      authClient.finishNativeHandoff(handoff);

  @override
  Future<void> logout() => authClient.logout();

  @override
  String buildAvatarUrl(String userUuidId) =>
      authClient.buildAvatarUrl(userUuidId);

  @override
  Future<LegalConsentState> getLegalStatus() => legalClient.getStatus();

  @override
  Future<LegalDocumentStatus> acceptLegalDocument(String documentType) =>
      legalClient.accept(documentType);

  @override
  Future<PlatformDownloadCatalog> loadDownloadCatalog() =>
      downloadsClient.loadCatalog();

  @override
  Future<PlatformReleaseLookup> checkDesktopUpdate(
    DownloadPlatform platform,
  ) =>
      downloadsClient.checkDesktopUpdate(platform);
}

/// Default remote implementation of [WorkspacesRepository].
class RemoteWorkspacesRepository implements WorkspacesRepository {
  const RemoteWorkspacesRepository(this.api);

  final TasksApiClient api;

  @override
  Future<List<Workspace>> listWorkspaces() => api.listWorkspaces();

  @override
  Future<Workspace> createWorkspace(CreateWorkspaceRequest request) =>
      api.createWorkspace(request);

  @override
  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  ) =>
      api.updateWorkspace(workspaceId, request);

  @override
  Future<void> deleteWorkspace(String workspaceId) =>
      api.deleteWorkspace(workspaceId);

  @override
  Future<List<Project>> listProjects(String workspaceId) =>
      api.listProjects(workspaceId);

  @override
  Future<Project> createProject(
    String workspaceId,
    CreateProjectRequest request,
  ) =>
      api.createProject(workspaceId, request);

  @override
  Future<Project> updateProject(
    String workspaceId,
    String projectId,
    UpdateProjectRequest request,
  ) =>
      api.updateProject(workspaceId, projectId, request);

  @override
  Future<void> deleteProject(String workspaceId, String projectId) =>
      api.deleteProject(workspaceId, projectId);

  @override
  Future<List<ListGroup>> listListGroups(String workspaceId) =>
      api.listListGroups(workspaceId);

  @override
  Future<List<TaskList>> listLists(String workspaceId) =>
      api.listLists(workspaceId);

  @override
  Future<TaskList> createList(String workspaceId, CreateListRequest request) =>
      api.createList(workspaceId, request);

  @override
  Future<TaskList> updateList(
    String workspaceId,
    String listId,
    UpdateListRequest request,
  ) =>
      api.updateList(workspaceId, listId, request);

  @override
  Future<void> deleteList(String workspaceId, String listId) =>
      api.deleteList(workspaceId, listId);

  @override
  Future<List<WorkflowFlag>> listWorkflowFlags(String workspaceId) =>
      api.listWorkflowFlags(workspaceId);

  @override
  Future<List<Tag>> listTags(String workspaceId) => api.listTags(workspaceId);
}

/// Default remote implementation of [TasksRepository].
class RemoteTasksRepository implements TasksRepository {
  const RemoteTasksRepository(this.api);

  final TasksApiClient api;

  @override
  Future<TaskPage> listUnifiedTasks([TaskListQuery? query]) =>
      api.listUnifiedTasks(query);

  /// Paginated server-side task search via `GET /tasks/search`.
  Future<TaskSearchPage> searchTasks({
    String? query,
    String? workspaceId,
    String? excludeTaskId,
    int limit = 25,
    String? cursor,
  }) =>
      api.searchTasks(
        query: query,
        workspaceId: workspaceId,
        excludeTaskId: excludeTaskId,
        limit: limit,
        cursor: cursor,
      );

  @override
  Future<TaskPage> listWorkspaceTasks(
    String workspaceId, [
    TaskListQuery? query,
  ]) =>
      api.listWorkspaceTasks(workspaceId, query);

  @override
  Future<TaskDetail> createTask(
    String workspaceId,
    CreateTaskRequest request,
  ) =>
      api.createTask(workspaceId, request);

  @override
  Future<TaskDetail> getTask(String taskId) => api.getTask(taskId);

  @override
  Future<TaskDetail> updateTask(String taskId, UpdateTaskRequest request) =>
      api.updateTask(taskId, request);

  @override
  Future<void> deleteTask(String taskId) => api.deleteTask(taskId);

  @override
  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  }) =>
      api.promoteTask(taskId, workspaceId: workspaceId, request: request);

  @override
  Future<TaskScheduleState> getSchedule(String taskId) =>
      api.getSchedule(taskId);

  @override
  Future<TaskScheduleState> setSchedule(String taskId, ScheduleSpec spec) =>
      api.setSchedule(taskId, spec);

  @override
  Future<TaskScheduleState> completeOccurrence(
    String taskId, {
    String? completedAt,
  }) =>
      api.completeOccurrence(taskId, completedAt: completedAt);

  @override
  Future<List<TaskReminder>> listTaskReminders(String taskId) =>
      api.listTaskReminders(taskId);

  @override
  Future<TaskReminder> createReminder({
    required String taskId,
    required String remindAt,
    ReminderKind kind = ReminderKind.notification,
  }) =>
      api.createReminder(taskId: taskId, remindAt: remindAt, kind: kind);

  @override
  Future<PublicTaskView> getPublicPreview(
    String taskId, {
    bool? includeDescription,
    bool? includeSubtasks,
  }) =>
      api.getPublicPreview(
        taskId,
        includeDescription: includeDescription,
        includeSubtasks: includeSubtasks,
      );

  @override
  Future<TaskVisibilityState> updateTaskVisibility(
    String taskId,
    UpdateTaskVisibilityRequest request,
  ) =>
      api.updateTaskVisibility(taskId, request);

  @override
  Future<PublicTaskView> getPublicTask(String publicShareId) =>
      api.getPublicTask(publicShareId);

  @override
  Future<List<Attachment>> listAttachments(String taskId) =>
      api.listAttachments(taskId);

  @override
  Future<Attachment> uploadAttachment({
    required String taskId,
    required String filename,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) =>
      api.uploadAttachment(
        taskId: taskId,
        filename: filename,
        bytes: bytes,
        contentType: contentType,
      );

  @override
  Future<void> deleteAttachment(String attachmentId) =>
      api.deleteAttachment(attachmentId);
}

/// Default remote implementation of [PlanningRepository].
class RemotePlanningRepository implements PlanningRepository {
  const RemotePlanningRepository(this.api);

  final TasksApiClient api;

  @override
  Future<List<GoalSummary>> listGoals({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  }) =>
      api.listGoals(
        workspaceId: workspaceId,
        horizon: horizon,
        horizonKey: horizonKey,
      );

  @override
  Future<GoalDetail> createGoal(CreateGoalRequest request) =>
      api.createGoal(request);

  @override
  Future<GoalDetail> getGoal(String goalId) => api.getGoal(goalId);

  @override
  Future<GoalDetail> updateGoal(String goalId, UpdateGoalRequest request) =>
      api.updateGoal(goalId, request);

  @override
  Future<void> deleteGoal(String goalId) => api.deleteGoal(goalId);

  @override
  Future<List<GoalLink>> listGoalLinks(String goalId) =>
      api.listGoalLinks(goalId);

  @override
  Future<GoalLink> addGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) =>
      api.addGoalLink(
        goalId: goalId,
        targetType: targetType,
        targetId: targetId,
      );

  @override
  Future<void> removeGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) =>
      api.removeGoalLink(
        goalId: goalId,
        targetType: targetType,
        targetId: targetId,
      );

  @override
  Future<List<UserRole>> listRoles() => api.listRoles();

  @override
  Future<UserRole> createRole({required String name, String? description}) =>
      api.createRole(name: name, description: description);

  @override
  Future<UserRole> updateRole({
    required String roleId,
    String? name,
    PatchValue<String> description = const PatchValue<String>.absent(),
  }) =>
      api.updateRole(roleId: roleId, name: name, description: description);

  @override
  Future<void> deleteRole(String roleId) => api.deleteRole(roleId);

  @override
  Future<List<UserRoleBinding>> listRoleBindings() => api.listRoleBindings();

  @override
  Future<UserRoleBinding> setRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  }) =>
      api.setRoleBinding(
        targetType: targetType,
        targetId: targetId,
        userRoleId: userRoleId,
      );

  @override
  Future<void> removeRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
  }) =>
      api.removeRoleBinding(
        targetType: targetType,
        targetId: targetId,
      );

  @override
  Future<List<RolePlanningBucket>> getPlanningByRole({
    TaskHorizon? horizon,
    String? horizonKey,
  }) =>
      api.getPlanningByRole(horizon: horizon, horizonKey: horizonKey);
}

/// Default remote implementation of [DraftsRepository].
class RemoteDraftsRepository implements DraftsRepository {
  const RemoteDraftsRepository(this.api);

  final TasksApiClient api;

  @override
  Future<List<AiDraftSummary>> listDrafts({DraftStatus? status}) =>
      api.listDrafts(status: status);

  @override
  Future<AiDraftDetail> getDraft(String draftId) => api.getDraft(draftId);

  @override
  Future<AiDraftDetail> updateDraft(
    String draftId,
    UpdateDraftRequest request,
  ) =>
      api.updateDraft(draftId, request);

  @override
  Future<ApplyDraftResult> applyDraft(
    String draftId, [
    ApplyDraftRequest? request,
  ]) =>
      api.applyDraft(draftId, request);

  @override
  Future<AiDraftSummary> discardDraft(String draftId) =>
      api.discardDraft(draftId);
}
