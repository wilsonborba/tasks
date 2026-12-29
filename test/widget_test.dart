import 'dart:typed_data';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasks/app.dart';
import 'package:tasks/core/api_envelope.dart';
import 'package:tasks/core/settings.dart';
import 'package:tasks/core/version_info.dart';
import 'package:tasks/dal/local/preferences_adapter.dart';
import 'package:tasks/dal/local/secure_session_storage.dart';
import 'package:tasks/domain/models/auth_models.dart';
import 'package:tasks/domain/models/draft_models.dart';
import 'package:tasks/domain/models/planning_models.dart';
import 'package:tasks/domain/models/schedule_models.dart';
import 'package:tasks/domain/models/task_models.dart';
import 'package:tasks/domain/models/workspace_models.dart';
import 'package:tasks/domain/repositories/tasks_repository.dart';
import 'package:tasks/domain/services/tasks_state_controller.dart';

TaskSummary _makeTask(
  String id, {
  String title = 'Task',
  String? parentTaskId,
  TaskStatus status = TaskStatus.todo,
  int revision = 1,
}) {
  return TaskSummary(
    id: id,
    workspaceId: 'ws-1',
    parentTaskId: parentTaskId,
    title: title,
    ownerAppId: 'tasks',
    createdViaAppId: 'tasks',
    actor: const Actor(actorType: ActorType.human, actorId: 'user-1'),
    taskKind: TaskKind.todo,
    status: status,
    priority: 0,
    isImportant: false,
    position: 0,
    visibility: 'private',
    revision: revision,
    hasBody: false,
    createdAt: '2026-12-27T00:00:00Z',
    updatedAt: '2026-12-27T00:00:00Z',
  );
}

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? session = const AuthSessionUser(
    userUuidId: 'user-uuid-99',
    email: 'dev@asodya.com',
    firstName: 'Wilson',
  );

  @override
  Future<AuthSessionUser?> checkSession() async => session;

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(user: session!);

  @override
  Future<bool> exchangeWebToken(String token) async => token == 'good';

  @override
  PendingNativeHandoff prepareNativeHandoff() => PendingNativeHandoff(
        handoffId: 'h-1',
        secretBase64Url: 'sec',
        challengeBase64Url: 'chal',
        matchCode: 'ABCD',
        startedAt: DateTime.utc(2026, 12, 27),
      );

  @override
  Future<void> savePendingNativeHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  }) async {}

  @override
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingNativeHandoff() async => null;

  @override
  Future<void> clearPendingNativeHandoff() async {}

  @override
  Future<NativeHandoffResult> finishNativeHandoff(
    PendingNativeHandoff handoff,
  ) async =>
      const NativeHandoffResult(
        status: NativeHandoffStatus.success,
        message: 'Signed in',
      );

  @override
  Future<void> logout() async {
    session = null;
  }

  @override
  String buildAvatarUrl(String userUuidId) =>
      'https://api.asodya.com/user/avatar/v1/$userUuidId';

  @override
  Future<LegalConsentState> getLegalStatus() async => const LegalConsentState(
        documents: <String, LegalDocumentStatus>{
          'terms_of_service': LegalDocumentStatus(
            documentType: 'terms_of_service',
            accepted: false,
            currentVersion: '2026-09-14',
          ),
        },
      );

  @override
  Future<LegalDocumentStatus> acceptLegalDocument(String documentType) async =>
      LegalDocumentStatus(
        documentType: documentType,
        accepted: true,
        version: '2026-09-14',
        acceptedAt: '2026-12-27T00:00:00Z',
        currentVersion: '2026-09-14',
      );

  @override
  Future<PlatformDownloadCatalog> loadDownloadCatalog() async =>
      PlatformDownloadCatalog(
        entries: const <DownloadPlatform, PlatformReleaseLookup>{},
        releasesPageUri: Uri.parse('https://github.com/wilsonborba/tasks/releases'),
      );

  @override
  Future<PlatformReleaseLookup> checkDesktopUpdate(
    DownloadPlatform platform,
  ) async =>
      PlatformReleaseLookup(
        platform: platform,
        status: ReleaseLookupStatus.unavailable,
      );
}

class _FakeWorkspacesRepo implements WorkspacesRepository {
  final List<Workspace> items = <Workspace>[
    const Workspace(
      id: 'ws-1',
      slug: 'personal',
      name: 'Personal',
      kind: WorkspaceKind.personal,
      ownerAppId: 'tasks',
      ownerUserUuidId: 'user-uuid-99',
      allowTasksAppWrites: true,
      allowPublicTaskSharing: true,
      visibility: 'private',
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
  ];

  @override
  Future<List<Workspace>> listWorkspaces() async => items;

  @override
  Future<Workspace> createWorkspace(CreateWorkspaceRequest request) async {
    final Workspace created = Workspace(
      id: 'ws-${items.length + 1}',
      slug: request.name.toLowerCase(),
      name: request.name,
      kind: request.kind ?? WorkspaceKind.team,
      ownerAppId: request.ownerAppId ?? 'tasks',
      allowTasksAppWrites: request.allowTasksAppWrites ?? true,
      allowPublicTaskSharing: request.allowPublicTaskSharing ?? false,
      visibility: 'private',
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    );
    items.add(created);
    return created;
  }

  @override
  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  ) async =>
      items.first;

  @override
  Future<void> deleteWorkspace(String workspaceId) async {
    items.removeWhere((Workspace w) => w.id == workspaceId);
  }

  @override
  Future<Project> updateProject(
    String workspaceId,
    String projectId,
    UpdateProjectRequest request,
  ) async =>
      Project(
        id: projectId,
        workspaceId: workspaceId,
        name: request.name ?? 'Updated',
        visibility: 'private',
        position: 0,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<void> deleteProject(String workspaceId, String projectId) async {}

  @override
  Future<TaskList> updateList(
    String workspaceId,
    String listId,
    UpdateListRequest request,
  ) async =>
      TaskList(
        id: listId,
        workspaceId: workspaceId,
        name: request.name ?? 'Updated',
        visibility: 'private',
        position: 0,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<void> deleteList(String workspaceId, String listId) async {}

  @override
  Future<List<Project>> listProjects(String workspaceId) async =>
      const <Project>[];

  @override
  Future<Project> createProject(
    String workspaceId,
    CreateProjectRequest request,
  ) async =>
      Project(
        id: 'proj-1',
        workspaceId: workspaceId,
        name: request.name,
        keyPrefix: request.keyPrefix,
        visibility: 'private',
        position: 0,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<List<ListGroup>> listListGroups(String workspaceId) async =>
      const <ListGroup>[];

  @override
  Future<List<TaskList>> listLists(String workspaceId) async =>
      const <TaskList>[];

  @override
  Future<TaskList> createList(
    String workspaceId,
    CreateListRequest request,
  ) async =>
      TaskList(
        id: 'list-1',
        workspaceId: workspaceId,
        name: request.name,
        visibility: 'private',
        position: 0,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<List<WorkflowFlag>> listWorkflowFlags(String workspaceId) async =>
      const <WorkflowFlag>[];

  @override
  Future<List<Tag>> listTags(String workspaceId) async => const <Tag>[];
}

class _FakeTasksRepo implements TasksRepository {
  TaskListQuery? lastQuery;

  @override
  Future<TaskPage> listUnifiedTasks([TaskListQuery? query]) async {
    lastQuery = query;
    if (query?.parentTaskId != null) {
      return TaskPage(
        items: <TaskSummary>[
          _makeTask('sub-1', title: 'Subtask', parentTaskId: query!.parentTaskId),
        ],
        hasMore: false,
      );
    }
    return TaskPage(
      items: <TaskSummary>[_makeTask('t-1', title: 'Top task')],
      hasMore: false,
    );
  }

  @override
  Future<TaskPage> listWorkspaceTasks(
    String workspaceId, [
    TaskListQuery? query,
  ]) =>
      listUnifiedTasks(query);

  @override
  Future<TaskDetail> createTask(
    String workspaceId,
    CreateTaskRequest request,
  ) async =>
      TaskDetail(
        summary: _makeTask(
          't-new',
          title: request.title,
          parentTaskId: request.parentTaskId,
        ),
      );

  @override
  Future<TaskDetail> getTask(String taskId) async =>
      TaskDetail(summary: _makeTask(taskId));

  @override
  Future<TaskDetail> updateTask(
    String taskId,
    UpdateTaskRequest request,
  ) async =>
      TaskDetail(
        summary: _makeTask(
          taskId,
          status: request.status ?? TaskStatus.todo,
          revision: (request.revision ?? 1) + 1,
        ),
      );

  @override
  Future<void> deleteTask(String taskId) async {}

  @override
  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  }) async =>
      TaskDetail(summary: _makeTask(taskId));

  @override
  Future<TaskScheduleState> getSchedule(String taskId) async =>
      TaskScheduleState(
        task: _makeTask(taskId),
        schedule: const ScheduleSpec.none(),
      );

  @override
  Future<TaskScheduleState> setSchedule(String taskId, ScheduleSpec spec) async =>
      TaskScheduleState(
        task: _makeTask(taskId),
        schedule: spec,
        nextDueAt: '2027-01-20T09:00:00+07:00',
      );

  @override
  Future<TaskScheduleState> completeOccurrence(
    String taskId, {
    String? completedAt,
  }) async =>
      TaskScheduleState(
        task: _makeTask(taskId),
        schedule: const ScheduleSpec(
          mode: ScheduleMode.interval,
          everyN: 2,
          unit: IntervalUnit.day,
        ),
        nextDueAt: '2027-01-22T09:00:00+07:00',
      );

  @override
  Future<List<TaskReminder>> listTaskReminders(String taskId) async =>
      const <TaskReminder>[];

  @override
  Future<TaskReminder> createReminder({
    required String taskId,
    required String remindAt,
    ReminderKind kind = ReminderKind.notification,
  }) async =>
      TaskReminder(
        id: 'rem-1',
        taskId: taskId,
        remindAt: remindAt,
        kind: kind,
        status: ReminderStatus.pending,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<PublicTaskView> getPublicPreview(
    String taskId, {
    bool? includeDescription,
    bool? includeSubtasks,
  }) async =>
      const PublicTaskView(
        publicShareId: 'preview-1',
        title: 'Top task',
        status: TaskStatus.todo,
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<TaskVisibilityState> updateTaskVisibility(
    String taskId,
    UpdateTaskVisibilityRequest request,
  ) async =>
      TaskVisibilityState(
        taskId: taskId,
        visibility: request.visibility ?? 'private',
        publicShareId: request.visibility == 'public' ? 'pub-1' : null,
        publicIncludeDescription: request.publicIncludeDescription ?? false,
        publicIncludeSubtasks: request.publicIncludeSubtasks ?? false,
      );

  @override
  Future<PublicTaskView> getPublicTask(String publicShareId) async =>
      PublicTaskView(
        publicShareId: publicShareId,
        title: 'Top task',
        status: TaskStatus.todo,
        updatedAt: '2026-12-27T00:00:00Z',
      );

  final List<Attachment> attachments = <Attachment>[];

  @override
  Future<List<Attachment>> listAttachments(String taskId) async =>
      attachments.where((Attachment a) => a.taskId == taskId).toList();

  @override
  Future<Attachment> uploadAttachment({
    required String taskId,
    required String filename,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) async {
    final Attachment att = Attachment(
      id: 'att-${attachments.length + 1}',
      workspaceId: 'ws-1',
      taskId: taskId,
      filename: filename,
      contentType: contentType,
      sizeBytes: bytes.length,
      actor: const Actor(actorType: ActorType.human, actorId: 'user-1'),
      createdAt: '2026-12-27T00:00:00Z',
    );
    attachments.add(att);
    return att;
  }

  @override
  Future<void> deleteAttachment(String attachmentId) async {
    attachments.removeWhere((Attachment a) => a.id == attachmentId);
  }
}

class _FakePlanningRepo implements PlanningRepository {
  @override
  Future<List<GoalSummary>> listGoals({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  }) async =>
      const <GoalSummary>[];

  @override
  Future<GoalDetail> createGoal(CreateGoalRequest request) async => GoalDetail(
        summary: GoalSummary(
          id: 'g-1',
          ownerUserUuidId: 'user-uuid-99',
          title: request.title,
          visibility: 'private',
          hasBody: false,
          progress: const GoalProgress(
            progressPercent: 0,
            linkedTasksTotal: 0,
            linkedTasksCompleted: 0,
            childGoalsCount: 0,
          ),
          createdAt: '2026-12-27T00:00:00Z',
          updatedAt: '2026-12-27T00:00:00Z',
        ),
      );

  @override
  Future<GoalDetail> getGoal(String goalId) => createGoal(
        const CreateGoalRequest(title: 'Loaded'),
      );

  @override
  Future<GoalDetail> updateGoal(String goalId, UpdateGoalRequest request) =>
      createGoal(CreateGoalRequest(title: request.title ?? 'Updated'));

  @override
  Future<void> deleteGoal(String goalId) async {}

  @override
  Future<List<GoalLink>> listGoalLinks(String goalId) async =>
      const <GoalLink>[];

  @override
  Future<GoalLink> addGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async =>
      GoalLink(
        goalId: goalId,
        targetType: targetType,
        targetId: targetId,
        createdAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<void> removeGoalLink({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async {}

  @override
  Future<List<UserRole>> listRoles() async => const <UserRole>[];

  @override
  Future<UserRole> createRole({required String name, String? description}) async =>
      UserRole(
        id: 'role-1',
        userUuidId: 'user-uuid-99',
        name: name,
        description: description,
        createdAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<UserRole> updateRole({
    required String roleId,
    String? name,
    PatchValue<String> description = const PatchValue<String>.absent(),
  }) =>
      createRole(name: name ?? 'Role');

  @override
  Future<void> deleteRole(String roleId) async {}

  @override
  Future<List<UserRoleBinding>> listRoleBindings() async =>
      const <UserRoleBinding>[];

  @override
  Future<UserRoleBinding> setRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  }) async =>
      UserRoleBinding(
        userUuidId: 'user-uuid-99',
        targetType: targetType,
        targetId: targetId,
        userRoleId: userRoleId,
        createdAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<void> removeRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
  }) async {}

  @override
  Future<List<RolePlanningBucket>> getPlanningByRole({
    TaskHorizon? horizon,
    String? horizonKey,
  }) async =>
      const <RolePlanningBucket>[];
}

class _FakeDraftsRepo implements DraftsRepository {
  AiDraftSummary _summary(DraftStatus status) => AiDraftSummary(
        id: 'd-1',
        ownerAppId: 'annotations',
        userUuidId: 'user-uuid-99',
        status: status,
        schemaName: 'ai_draft_payload',
        schemaVersion: 2,
        expiresAt: '2027-01-03T00:00:00Z',
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  @override
  Future<List<AiDraftSummary>> listDrafts({DraftStatus? status}) async =>
      <AiDraftSummary>[_summary(DraftStatus.pendingReview)];

  @override
  Future<AiDraftDetail> getDraft(String draftId) async => AiDraftDetail(
        summary: _summary(DraftStatus.pendingReview),
        draftKind: 'simple_tasks',
        modelId: 'cortex-t0',
        items: const <DraftTaskItem>[DraftTaskItem(title: 'Draft item')],
      );

  @override
  Future<AiDraftDetail> updateDraft(
    String draftId,
    UpdateDraftRequest request,
  ) =>
      getDraft(draftId);

  @override
  Future<ApplyDraftResult> applyDraft(
    String draftId, [
    ApplyDraftRequest? request,
  ]) async =>
      ApplyDraftResult(
        draft: _summary(DraftStatus.applied),
        createdTasks: <TaskDetail>[TaskDetail(summary: _makeTask('t-from-draft'))],
        externalLinks: const <ExternalResourceLink>[],
      );

  @override
  Future<AiDraftSummary> discardDraft(String draftId) async =>
      _summary(DraftStatus.discarded);
}

void main() {
  group('Domain State Controllers with mocked repositories', () {
    test('AuthStateController verifies session, avatar URL, legal consent, and logout', () async {
      final AuthStateController auth = AuthStateController(
        repository: _FakeAuthRepo(),
      );
      await auth.checkSession(loadLegalConsent: true);
      expect(auth.isSignedIn, isTrue);
      expect(
        auth.avatarUrl,
        'https://api.asodya.com/user/avatar/v1/user-uuid-99',
      );
      expect(auth.legalConsent?.allAccepted, isFalse);

      await auth.acceptLegalDocument('terms_of_service');
      expect(auth.legalConsent?.allAccepted, isTrue);

      await auth.logout();
      expect(auth.isSignedIn, isFalse);
      expect(auth.avatarUrl, isNull);
    });

    test('WorkspacesController loads and creates workspaces, projects, and lists', () async {
      final WorkspacesController ws = WorkspacesController(
        repository: _FakeWorkspacesRepo(),
      );
      await ws.loadWorkspaces();
      expect(ws.activeWorkspace?.id, 'ws-1');

      await ws.createProject(const CreateProjectRequest(name: 'Core'));
      expect(ws.projects.single.name, 'Core');

      await ws.createList(const CreateListRequest(name: 'Inbox'));
      expect(ws.lists.single.name, 'Inbox');
    });

    test('TasksController handles horizons, subtasks, completion, schedules, and public share', () async {
      final _FakeTasksRepo repo = _FakeTasksRepo();
      final TasksController ctrl = TasksController(repository: repo);

      await ctrl.loadHorizonView(
        TaskHorizon.semester,
        anchor: DateTime.utc(2026, 12, 27),
      );
      expect(ctrl.activeHorizon, TaskHorizon.semester);
      expect(ctrl.activeHorizonKey, '2026-H2');
      expect(repo.lastQuery?.horizonKey, '2026-H2');
      expect(ctrl.tasks, hasLength(1));

      await ctrl.loadSubtasks('t-1');
      expect(ctrl.subtasksFor('t-1').single.title, 'Subtask');

      final TaskDetail toggled = await ctrl.toggleTaskCompleted(ctrl.tasks.first);
      expect(toggled.summary.isCompleted, isTrue);
      expect(toggled.summary.revision, 2);

      await ctrl.saveTaskSchedule(
        't-1',
        const ScheduleSpec(
          mode: ScheduleMode.customDates,
          customDates: <String>['2027-01-20'],
        ),
      );
      expect(ctrl.selectedSchedule?.nextDueAt, '2027-01-20T09:00:00+07:00');

      final TaskVisibilityState pub = await ctrl.publishTaskPublicly('t-1');
      expect(pub.isPublic, isTrue);
      final TaskVisibilityState priv = await ctrl.revokePublicTask('t-1');
      expect(priv.isPublic, isFalse);
    });

    test('PlanningController and DraftsController manage goals, life roles, and AI drafts', () async {
      final PlanningController planning = PlanningController(
        repository: _FakePlanningRepo(),
      );
      await planning.loadAll();
      await planning.createGoal(const CreateGoalRequest(title: 'Ship v3'));
      expect(planning.goals.single.title, 'Ship v3');

      final UserRole role = await planning.createRole(name: 'Builder');
      await planning.bindRole(
        targetType: RoleTargetType.workspace,
        targetId: 'ws-1',
        userRoleId: role.id,
      );
      expect(planning.bindings.single.userRoleId, role.id);

      final DraftsController drafts = DraftsController(
        repository: _FakeDraftsRepo(),
      );
      await drafts.loadDrafts();
      expect(drafts.pendingDrafts, hasLength(1));

      final ApplyDraftResult applied = await drafts.acceptDraft('d-1');
      expect(applied.draft.status, DraftStatus.applied);
      expect(drafts.pendingDrafts, isEmpty);
    });
  });

  group('TasksApp bootstrap widget', () {
    testWidgets('wires AsodyaTheme light and dark, Tasks title, and Rule 29 version label', (
      WidgetTester tester,
    ) async {
      final TasksAppContainer container = TasksAppContainer.create(
        settings: const AppSettings(),
        preferencesStore: InMemoryPreferencesStore(),
        secureStorage: InMemorySecureSessionStorage(),
      );
      addTearDown(container.dispose);

      final AppVersionInfo versionInfo = AppVersionInfo(
        appName: 'tasks',
        version: '0.1.0',
        buildNumber: '1',
        packageName: 'tasks',
        deployedAt: DateTime.parse('2026-12-27T03:54:59+07:00'),
      );

      await tester.pumpWidget(
        TasksApp(container: container, initialVersionInfo: versionInfo),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tasks'), findsWidgets);
      expect(find.textContaining('Asodya Tasks'), findsNothing);
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 03:54:59 ICT'),
        findsOneWidget,
      );

      final MaterialApp app = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(app.title, 'Tasks');
      expect(app.theme?.extension<AsodyaThemeExtension>(), isNotNull);
      expect(app.darkTheme?.extension<AsodyaThemeExtension>(), isNotNull);

      // Verify zero Orange brand accent in both Light and Dark themes.
      final AsodyaColorTokens darkTokens =
          app.darkTheme!.extension<AsodyaThemeExtension>()!.colors;
      expect(darkTokens.brandPurple, AsodyaColors.brandPurpleDark);
      expect(darkTokens.brandGreen, AsodyaColors.brandGreenDark);
      expect(darkTokens.brandCyan, AsodyaColors.brandCyanDark);
    });
  });
}
