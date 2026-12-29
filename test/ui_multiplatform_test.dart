import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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
import 'package:tasks/presentation/frontend/components/parent_task_picker_sheet.dart';
import 'package:tasks/presentation/frontend/components/task_structured_filter_bar.dart';
import 'package:tasks/presentation/frontend/widgets/onboarding/tasks_native_onboarding_view.dart';
import 'package:tasks/presentation/frontend/widgets/public/tasks_downloads_view.dart';
import 'package:tasks/presentation/frontend/widgets/public/tasks_home_view.dart';
import 'package:tasks/presentation/frontend/widgets/public/tasks_landing_visuals.dart';
import 'package:tasks/presentation/frontend/widgets/public/tasks_overview_view.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/ai_drafts_view.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/goals_roles_view.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/public_share_sheet.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/recurrence_builder_sheet.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/task_detail_inspector.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/tasks_horizon_list_view.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/tasks_kanban_view.dart';
import 'package:tasks/presentation/frontend/widgets/workspace/tasks_workspace_view.dart';

// Valid 1x1 transparent PNG bytes to avoid NetworkImage HTTP errors in tests.
final Uint8List _transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final AppVersionInfo _testVersion = AppVersionInfo(
  appName: 'tasks',
  version: '0.1.0',
  buildNumber: '1',
  packageName: 'tasks',
  deployedAt: DateTime.parse('2026-12-27T03:54:59+07:00'),
);

TaskSummary _task(
  String id, {
  String workspaceId = 'ws-personal',
  String title = 'Ship Tasks v3',
  String? parentTaskId,
  TaskStatus status = TaskStatus.todo,
  TaskKind kind = TaskKind.todo,
  String? projectId,
  String? listId,
  String? dueDate,
  int priority = 2,
  bool isImportant = false,
  String visibility = 'private',
  int revision = 1,
}) {
  return TaskSummary(
    id: id,
    workspaceId: workspaceId,
    projectId: projectId,
    listId: listId,
    parentTaskId: parentTaskId,
    title: title,
    ownerAppId: 'tasks',
    createdViaAppId: 'tasks',
    actor: const Actor(actorType: ActorType.human, actorId: 'user-uuid-42'),
    taskKind: kind,
    status: status,
    priority: priority,
    isImportant: isImportant,
    dueDate: dueDate,
    position: 0,
    visibility: visibility,
    revision: revision,
    hasBody: true,
    createdAt: '2026-12-27T00:00:00Z',
    updatedAt: '2026-12-27T00:00:00Z',
  );
}

class _StubAuthRepo implements AuthRepository {
  _StubAuthRepo({
    this.session,
    this.exchangeOk = true,
    this.legalAccepted = true,
    this.desktopUpdateOverride,
  });

  AuthSessionUser? session;
  bool exchangeOk;
  bool legalAccepted;
  PlatformReleaseLookup? desktopUpdateOverride;
  final List<String> acceptedDocs = <String>[];

  @override
  Future<AuthSessionUser?> checkSession() async => session;

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(user: session!);

  @override
  Future<bool> exchangeWebToken(String token) async {
    if (exchangeOk && token == 'valid-token-99') {
      session ??= const AuthSessionUser(
        userUuidId: 'user-uuid-42',
        email: 'wilson@asodya.com',
        firstName: 'Wilson',
        accessLevel: 1,
      );
      return true;
    }
    return false;
  }

  @override
  PendingNativeHandoff prepareNativeHandoff() => PendingNativeHandoff(
        handoffId: 'handoff-1',
        secretBase64Url: 'secret-1',
        challengeBase64Url: 'challenge-1',
        matchCode: 'W7K2',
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
  ) async {
    session = const AuthSessionUser(
      userUuidId: 'user-uuid-42',
      email: 'wilson@asodya.com',
      firstName: 'Wilson',
      accessLevel: 3,
    );
    return const NativeHandoffResult(
      status: NativeHandoffStatus.success,
      message: 'Signed in from Bangkok, Thailand',
    );
  }

  @override
  Future<void> logout() async {
    session = null;
  }

  @override
  String buildAvatarUrl(String userUuidId) =>
      'https://api.asodya.com/user/avatar/v1/$userUuidId';

  @override
  Future<LegalConsentState> getLegalStatus() async => LegalConsentState(
        documents: <String, LegalDocumentStatus>{
          'terms_of_service': LegalDocumentStatus(
            documentType: 'terms_of_service',
            accepted: legalAccepted || acceptedDocs.contains('terms_of_service'),
            currentVersion: '2026-12-01',
          ),
          'privacy_policy': LegalDocumentStatus(
            documentType: 'privacy_policy',
            accepted: legalAccepted || acceptedDocs.contains('privacy_policy'),
            currentVersion: '2026-12-01',
          ),
        },
      );

  @override
  Future<LegalDocumentStatus> acceptLegalDocument(String documentType) async {
    acceptedDocs.add(documentType);
    return LegalDocumentStatus(
      documentType: documentType,
      accepted: true,
      version: '2026-12-01',
      acceptedAt: '2026-12-27T00:00:00Z',
      currentVersion: '2026-12-01',
    );
  }

  @override
  Future<PlatformDownloadCatalog> loadDownloadCatalog() async {
    return PlatformDownloadCatalog(
      entries: <DownloadPlatform, PlatformReleaseLookup>{
        DownloadPlatform.linux: PlatformReleaseLookup(
          platform: DownloadPlatform.linux,
          status: ReleaseLookupStatus.available,
          asset: ReleaseAssetMetadata(
            platform: DownloadPlatform.linux,
            version: '0.1.0',
            filename: 'tasks-linux-x64-0.1.0.tar.gz',
            sizeBytes: 18454938,
            sha256:
                '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
            downloadUrl: Uri.parse(
              'https://api.asodya.com/apps/tasks/v1/downloads/linux-x64/tar.gz',
            ),
            installCommand:
                'curl -fsSL https://tasks.asodya.com/install.sh | bash',
          ),
        ),
        DownloadPlatform.macos: PlatformReleaseLookup(
          platform: DownloadPlatform.macos,
          status: ReleaseLookupStatus.available,
          asset: ReleaseAssetMetadata(
            platform: DownloadPlatform.macos,
            version: '0.1.0',
            filename: 'tasks-macos-0.1.0.dmg',
            sizeBytes: 24117248,
            sha256:
                'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
            downloadUrl: Uri.parse(
              'https://api.asodya.com/apps/tasks/v1/downloads/macos/installer.dmg',
            ),
          ),
        ),
        DownloadPlatform.android: PlatformReleaseLookup(
          platform: DownloadPlatform.android,
          status: ReleaseLookupStatus.available,
          asset: ReleaseAssetMetadata(
            platform: DownloadPlatform.android,
            version: '0.1.0',
            filename: 'tasks-android-0.1.0.apk',
            sizeBytes: 15728640,
            sha256:
                'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210',
            downloadUrl: Uri.parse(
              'https://api.asodya.com/apps/tasks/v1/downloads/android/apk',
            ),
          ),
        ),
        DownloadPlatform.ios: const PlatformReleaseLookup(
          platform: DownloadPlatform.ios,
          status: ReleaseLookupStatus.unavailable,
        ),
      },
      releasesPageUri:
          Uri.parse('https://github.com/wilsonborba/tasks/releases'),
    );
  }

  @override
  Future<PlatformReleaseLookup> checkDesktopUpdate(
    DownloadPlatform platform,
  ) async {
    if (desktopUpdateOverride != null) {
      return desktopUpdateOverride!;
    }
    final PlatformDownloadCatalog catalog = await loadDownloadCatalog();
    return catalog[platform] ??
        PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.unavailable,
        );
  }
}

class _StubWorkspacesRepo implements WorkspacesRepository {
  final List<Workspace> workspaces = <Workspace>[
    const Workspace(
      id: 'ws-personal',
      slug: 'personal',
      name: 'Personal',
      kind: WorkspaceKind.personal,
      ownerAppId: 'tasks',
      ownerUserUuidId: 'user-uuid-42',
      allowTasksAppWrites: true,
      allowPublicTaskSharing: true,
      visibility: 'private',
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
    const Workspace(
      id: 'ws-annotations',
      slug: 'annotations',
      name: 'Annotations',
      kind: WorkspaceKind.app,
      ownerAppId: 'annotations',
      allowTasksAppWrites: true,
      allowPublicTaskSharing: true,
      visibility: 'private',
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
  ];

  final List<Project> projects = <Project>[
    const Project(
      id: 'proj-1',
      workspaceId: 'ws-personal',
      name: 'Core Platform',
      keyPrefix: 'CORE',
      visibility: 'private',
      position: 0,
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
  ];

  final List<TaskList> lists = <TaskList>[
    const TaskList(
      id: 'list-1',
      workspaceId: 'ws-personal',
      name: 'Inbox',
      visibility: 'private',
      position: 0,
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
  ];

  @override
  Future<List<Workspace>> listWorkspaces() async => workspaces;

  @override
  Future<Workspace> createWorkspace(CreateWorkspaceRequest request) async {
    final Workspace created = Workspace(
      id: 'ws-${workspaces.length + 1}',
      slug: request.name.toLowerCase(),
      name: request.name,
      kind: request.kind ?? WorkspaceKind.team,
      ownerAppId: request.ownerAppId ?? 'tasks',
      allowTasksAppWrites: true,
      allowPublicTaskSharing: true,
      visibility: 'private',
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    );
    workspaces.add(created);
    return created;
  }

  @override
  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  ) async =>
      workspaces.first;

  @override
  Future<void> deleteWorkspace(String workspaceId) async {
    workspaces.removeWhere((Workspace w) => w.id == workspaceId);
  }

  @override
  Future<Project> updateProject(
    String workspaceId,
    String projectId,
    UpdateProjectRequest request,
  ) async {
    final Project existing =
        projects.firstWhere((Project p) => p.id == projectId);
    final Project updated = Project(
      id: existing.id,
      workspaceId: existing.workspaceId,
      name: request.name ?? existing.name,
      keyPrefix: request.keyPrefix.isPresent
          ? request.keyPrefix.value
          : existing.keyPrefix,
      visibility: existing.visibility,
      position: existing.position,
      createdAt: existing.createdAt,
      updatedAt: '2026-12-29T00:00:00Z',
    );
    final int idx = projects.indexWhere((Project p) => p.id == projectId);
    if (idx >= 0) projects[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteProject(String workspaceId, String projectId) async {
    projects.removeWhere((Project p) => p.id == projectId);
    lists.removeWhere((TaskList l) => l.projectId == projectId);
  }

  @override
  Future<TaskList> updateList(
    String workspaceId,
    String listId,
    UpdateListRequest request,
  ) async {
    final TaskList existing = lists.firstWhere((TaskList l) => l.id == listId);
    final TaskList updated = TaskList(
      id: existing.id,
      workspaceId: existing.workspaceId,
      projectId: request.projectId.isPresent
          ? request.projectId.value
          : existing.projectId,
      listGroupId: existing.listGroupId,
      name: request.name ?? existing.name,
      visibility: existing.visibility,
      position: existing.position,
      createdAt: existing.createdAt,
      updatedAt: '2026-12-29T00:00:00Z',
    );
    final int idx = lists.indexWhere((TaskList l) => l.id == listId);
    if (idx >= 0) lists[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteList(String workspaceId, String listId) async {
    lists.removeWhere((TaskList l) => l.id == listId);
  }

  @override
  Future<List<Project>> listProjects(String workspaceId) async => projects;

  @override
  Future<Project> createProject(
    String workspaceId,
    CreateProjectRequest request,
  ) async {
    final Project p = Project(
      id: 'proj-${projects.length + 1}',
      workspaceId: workspaceId,
      name: request.name,
      keyPrefix: request.keyPrefix,
      visibility: 'private',
      position: projects.length,
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    );
    projects.add(p);
    return p;
  }

  @override
  Future<List<ListGroup>> listListGroups(String workspaceId) async =>
      const <ListGroup>[];

  @override
  Future<List<TaskList>> listLists(String workspaceId) async => lists;

  @override
  Future<TaskList> createList(
    String workspaceId,
    CreateListRequest request,
  ) async {
    final TaskList l = TaskList(
      id: 'list-${lists.length + 1}',
      workspaceId: workspaceId,
      projectId: request.projectId,
      name: request.name,
      visibility: 'private',
      position: lists.length,
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    );
    lists.add(l);
    return l;
  }

  @override
  Future<List<WorkflowFlag>> listWorkflowFlags(String workspaceId) async =>
      const <WorkflowFlag>[];

  @override
  Future<List<Tag>> listTags(String workspaceId) async => const <Tag>[];
}

class _StubTasksRepo implements TasksRepository {
  final List<TaskSummary> tasks = <TaskSummary>[
    _task('t-1', title: 'Write release checklist', status: TaskStatus.todo),
    _task(
      't-2',
      title: 'Build Kanban columns',
      status: TaskStatus.inProgress,
      kind: TaskKind.workItem,
      projectId: 'proj-1',
    ),
  ];

  final Map<String, List<TaskSummary>> subtasks = <String, List<TaskSummary>>{
    't-1': <TaskSummary>[
      _task('sub-1', title: 'Verify checksums', parentTaskId: 't-1'),
    ],
  };

  TaskListQuery? lastQuery;
  int? simulatePageSize;
  int listCallCount = 0;
  ScheduleSpec? savedSchedule;
  UpdateTaskVisibilityRequest? lastVisibilityUpdate;
  String? lastUpdatedTaskId;
  UpdateTaskRequest? lastUpdateRequest;
  bool failPublicTask = false;

  TaskPage _slicePage(List<TaskSummary> source, TaskListQuery? query) {
    final int? pageSize = simulatePageSize;
    if (pageSize == null || pageSize <= 0) {
      return TaskPage(items: List<TaskSummary>.from(source), hasMore: false);
    }
    final int offset = int.tryParse(query?.cursor ?? '') ?? 0;
    final int end = (offset + pageSize).clamp(0, source.length);
    final bool hasMore = end < source.length;
    return TaskPage(
      items: offset >= source.length
          ? const <TaskSummary>[]
          : source.sublist(offset, end),
      nextCursor: hasMore ? '$end' : null,
      hasMore: hasMore,
    );
  }

  @override
  Future<TaskPage> listUnifiedTasks([TaskListQuery? query]) async {
    lastQuery = query;
    listCallCount += 1;
    if (query?.parentTaskId != null) {
      return TaskPage(
        items: subtasks[query!.parentTaskId!] ?? const <TaskSummary>[],
        hasMore: false,
      );
    }
    return _slicePage(tasks, query);
  }

  @override
  Future<TaskPage> listWorkspaceTasks(
    String workspaceId, [
    TaskListQuery? query,
  ]) async {
    lastQuery = query;
    listCallCount += 1;
    if (query?.parentTaskId != null) {
      return TaskPage(
        items: subtasks[query!.parentTaskId!] ?? const <TaskSummary>[],
        hasMore: false,
      );
    }
    final List<TaskSummary> filtered = tasks
        .where((TaskSummary t) => t.workspaceId == workspaceId)
        .toList(growable: false);
    return _slicePage(filtered, query);
  }

  int _nextCreatedId = 100;

  @override
  Future<TaskDetail> createTask(
    String workspaceId,
    CreateTaskRequest request,
  ) async {
    _nextCreatedId += 1;
    final TaskSummary created = _task(
      't-$_nextCreatedId',
      title: request.title,
      parentTaskId: request.parentTaskId,
      projectId: request.projectId,
      listId: request.listId,
      status: request.status ?? TaskStatus.todo,
    );
    if (request.parentTaskId != null) {
      subtasks.putIfAbsent(request.parentTaskId!, () => <TaskSummary>[]).add(
            created,
          );
    } else {
      tasks.insert(0, created);
    }
    return TaskDetail(summary: created, description: request.description);
  }

  @override
  Future<TaskDetail> getTask(String taskId) async {
    TaskSummary? found;
    for (final TaskSummary t in tasks) {
      if (t.id == taskId) {
        found = t;
        break;
      }
    }
    if (found == null) {
      for (final List<TaskSummary> bucket in subtasks.values) {
        for (final TaskSummary s in bucket) {
          if (s.id == taskId) {
            found = s;
            break;
          }
        }
        if (found != null) break;
      }
    }
    return TaskDetail(
      summary: found ?? _task(taskId),
      description: 'Initial task notes.',
    );
  }

  bool enforceRevisionMatch = false;

  @override
  Future<TaskDetail> updateTask(
    String taskId,
    UpdateTaskRequest request,
  ) async {
    lastUpdatedTaskId = taskId;
    lastUpdateRequest = request;
    final int idx = tasks.indexWhere((TaskSummary t) => t.id == taskId);
    final TaskSummary existing = idx >= 0 ? tasks[idx] : _task(taskId);
    if (enforceRevisionMatch &&
        request.revision != null &&
        request.revision != existing.revision) {
      throw const ApiException(
        statusCode: 409,
        code: 'revision_conflict',
        text: 'Task was modified by another request. Refresh and retry.',
      );
    }
    final String nextWs = request.workspaceId ?? existing.workspaceId;
    final String? nextParent = !request.parentTaskId.isPresent
        ? existing.parentTaskId
        : request.parentTaskId.value;
    final String? nextProject = !request.projectId.isPresent
        ? existing.projectId
        : request.projectId.value;
    final String? nextList = !request.listId.isPresent
        ? existing.listId
        : request.listId.value;
    final TaskSummary updated = TaskSummary(
      id: taskId,
      workspaceId: nextWs,
      projectId: nextProject,
      listId: nextList,
      parentTaskId: nextParent,
      title: request.title ?? existing.title,
      ownerAppId: existing.ownerAppId,
      createdViaAppId: existing.createdViaAppId,
      actor: existing.actor,
      taskKind: existing.taskKind,
      status: request.status ?? existing.status,
      priority: request.priority ?? existing.priority,
      isImportant: request.isImportant ?? existing.isImportant,
      position: existing.position,
      visibility: existing.visibility,
      revision: existing.revision + 1,
      hasBody: existing.hasBody,
      createdAt: existing.createdAt,
      updatedAt: existing.updatedAt,
    );
    if (idx >= 0) {
      tasks[idx] = updated;
    }
    for (final String parentKey in subtasks.keys.toList()) {
      subtasks[parentKey]!.removeWhere((TaskSummary t) => t.id == updated.id);
    }
    if (nextParent != null) {
      subtasks.putIfAbsent(nextParent, () => <TaskSummary>[]).add(updated);
    }
    return TaskDetail(summary: updated);
  }

  @override
  Future<void> deleteTask(String taskId) async {
    tasks.removeWhere((TaskSummary t) => t.id == taskId);
    subtasks.remove(taskId);
    for (final List<TaskSummary> bucket in subtasks.values) {
      bucket.removeWhere((TaskSummary t) => t.id == taskId);
    }
  }

  @override
  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  }) async {
    final TaskSummary updated = _task(
      taskId,
      kind: request?.targetKind ?? TaskKind.workItem,
    );
    return TaskDetail(summary: updated);
  }

  @override
  Future<TaskScheduleState> getSchedule(String taskId) async =>
      TaskScheduleState(
        task: _task(taskId),
        schedule: savedSchedule ?? const ScheduleSpec.none(),
      );

  @override
  Future<TaskScheduleState> setSchedule(String taskId, ScheduleSpec spec) async {
    savedSchedule = spec;
    final int idx = tasks.indexWhere((TaskSummary t) => t.id == taskId);
    final TaskSummary existing = idx >= 0 ? tasks[idx] : _task(taskId);
    final TaskSummary bumped = TaskSummary(
      id: existing.id,
      workspaceId: existing.workspaceId,
      projectId: existing.projectId,
      listId: existing.listId,
      parentTaskId: existing.parentTaskId,
      title: existing.title,
      ownerAppId: existing.ownerAppId,
      createdViaAppId: existing.createdViaAppId,
      actor: existing.actor,
      taskKind: existing.taskKind,
      status: existing.status,
      priority: existing.priority,
      isImportant: existing.isImportant,
      position: existing.position,
      visibility: existing.visibility,
      revision: existing.revision + 1,
      hasBody: existing.hasBody,
      nextDueAt: '2027-01-20T09:00:00+07:00',
      createdAt: existing.createdAt,
      updatedAt: existing.updatedAt,
    );
    if (idx >= 0) {
      tasks[idx] = bumped;
    }
    return TaskScheduleState(
      task: bumped,
      schedule: spec,
      nextDueAt: '2027-01-20T09:00:00+07:00',
    );
  }

  @override
  Future<TaskScheduleState> completeOccurrence(
    String taskId, {
    String? completedAt,
  }) async =>
      TaskScheduleState(
        task: _task(taskId),
        schedule: savedSchedule ?? const ScheduleSpec.none(),
        nextDueAt: '2027-03-04T09:00:00+07:00',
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
      PublicTaskView(
        publicShareId: 'pub-share-42',
        title: 'Write release checklist',
        status: TaskStatus.todo,
        updatedAt: '2026-12-27T00:00:00Z',
        description:
            includeDescription == true ? 'Sanitized public summary.' : null,
        subtasks: includeSubtasks == true
            ? const <PublicSubtaskView>[
                PublicSubtaskView(
                  title: 'Verify checksums',
                  status: TaskStatus.todo,
                  isCompleted: false,
                ),
              ]
            : null,
      );

  @override
  Future<TaskVisibilityState> updateTaskVisibility(
    String taskId,
    UpdateTaskVisibilityRequest request,
  ) async {
    lastVisibilityUpdate = request;
    final bool pub = request.visibility == 'public';
    return TaskVisibilityState(
      taskId: taskId,
      visibility: pub ? 'public' : 'private',
      publicShareId: pub ? 'pub-share-42' : null,
      publicIncludeDescription: request.publicIncludeDescription ?? false,
      publicIncludeSubtasks: request.publicIncludeSubtasks ?? false,
    );
  }

  @override
  Future<PublicTaskView> getPublicTask(String publicShareId) async {
    if (failPublicTask || publicShareId == 'revoked-token') {
      throw const ApiException(
        statusCode: 404,
        code: 'not_found',
        text: 'Public task not found.',
      );
    }
    return PublicTaskView(
      publicShareId: publicShareId,
      title: 'Public Launch Checklist',
      status: TaskStatus.inProgress,
      updatedAt: '2026-12-27T12:00:00Z',
      dueDate: '2027-01-20',
      priority: 3,
      workflowFlagName: 'In Review',
      tags: const <String>['release', 'public'],
      description: 'Safe public overview for embedded note.',
      subtasks: const <PublicSubtaskView>[
        PublicSubtaskView(
          title: 'Publish signed Linux archive',
          status: TaskStatus.completed,
          isCompleted: true,
        ),
      ],
    );
  }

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
    final Attachment created = Attachment(
      id: 'att-${attachments.length + 1}',
      workspaceId: 'ws-personal',
      taskId: taskId,
      filename: filename,
      contentType: contentType,
      sizeBytes: bytes.length,
      actor: const Actor(actorType: ActorType.human, actorId: 'user-uuid-42'),
      createdAt: '2026-12-27T00:00:00Z',
    );
    attachments.add(created);
    return created;
  }

  @override
  Future<void> deleteAttachment(String attachmentId) async {
    attachments.removeWhere((Attachment a) => a.id == attachmentId);
  }
}

class _StubPlanningRepo implements PlanningRepository {
  final List<UserRole> roles = <UserRole>[
    const UserRole(
      id: 'role-1',
      userUuidId: 'user-uuid-42',
      name: 'Sportsman',
      description: 'Weekly endurance running',
      createdAt: '2026-12-27T00:00:00Z',
    ),
  ];

  final List<GoalSummary> goals = <GoalSummary>[
    const GoalSummary(
      id: 'goal-1',
      ownerUserUuidId: 'user-uuid-42',
      userRoleId: 'role-1',
      title: 'Run 600 km in 2027',
      horizon: TaskHorizon.year,
      horizonKey: '2027',
      targetValue: 600,
      currentValue: 300,
      unit: 'km',
      visibility: 'private',
      hasBody: false,
      progress: GoalProgress(
        progressPercent: 50,
        linkedTasksTotal: 4,
        linkedTasksCompleted: 2,
        childGoalsCount: 0,
      ),
      createdAt: '2026-12-27T00:00:00Z',
      updatedAt: '2026-12-27T00:00:00Z',
    ),
  ];

  @override
  Future<List<GoalSummary>> listGoals({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  }) async =>
      goals;

  @override
  Future<GoalDetail> createGoal(CreateGoalRequest request) async {
    final GoalSummary summary = GoalSummary(
      id: 'goal-${goals.length + 1}',
      ownerUserUuidId: 'user-uuid-42',
      title: request.title,
      horizon: request.horizon,
      horizonKey: request.horizonKey,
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
    );
    goals.add(summary);
    return GoalDetail(summary: summary);
  }

  @override
  Future<GoalDetail> getGoal(String goalId) async =>
      GoalDetail(summary: goals.first);

  @override
  Future<GoalDetail> updateGoal(String goalId, UpdateGoalRequest request) async =>
      GoalDetail(summary: goals.first);

  @override
  Future<void> deleteGoal(String goalId) async {
    goals.removeWhere((GoalSummary g) => g.id == goalId);
  }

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
  Future<List<UserRole>> listRoles() async => roles;

  @override
  Future<UserRole> createRole({required String name, String? description}) async {
    final UserRole created = UserRole(
      id: 'role-${roles.length + 1}',
      userUuidId: 'user-uuid-42',
      name: name,
      description: description,
      createdAt: '2026-12-27T00:00:00Z',
    );
    roles.add(created);
    return created;
  }

  @override
  Future<UserRole> updateRole({
    required String roleId,
    String? name,
    PatchValue<String> description = const PatchValue<String>.absent(),
  }) async =>
      roles.first;

  @override
  Future<void> deleteRole(String roleId) async {
    roles.removeWhere((UserRole r) => r.id == roleId);
  }

  final List<UserRoleBinding> roleBindings = <UserRoleBinding>[];

  @override
  Future<List<UserRoleBinding>> listRoleBindings() async => roleBindings;

  @override
  Future<UserRoleBinding> setRoleBinding({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  }) async =>
      UserRoleBinding(
        userUuidId: 'user-uuid-42',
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

class _StubDraftsRepo implements DraftsRepository {
  _StubDraftsRepo({this.initialDraftStatuses});

  final List<DraftStatus>? initialDraftStatuses;

  AiDraftSummary _summary(DraftStatus status, {String id = 'draft-1'}) =>
      AiDraftSummary(
        id: id,
        ownerAppId: 'annotations',
        userUuidId: 'user-uuid-42',
        sourceNoteId: 'note-88',
        status: status,
        schemaName: 'ai_draft_payload',
        schemaVersion: 2,
        expiresAt: '2027-01-03T00:00:00Z',
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );

  List<DraftTaskItem> items = const <DraftTaskItem>[
    DraftTaskItem(
      title: 'Follow up on gateway release notes',
      description: 'Extracted from project sync note.',
      suggestedDueDate: '2027-01-10',
    ),
  ];

  @override
  Future<List<AiDraftSummary>> listDrafts({DraftStatus? status}) async {
    final List<DraftStatus> statuses =
        initialDraftStatuses ?? const <DraftStatus>[DraftStatus.pendingReview];
    final List<AiDraftSummary> all = <AiDraftSummary>[
      for (int i = 0; i < statuses.length; i++)
        _summary(statuses[i], id: 'draft-${i + 1}'),
    ];
    if (status == null) return all;
    return all.where((AiDraftSummary d) => d.status == status).toList();
  }

  @override
  Future<AiDraftDetail> getDraft(String draftId) async => AiDraftDetail(
        summary: _summary(DraftStatus.pendingReview),
        draftKind: 'simple_tasks',
        modelId: 'cortex-t0',
        sourceExcerpt: 'Need to follow up on gateway release notes by Jan 10.',
        items: items,
      );

  @override
  Future<AiDraftDetail> updateDraft(
    String draftId,
    UpdateDraftRequest request,
  ) async {
    if (request.items != null) {
      items = request.items!;
    }
    return getDraft(draftId);
  }

  @override
  Future<ApplyDraftResult> applyDraft(
    String draftId, [
    ApplyDraftRequest? request,
  ]) async =>
      ApplyDraftResult(
        draft: _summary(DraftStatus.applied),
        createdTasks: <TaskDetail>[
          TaskDetail(summary: _task('t-from-draft', title: items.first.title)),
        ],
        externalLinks: const <ExternalResourceLink>[],
      );

  @override
  Future<AiDraftSummary> discardDraft(String draftId) async =>
      _summary(DraftStatus.discarded);
}

TasksAppContainer _buildContainer({
  _StubAuthRepo? authRepo,
  _StubWorkspacesRepo? workspacesRepo,
  _StubTasksRepo? tasksRepo,
  _StubPlanningRepo? planningRepo,
  _StubDraftsRepo? draftsRepo,
}) {
  return TasksAppContainer.create(
    settings: const AppSettings(),
    preferencesStore: InMemoryPreferencesStore(),
    secureStorage: InMemorySecureSessionStorage(),
    authRepositoryOverride: authRepo ?? _StubAuthRepo(),
    workspacesRepositoryOverride: workspacesRepo ?? _StubWorkspacesRepo(),
    tasksRepositoryOverride: tasksRepo ?? _StubTasksRepo(),
    planningRepositoryOverride: planningRepo ?? _StubPlanningRepo(),
    draftsRepositoryOverride: draftsRepo ?? _StubDraftsRepo(),
  );
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  group('Web Public Portfolio (AsodyaPublicShell & AsodyaFooter)', () {
    testWidgets('renders / Home with Tasks branding, interactive preview, Overview, Downloads, About/Contact links, and Rule 29 stamp', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final List<Uri> openedUris = <Uri>[];
      final List<String> replacedPaths = <String>[];
      final TasksAppContainer container = _buildContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/',
          onOpenExternalUri: (Uri uri) async {
            openedUris.add(uri);
            return true;
          },
          replaceBrowserUrl: replacedPaths.add,
        ),
      );
      await tester.pumpAndSettle();

      // AsodyaPublicShell + AsodyaFooter + zero "Asodya Tasks" prefix + zero redundant "Home" tab.
      expect(find.byType(AsodyaPublicShell), findsOneWidget);
      expect(find.byType(AsodyaFooter), findsOneWidget);
      expect(find.text('Tasks'), findsWidgets);
      expect(find.textContaining('Asodya Tasks'), findsNothing);
      expect(find.text('Home'), findsNothing);
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 03:54:59 ICT'),
        findsOneWidget,
      );

      // Single large ProductShowcase window on /: switch across List, Board, Schedules, Goals.
      expect(find.byKey(TasksProductShowcase.windowKey), findsOneWidget);
      expect(
        find.byKey(TasksProductShowcase.viewKey(TasksShowcaseTab.list)),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(TasksProductShowcase.tabKey(TasksShowcaseTab.board)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(TasksProductShowcase.viewKey(TasksShowcaseTab.board)),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(TasksProductShowcase.tabKey(TasksShowcaseTab.schedules)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(TasksProductShowcase.viewKey(TasksShowcaseTab.schedules)),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(TasksProductShowcase.tabKey(TasksShowcaseTab.goals)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(TasksProductShowcase.viewKey(TasksShowcaseTab.goals)),
        findsOneWidget,
      );

      // Navigate to /overview and verify sub-tabs & progressive simplicity story.
      await tester.tap(
        find.byKey(AsodyaPublicShell.navItemKey(AsodyaPublicNavDestination.overview)),
      );
      await tester.pumpAndSettle();
      expect(replacedPaths.last, '/overview');
      expect(find.text('From Daily To-Do to Full Workspace'), findsOneWidget);
      expect(find.byKey(AsodyaPublicShell.subTabKey('workflow')), findsOneWidget);

      await tester.tap(find.byKey(AsodyaPublicShell.subTabKey('workflow')));
      await tester.pumpAndSettle();
      expect(find.text('What, When, Who, and Why Stay Independent'), findsOneWidget);

      // Navigate to /downloads and verify ReleaseDownloadsClient catalog & checksums.
      await tester.tap(
        find.byKey(AsodyaPublicShell.navItemKey(AsodyaPublicNavDestination.downloads)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Download Tasks for Every Device'), findsOneWidget);
      expect(find.text('tasks-linux-x64-0.1.0.tar.gz'), findsOneWidget);
      expect(find.text('tasks-macos-0.1.0.dmg'), findsOneWidget);
      expect(find.text('tasks-android-0.1.0.apk'), findsNWidgets(2));
      expect(find.text('Not published yet'), findsNWidgets(2));
      expect(
        find.textContaining('0123456789abcdef0123456789abcdef'),
        findsWidgets,
      );
      expect(
        find.byKey(TasksDownloadsView.platformCardKey(DownloadPlatform.linux)),
        findsOneWidget,
      );
      await tester.tap(find.byKey(TasksDownloadsView.refreshButtonKey));
      await tester.pumpAndSettle();

      // Verify About -> asodya.com/about and Contact -> supports.asodya.com?app=tasks.
      await tester.tap(
        find.byKey(AsodyaPublicShell.navItemKey(AsodyaPublicNavDestination.about)),
      );
      await tester.tap(
        find.byKey(AsodyaPublicShell.navItemKey(AsodyaPublicNavDestination.contact)),
      );
      await tester.pumpAndSettle();
      expect(openedUris, contains(Uri.parse('https://asodya.com/about')));
      expect(
        openedUris,
        contains(Uri.parse('https://supports.asodya.com?app=tasks')),
      );

      // Clicking logo returns /.
      await tester.tap(find.byKey(AsodyaPublicShell.brandButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(TasksHomeView.primaryCtaKey), findsOneWidget);
    });

    testWidgets('/sync exchanges auth_exchange_token, clears URL token in finally, and enters workspace', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final List<String> replacedPaths = <String>[];
      final TasksAppContainer container = _buildContainer(
        authRepo: _StubAuthRepo(session: null, exchangeOk: true),
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/sync?auth_exchange_token=valid-token-99',
          replaceBrowserUrl: replacedPaths.add,
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      // Token cleared from browser history and workspace opened.
      expect(
        replacedPaths.any((String p) => p.contains('auth_exchange_token')),
        isFalse,
      );
      expect(replacedPaths, contains('/workspace'));
      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);

      // Failed /sync also clears auth_exchange_token from URL in finally.
      final List<String> failedReplaced = <String>[];
      final TasksAppContainer failedContainer = _buildContainer(
        authRepo: _StubAuthRepo(session: null, exchangeOk: false),
      );
      addTearDown(failedContainer.dispose);
      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('failed_sync_app'),
          container: failedContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/sync?auth_exchange_token=expired-tok',
          replaceBrowserUrl: failedReplaced.add,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        failedReplaced.any((String p) => p.contains('auth_exchange_token')),
        isFalse,
      );
      expect(failedReplaced, contains('/sync'));
      expect(find.text('Sign-in did not complete'), findsOneWidget);
    });

    testWidgets('/public/tasks/:token renders minimal public projection and handles revoked tasks safely', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final _StubTasksRepo tasksRepo = _StubTasksRepo();
      final TasksAppContainer container = _buildContainer(tasksRepo: tasksRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/public/tasks/pub-share-42',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Public Shared Task'), findsOneWidget);
      expect(find.text('Public Launch Checklist'), findsOneWidget);
      expect(find.text('Safe public overview for embedded note.'), findsOneWidget);
      expect(find.text('Publish signed Linux archive'), findsOneWidget);
      expect(find.textContaining('user-uuid-42'), findsNothing);

      // Revoked task renders AsodyaEmptyState cleanly.
      final TasksAppContainer revokedContainer = _buildContainer(
        tasksRepo: _StubTasksRepo()..failPublicTask = true,
      );
      addTearDown(revokedContainer.dispose);
      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('revoked_public_app'),
          container: revokedContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/public/tasks/revoked-token',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Task is private or unavailable'), findsOneWidget);
    });
  });

  group('Native Onboarding, Legal Consent Gate & Fernet Handoff (AS3.NATIVE.01)', () {
    testWidgets('shows AsodyaNativeOnboarding with zero marketing shell, enforces legal checkboxes, and completes Fernet handoff', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1080, 860));
      final List<Uri> openedUris = <Uri>[];
      final _StubAuthRepo authRepo = _StubAuthRepo(
        session: null,
        legalAccepted: false,
      );
      final TasksAppContainer container = _buildContainer(authRepo: authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: false,
          platformOverride: TargetPlatform.linux,
          onOpenExternalUri: (Uri uri) async {
            openedUris.add(uri);
            return true;
          },
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      // Zero marketing landing shell on native.
      expect(find.byType(AsodyaPublicShell), findsNothing);
      expect(find.byType(AsodyaNativeOnboarding), findsOneWidget);
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 03:54:59 ICT'),
        findsOneWidget,
      );

      // Skip info steps -> lands on mandatory non-skippable legal consent gate.
      await tester.tap(find.byKey(AsodyaNativeOnboarding.skipButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaNativeOnboarding.legalStepKey), findsOneWidget);

      // Verify Privacy Policy and Terms links open canonical central URLs.
      await tester.tap(find.byKey(AsodyaNativeOnboarding.privacyLinkKey));
      await tester.tap(find.byKey(AsodyaNativeOnboarding.termsLinkKey));
      await tester.pumpAndSettle();
      expect(openedUris, contains(AsodyaUrls.privacyPolicyUri));
      expect(openedUris, contains(AsodyaUrls.termsOfServiceUri));

      // Continue remains disabled until both checkboxes are checked.
      await tester.tap(find.byKey(AsodyaNativeOnboarding.continueButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaNativeOnboarding.legalStepKey), findsOneWidget);

      await tester.tap(find.byKey(AsodyaNativeOnboarding.privacyCheckboxKey));
      await tester.tap(find.byKey(AsodyaNativeOnboarding.termsCheckboxKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AsodyaNativeOnboarding.continueButtonKey));
      await tester.pumpAndSettle();

      // Native Fernet app_context handoff Sign-In screen.
      expect(
        find.byKey(TasksNativeEntryView.nativeSignInButtonKey),
        findsOneWidget,
      );
      await tester.tap(find.byKey(TasksNativeEntryView.nativeSignInButtonKey));
      await tester.pumpAndSettle();

      // Verify Fernet-encrypted app_context query parameter was launched on auth.asodya.com.
      expect(
        openedUris.any(
          (Uri u) =>
              u.host == 'auth.asodya.com' &&
              u.path == '/login' &&
              (u.queryParameters['app_context'] ?? '').isNotEmpty,
        ),
        isTrue,
      );
      expect(find.text('W7K2'), findsOneWidget);

      // Complete Sign-In exchanges handoff, syncs legal consent, and enters workspace.
      await tester.tap(
        find.byKey(TasksNativeEntryView.nativeCompleteHandoffKey),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(authRepo.acceptedDocs, contains('terms_of_service'));
      expect(authRepo.acceptedDocs, contains('privacy_policy'));
    });
  });

  group('Full Multi-Platform Workspace (Horizons, Kanban, Recurrence, Goals/Roles, Public Share, AI Drafts)', () {
    testWidgets('supports Horizons, Kanban, Recurrence custom dates, Public Share, Goals/Roles, AI Drafts, and admin gating', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final _StubAuthRepo authRepo = _StubAuthRepo(
        session: const AuthSessionUser(
          userUuidId: 'user-uuid-42',
          email: 'admin@asodya.com',
          firstName: 'Wilson',
          accessLevel: 1,
        ),
      );
      final _StubTasksRepo tasksRepo = _StubTasksRepo();
      final TasksAppContainer container = _buildContainer(
        authRepo: authRepo,
        tasksRepo: tasksRepo,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: false,
          platformOverride: TargetPlatform.linux,
          initialConsentAccepted: true,
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      // Verify workspace shell, bottom-left account panel shortcuts (accessLevel == 1), avatar URL, and Rule 29 stamp.
      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
        findsOneWidget,
      );
      expect(find.byKey(AsodyaWorkspaceShell.adminShortcutKey), findsOneWidget);
      expect(find.byKey(AsodyaWorkspaceShell.profileShortcutKey), findsOneWidget);
      expect(find.byKey(AsodyaWorkspaceShell.supportShortcutKey), findsOneWidget);
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();
      expect(
        container.authController.avatarUrl,
        'https://api.asodya.com/user/avatar/v1/user-uuid-42',
      );
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 03:54:59 ICT'),
        findsOneWidget,
      );

      // Quick-add a task and switch to Semester horizon filter.
      await tester.enterText(
        find.byKey(TasksHorizonListView.quickAddInputKey),
        'Prepare Q1 roadmap',
      );
      await tester.tap(find.byKey(TasksHorizonListView.quickAddButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('Prepare Q1 roadmap'), findsWidgets);

      await tester.tap(
        find.byKey(TasksHorizonListView.horizonChipKey(TaskHorizon.semester)),
      );
      await tester.pumpAndSettle();
      expect(container.tasksController.activeHorizon, TaskHorizon.semester);
      expect(tasksRepo.lastQuery?.horizon, TaskHorizon.semester);

      // Open desktop Task Detail Inspector secondary pane, add subtask, and configure Custom Dates recurrence.
      await tester.tap(find.text('Write release checklist'));
      await tester.pumpAndSettle();
      expect(find.byKey(TaskDetailInspector.inspectorKey), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(TaskDetailInspector.subtaskInputKey),
      );
      await tester.enterText(
        find.byKey(TaskDetailInspector.subtaskInputKey),
        'Sign macOS dmg artifact',
      );
      await tester.tap(find.byKey(TaskDetailInspector.addSubtaskButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('Sign macOS dmg artifact'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(TaskDetailInspector.openRecurrenceButtonKey),
      );
      await tester.tap(find.byKey(TaskDetailInspector.openRecurrenceButtonKey));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(RecurrenceBuilderSheet.modeChipKey(ScheduleMode.customDates)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(RecurrenceBuilderSheet.customDateInputKey),
        '2027-01-20',
      );
      await tester.tap(
        find.byKey(RecurrenceBuilderSheet.addCustomDateButtonKey),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(RecurrenceBuilderSheet.customDateInputKey),
        '2027-03-04',
      );
      await tester.tap(
        find.byKey(RecurrenceBuilderSheet.addCustomDateButtonKey),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(RecurrenceBuilderSheet.saveButtonKey));
      await tester.pumpAndSettle();

      expect(tasksRepo.savedSchedule?.mode, ScheduleMode.customDates);
      expect(
        tasksRepo.savedSchedule?.customDates,
        <String>['2027-01-20', '2027-03-04'],
      );

      // Open Public Share Controls, verify warning + explicit confirmation, preview, and publish.
      await tester.ensureVisible(
        find.byKey(TaskDetailInspector.openPublicShareButtonKey),
      );
      await tester.tap(find.byKey(TaskDetailInspector.openPublicShareButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('Public visibility warning'), findsOneWidget);

      await tester.tap(find.byKey(PublicShareSheet.previewButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('Public Preview Snapshot'), findsOneWidget);

      await tester.ensureVisible(find.byKey(PublicShareSheet.confirmCheckboxKey));
      await tester.tap(find.byKey(PublicShareSheet.confirmCheckboxKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(PublicShareSheet.publishButtonKey));
      await tester.pumpAndSettle();

      expect(tasksRepo.lastVisibilityUpdate?.confirmPublic, isTrue);
      expect(tasksRepo.lastVisibilityUpdate?.visibility, 'public');
      expect(
        find.textContaining('https://tasks.asodya.com/public/tasks/pub-share-42'),
        findsWidgets,
      );
      await tester.ensureVisible(find.byKey(PublicShareSheet.revokeButtonKey));
      await tester.tap(find.byKey(PublicShareSheet.revokeButtonKey));
      await tester.pumpAndSettle();
      expect(tasksRepo.lastVisibilityUpdate?.visibility, 'private');

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Switch to Kanban Board and verify horizontally bounded status columns + paging.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('board')));
      await tester.pumpAndSettle();
      expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.idea)), findsOneWidget);
      expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.todo)), findsOneWidget);
      // Completed and Cancelled are paged cleanly off initial horizontal column limit.
      expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.completed)), findsNothing);
      await tester.tap(find.byKey(TasksKanbanView.statusJumpChipKey(TaskStatus.completed)));
      await tester.pumpAndSettle();
      expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.completed)), findsOneWidget);
      // Toggle All 5 columns on demand.
      await tester.tap(find.byKey(TasksKanbanView.columnWindowModeToggleKey));
      await tester.pumpAndSettle();
      for (final TaskStatus status in TaskStatus.values) {
        expect(find.byKey(TasksKanbanView.columnKey(status)), findsOneWidget);
      }

      // Switch to Goals & Roles and verify Life Roles + Goals + Role creation.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('goals')));
      await tester.pumpAndSettle();
      expect(find.text('Sportsman'), findsOneWidget);
      expect(find.text('Role: Sportsman'), findsOneWidget);
      expect(find.text('Run 600 km in 2027'), findsOneWidget);
      expect(find.byKey(GoalsRolesView.addRoleButtonKey), findsOneWidget);
      expect(find.byKey(GoalsRolesView.addGoalButtonKey), findsOneWidget);

      await tester.tap(find.byKey(GoalsRolesView.addRoleButtonKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        'Husband',
      );
      await tester.tap(find.text('Create Role'));
      await tester.pumpAndSettle();
      expect(find.text('Husband'), findsOneWidget);

      // Switch to AI Drafts Inbox, inspect draft with AI OUTPUT badge, and apply.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('drafts')));
      await tester.pumpAndSettle();
      expect(find.text('AI OUTPUT'), findsWidgets);
      await tester.tap(find.text('Draft from note note-88'));
      await tester.pumpAndSettle();
      expect(
        find.text('Follow up on gateway release notes'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(AiDraftsView.applyDraftButtonKey));
      await tester.tap(find.byKey(AiDraftsView.applyDraftButtonKey));
      await tester.pumpAndSettle();
      expect(container.draftsController.pendingDrafts, isEmpty);
    });

    testWidgets('hides Admin shortcut for non-admin users and adapts cleanly across Tablet and Mobile breakpoints', (
      WidgetTester tester,
    ) async {
      // Non-admin user on Tablet (800 x 1024).
      _setViewport(tester, const Size(800, 1024));
      final TasksAppContainer tabletContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-77',
            email: 'member@asodya.com',
            firstName: 'Member',
            accessLevel: 3,
          ),
        ),
      );
      addTearDown(tabletContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: tabletContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: false,
          platformOverride: TargetPlatform.android,
          initialConsentAccepted: true,
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(AsodyaWorkspaceShell.tabletRailKey), findsNothing);
      expect(
        find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
        findsOneWidget,
      );
      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaWorkspaceShell.mobileDrawerKey), findsOneWidget);
      expect(
        find.byKey(AsodyaWorkspaceShell.drawerProfileShortcutKey),
        findsOneWidget,
      );
      expect(
        find.byKey(AsodyaWorkspaceShell.drawerSupportShortcutKey),
        findsOneWidget,
      );
      expect(
        find.byKey(AsodyaWorkspaceShell.drawerAdminShortcutKey),
        findsNothing,
      );
      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerCloseKey));
      await tester.pumpAndSettle();

      // Mobile breakpoint (390 x 844) renders bottom nav bar and opens modal sheet inspector.
      _setViewport(tester, const Size(390, 844));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaWorkspaceShell.mobileBottomBarKey), findsOneWidget);

      await tester.tap(find.text('Write release checklist'));
      await tester.pumpAndSettle();
      expect(find.byKey(TaskDetailInspector.inspectorKey), findsOneWidget);
    });

    testWidgets('Web / Home adapts cleanly on Mobile (390 x 844) hiding decorative desktop hero avatar', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(390, 844));
      final TasksAppContainer container = _buildContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaPublicShell), findsOneWidget);
      expect(find.byType(AsodyaFloatingAvatar), findsNothing);
      expect(find.byKey(TasksHomeView.primaryCtaKey), findsOneWidget);
    });
  });

  group('Landing Visuals, Single CTA, Hygiene & AS3.DASHBOARD.v2 Responsive Sweep', () {
    test('web/index.html declares viewport-fit=cover and lib obeys DDD and palette hygiene', () {
      final String html = File('web/index.html').readAsStringSync();
      expect(
        html,
        contains('width=device-width, initial-scale=1.0, viewport-fit=cover'),
      );

      final List<File> dartFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList();
      expect(dartFiles, isNotEmpty);

      const List<String> forbiddenOrangeHex = <String>[
        'FF9100',
        'D95B00',
        'F97316',
        'EA580C',
      ];

      for (final File file in dartFiles) {
        final String src = file.readAsStringSync();
        expect(
          src.contains('\u2014') || src.contains('\u2013'),
          isFalse,
          reason: 'Forbidden em/en dash found in ${file.path}',
        );
        expect(
          src.contains('tar -xz'),
          isFalse,
          reason: 'Forbidden raw tar -xz command found in ${file.path}',
        );
        for (final String hex in forbiddenOrangeHex) {
          expect(
            src.toUpperCase().contains(hex),
            isFalse,
            reason: 'Forbidden orange accent $hex found in ${file.path}',
          );
        }
        if (file.path.startsWith('lib/core/') ||
            file.path.startsWith('lib/domain/')) {
          expect(
            src.contains('package:flutter/material') ||
                src.contains('package:flutter/widgets') ||
                src.contains('package:flutter/cupertino') ||
                src.contains('package:asodya_ui/presentation'),
            isFalse,
            reason: 'DDD violation in ${file.path}',
          );
        }
      }
    });

    testWidgets('Landing / has strictly 1 hero primary CTA, zero hero eyebrow badges, 5 airy sections, and zero overflow across 340px to 1440px in Light and Dark themes', (
      WidgetTester tester,
    ) async {
      const List<Size> viewports = <Size>[
        Size(340, 640),
        Size(390, 844),
        Size(768, 1024),
        Size(1280, 800),
        Size(1440, 900),
      ];

      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final Size viewport in viewports) {
          _setViewport(tester, viewport);
          final TasksAppContainer container = _buildContainer();
          addTearDown(container.dispose);
          await container.preferences.setThemeMode(mode);

          await tester.pumpWidget(
            TasksApp(
              key: ValueKey<String>(
                'landing_${mode.name}_${viewport.width.toInt()}',
              ),
              container: container,
              initialVersionInfo: _testVersion,
              isWebOverride: true,
              initialRoute: '/',
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AsodyaPublicShell), findsOneWidget);
          expect(find.byKey(TasksHomeView.heroSectionKey), findsOneWidget);
          expect(find.byKey(TasksHomeView.heroHeadlineKey), findsOneWidget);
          expect(find.byKey(TasksHomeView.primaryCtaKey), findsOneWidget);
          expect(find.byType(TasksProductShowcase), findsOneWidget);
          expect(find.byType(TasksInstallStrip), findsOneWidget);
          expect(find.byType(TasksEditorialCard), findsNWidgets(5));
          expect(find.byType(TasksCyber3dIcon), findsNWidgets(5));
          expect(find.byType(AsodyaFloatingAvatar), findsNothing);

          // Zero eyebrow badge clutter in hero and strictly 1 primary CTA.
          final int heroBadges = find
              .descendant(
                of: find.byKey(TasksHomeView.heroSectionKey),
                matching: find.byType(AsodyaBadge),
              )
              .evaluate()
              .length;
          expect(heroBadges, 0);

          final int heroCtas = find
              .descendant(
                of: find.byKey(TasksHomeView.heroSectionKey),
                matching: find.byType(AsodyaButton),
              )
              .evaluate()
              .length;
          expect(heroCtas, 1);

          // Verify 4 platform install tiles & 2+3 editorial cards.
          for (final DownloadPlatform platform in DownloadPlatform.values) {
            expect(
              find.byKey(TasksInstallStrip.tileKey(platform)),
              findsOneWidget,
            );
          }
          expect(find.byKey(TasksHomeView.modeTodoCardKey), findsOneWidget);
          expect(find.byKey(TasksHomeView.modeProjectsCardKey), findsOneWidget);
          expect(
            find.byKey(TasksHomeView.featureSchedulesCardKey),
            findsOneWidget,
          );
          expect(find.byKey(TasksHomeView.featureRolesCardKey), findsOneWidget);
          expect(
            find.byKey(TasksHomeView.featureAiShareCardKey),
            findsOneWidget,
          );

          // Verify zero colored accent stripes on landing cards.
          expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);

          // Switch showcase tabs across List -> Board -> Schedules -> Goals
          // on both narrow mobile (320px) and desktop without overflow.
          for (final TasksShowcaseTab tab in TasksShowcaseTab.values) {
            final Finder tabFinder = find.byKey(TasksProductShowcase.tabKey(tab));
            await tester.ensureVisible(tabFinder);
            await tester.tap(tabFinder);
            await tester.pumpAndSettle();
            expect(
              find.byKey(TasksProductShowcase.viewKey(tab)),
              findsOneWidget,
            );
          }
        }
      }
    });

    testWidgets('TasksHomeView and TasksOverviewView have zero overflow even at 320px narrow phone width in Light and Dark themes', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(320, 640));
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<String>('narrow_home_${mode.name}'),
            theme: AsodyaTheme.light(),
            darkTheme: AsodyaTheme.dark(),
            themeMode: mode,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AsodyaSpacing.lg),
                child: TasksHomeView(
                  isSignedIn: false,
                  onPrimaryCta: () {},
                  onNavigateRoute: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final TasksShowcaseTab tab in TasksShowcaseTab.values) {
          final Finder tabFinder = find.byKey(TasksProductShowcase.tabKey(tab));
          await tester.ensureVisible(tabFinder);
          await tester.tap(tabFinder);
          await tester.pumpAndSettle();
          expect(
            find.byKey(TasksProductShowcase.viewKey(tab)),
            findsOneWidget,
          );
        }

        for (final String subTab in <String>['features', 'workflow', 'api']) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<String>('narrow_overview_${mode.name}_$subTab'),
              theme: AsodyaTheme.light(),
              darkTheme: AsodyaTheme.dark(),
              themeMode: mode,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(AsodyaSpacing.lg),
                  child: TasksOverviewView(
                    activeSubTab: subTab,
                    settings: const AppSettings(),
                    isSignedIn: false,
                    onPrimaryCta: () {},
                    onOpenUri: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('/overview (Features, Workflow, API) and /downloads render cleanly at 340px, 768px, and 1440px', (
      WidgetTester tester,
    ) async {
      const List<Size> viewports = <Size>[
        Size(340, 640),
        Size(768, 1024),
        Size(1440, 900),
      ];

      for (final String route in <String>[
        '/overview',
        '/overview/workflow',
        '/overview/api',
        '/downloads',
      ]) {
        for (final Size viewport in viewports) {
          _setViewport(tester, viewport);
          final TasksAppContainer container = _buildContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            TasksApp(
              key: ValueKey<String>('pub_${route}_${viewport.width.toInt()}'),
              container: container,
              initialVersionInfo: _testVersion,
              isWebOverride: true,
              initialRoute: route,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AsodyaPublicShell), findsOneWidget);
          if (route.startsWith('/overview') || route == '/downloads') {
            expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
          }
        }
      }
    });

    testWidgets('AS3.DASHBOARD.v2 workspace forwards versioned avatar_url, searches, and avoids overflow across 320px to 1440px in Light and Dark themes', (
      WidgetTester tester,
    ) async {
      const List<Size> viewports = <Size>[
        Size(320, 640),
        Size(390, 844),
        Size(768, 1024),
        Size(1280, 800),
        Size(1440, 900),
      ];
      const AuthSessionUser versionedUser = AuthSessionUser(
        userUuidId: 'user-uuid-42',
        email: 'wilson@asodya.com',
        firstName: 'Wilson',
        accessLevel: 1,
        avatarUrl:
            'https://api.asodya.com/user/avatar/v1/user-uuid-42?v=ref-abc123',
      );

      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final Size viewport in viewports) {
          _setViewport(tester, viewport);
          final TasksAppContainer container = _buildContainer(
            authRepo: _StubAuthRepo(session: versionedUser),
          );
          addTearDown(container.dispose);
          await container.preferences.setThemeMode(mode);
          await container.authController.checkSession(loadLegalConsent: false);

          await tester.pumpWidget(
            TasksApp(
              key: ValueKey<String>(
                'ws_${mode.name}_${viewport.width.toInt()}',
              ),
              container: container,
              initialVersionInfo: _testVersion,
              isWebOverride: true,
              initialRoute: '/workspace',
              avatarImageProviderOverride: MemoryImage(_transparentPng),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
          expect(find.byType(AsodyaWorkspaceHeader), findsOneWidget);
          expect(find.byType(AsodyaMetricStrip), findsOneWidget);
          expect(find.byType(AsodyaWorkspaceCard), findsWidgets);

          final AsodyaWorkspaceShell shell =
              tester.widget<AsodyaWorkspaceShell>(
            find.byType(AsodyaWorkspaceShell),
          );
          expect(shell.proportionalSidebar, isTrue);
          expect(shell.useEndDrawer, isTrue);
          expect(
            shell.avatarUrlOverride,
            'https://api.asodya.com/user/avatar/v1/user-uuid-42?v=ref-abc123',
          );

          if (viewport.width >= 1024) {
            expect(
              find.byKey(AsodyaWorkspaceShell.topBarSearchKey),
              findsOneWidget,
            );
            expect(
              find.byKey(AsodyaWorkspaceShell.primaryActionKey),
              findsOneWidget,
            );
            expect(find.byType(AsodyaSidebarStatusCard), findsOneWidget);
          } else {
            expect(
              find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
              findsOneWidget,
            );
          }
        }
      }
    });

    testWidgets('Top-bar search filters workspace views and Board/Goals/Drafts avoid overflow at 320px', (
      WidgetTester tester,
    ) async {
      const AuthSessionUser user = AuthSessionUser(
        userUuidId: 'user-uuid-42',
        email: 'wilson@asodya.com',
        firstName: 'Wilson',
        accessLevel: 1,
      );

      // 1. Desktop search filters horizon list cleanly.
      _setViewport(tester, const Size(1280, 800));
      final TasksAppContainer desktopContainer = _buildContainer(
        authRepo: _StubAuthRepo(session: user),
      );
      addTearDown(desktopContainer.dispose);
      await desktopContainer.authController.checkSession(loadLegalConsent: false);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('ws_search_desktop'),
          container: desktopContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Write release checklist'), findsOneWidget);
      expect(find.text('Build Kanban columns'), findsOneWidget);

      await tester.enterText(
        find.byKey(AsodyaWorkspaceShell.topBarSearchKey),
        'Kanban',
      );
      await tester.pumpAndSettle();
      expect(find.text('Write release checklist'), findsNothing);
      expect(find.text('Build Kanban columns'), findsOneWidget);

      // 2. Narrow mobile (320x640) navigation across Board, Goals, and Drafts.
      _setViewport(tester, const Size(320, 640));
      final TasksAppContainer narrowContainer = _buildContainer(
        authRepo: _StubAuthRepo(session: user),
      );
      addTearDown(narrowContainer.dispose);
      await narrowContainer.authController.checkSession(loadLegalConsent: false);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('ws_sections_320'),
          container: narrowContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      for (final String sectionId in <String>['board', 'goals', 'drafts']) {
        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.bottomNavItemKey(sectionId)),
        );
        await tester.pumpAndSettle();
      }
      expect(find.text('AI Drafts Inbox'), findsWidgets);
    });

    testWidgets('Downloads view renders 4 platform cards, proxied api.asodya.com links, source clone box, and manual iOS dialog cleanly in Light & Dark modes', (
      WidgetTester tester,
    ) async {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final Size viewport in const <Size>[
          Size(340, 720),
          Size(390, 844),
          Size(768, 1024),
          Size(1280, 900),
          Size(1440, 900),
        ]) {
          _setViewport(tester, viewport);
          final List<Uri> opened = <Uri>[];
          final TasksAppContainer container = _buildContainer();
          addTearDown(container.dispose);
          await container.preferences.setThemeMode(mode);

          await tester.pumpWidget(
            TasksApp(
              key: ValueKey<String>(
                'dl_${mode.name}_${viewport.width.toInt()}',
              ),
              container: container,
              initialVersionInfo: _testVersion,
              isWebOverride: true,
              initialRoute: '/downloads',
              onOpenExternalUri: (Uri uri) async {
                opened.add(uri);
                return true;
              },
            ),
          );
          await tester.pumpAndSettle();

          for (final DownloadPlatform platform in DownloadPlatform.values) {
            expect(
              find.byKey(TasksDownloadsView.platformCardKey(platform)),
              findsOneWidget,
            );
          }
          for (final DownloadDevice device in DownloadDevice.values) {
            expect(
              find.byKey(TasksDownloadsView.deviceCardKey(device)),
              findsOneWidget,
            );
          }
          expect(find.text('iPhone'), findsOneWidget);
          expect(find.text('iPad'), findsOneWidget);
          expect(find.text('Android Phone'), findsOneWidget);
          expect(find.text('Android Tablet'), findsOneWidget);
          expect(find.textContaining('iPadOS'), findsWidgets);
          expect(find.textContaining('Android tablets'), findsWidgets);
          expect(find.byKey(TasksDownloadsView.sourceCommandKey), findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is SelectableText &&
                  (w.data ?? '').contains(
                    'curl -fsSL https://tasks.asodya.com/install.sh | bash',
                  ),
            ),
            findsOneWidget,
          );
          expect(find.textContaining('tar -xz'), findsNothing);
          expect(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is SelectableText &&
                  (w.data ?? '').contains(
                    'api.asodya.com/apps/tasks/v1/downloads/linux-x64/tar.gz',
                  ),
            ),
            findsNothing,
          );

          if (viewport.width == 1280 && mode == ThemeMode.light) {
            for (final DownloadPlatform p in <DownloadPlatform>[
              DownloadPlatform.linux,
              DownloadPlatform.macos,
              DownloadPlatform.android,
            ]) {
              final Finder btn = find.byKey(
                TasksDownloadsView.platformDownloadKey(p),
              );
              await tester.ensureVisible(btn);
              await tester.tap(btn);
              await tester.pumpAndSettle();
            }
            expect(opened.length, 3);
            for (final Uri uri in opened) {
              expect(uri.host, 'api.asodya.com');
              expect(uri.path, startsWith('/apps/tasks/v1/downloads/'));
            }

            await tester.ensureVisible(
              find.byKey(TasksDownloadsView.iosGuideButtonKey),
            );
            await tester.tap(find.byKey(TasksDownloadsView.iosGuideButtonKey));
            await tester.pumpAndSettle();
            expect(find.text('Manual iOS and iPadOS Installation'), findsOneWidget);
            await tester.tap(find.text('Close'));
            await tester.pumpAndSettle();

            await tester.ensureVisible(
              find.byKey(TasksDownloadsView.ipadGuideButtonKey),
            );
            await tester.tap(find.byKey(TasksDownloadsView.ipadGuideButtonKey));
            await tester.pumpAndSettle();
            expect(find.text('Manual iOS and iPadOS Installation'), findsOneWidget);
            await tester.tap(find.text('Close'));
            await tester.pumpAndSettle();
          }
        }
      }
    });

    testWidgets('Task-native kinetic hero resolves theme-paired G5+G1 scenes, advances stages cleanly, and respects disableAnimations', (
      WidgetTester tester,
    ) async {
      expect(Directory('assets').existsSync(), isFalse);
      final List<File> opaqueJpgs = Directory('lib/presentation/frontend/assets')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) {
            final String lower = f.path.toLowerCase();
            return lower.endsWith('.jpg') || lower.endsWith('.jpeg');
          })
          .toList();
      expect(opaqueJpgs, isEmpty, reason: 'AS3.ASSETS.ALPHA.01 forbids JPGs');
      for (final String path in <String>[
        'web/install.sh',
        'web/favicon.png',
        'web/icons/Icon-192.png',
        'web/icons/Icon-512.png',
        'web/icons/Icon-maskable-192.png',
        'web/icons/Icon-maskable-512.png',
        TasksHomeView.lightHeroSceneAsset,
        TasksHomeView.darkHeroSceneAsset,
        '.github/workflows/apple-release.yml',
      ]) {
        expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
      }

      _setViewport(tester, const Size(1280, 900));
      for (final (ThemeMode mode, String expectedAsset) in <(ThemeMode, String)>[
        (ThemeMode.light, TasksHomeView.lightHeroSceneAsset),
        (ThemeMode.dark, TasksHomeView.darkHeroSceneAsset),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<String>('hero_scene_${mode.name}'),
            theme: AsodyaTheme.light(),
            darkTheme: AsodyaTheme.dark(),
            themeMode: mode,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AsodyaSpacing.xl),
                child: TasksHomeView(
                  isSignedIn: false,
                  onPrimaryCta: () {},
                  onNavigateRoute: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(TasksHomeView.kineticStripKey), findsOneWidget);
        expect(find.byKey(TasksHomeView.heroSceneKey), findsOneWidget);
        final Image scene =
            tester.widget<Image>(find.byKey(TasksHomeView.heroSceneKey));
        final AssetImage provider = scene.image as AssetImage;
        expect(provider.assetName, expectedAsset);

        // Kinetic strip advances smoothly through Capture -> Schedule -> Complete.
        await tester.pump(const Duration(milliseconds: 2450));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 2450));
        await tester.pumpAndSettle();
      }

      // Reduced motion disables timer cycling and renders static Complete stage.
      await tester.pumpWidget(
        MaterialApp(
          theme: AsodyaTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AsodyaSpacing.xl),
                child: TasksHomeView(
                  isSignedIn: false,
                  onPrimaryCta: () {},
                  onNavigateRoute: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(TasksHomeView.kineticStageKey(2)), findsOneWidget);
    });

    testWidgets('AS3.LAWS.v1 workspace applies accent stripe strictly to the selected task card', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      const AuthSessionUser user = AuthSessionUser(
        userUuidId: 'user-uuid-42',
        email: 'wilson@asodya.com',
        firstName: 'Wilson',
        accessLevel: 1,
      );
      final TasksAppContainer container = _buildContainer(
        authRepo: _StubAuthRepo(session: user),
      );
      addTearDown(container.dispose);
      await container.authController.checkSession(loadLegalConsent: false);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      // Zero decorative stripes on KPI metric tiles, quick-add box, or unselected tasks.
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
      expect(find.byKey(AsodyaWorkspaceCard.accentStripeKey), findsNothing);

      // Selecting one task activates the single left selection stripe.
      await tester.tap(find.text('Write release checklist'));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaWorkspaceCard.accentStripeKey), findsOneWidget);
    });

    testWidgets('AS3.CHROME.MATRIX.01 enforces 2-element 56px top bar at 390px and 768px and clean desktop chrome at 1440px', (
      WidgetTester tester,
    ) async {
      for (final Size viewport in const <Size>[
        Size(390, 844),
        Size(768, 1024),
        Size(1440, 900),
      ]) {
        _setViewport(tester, viewport);
        final TasksAppContainer publicContainer = _buildContainer();
        addTearDown(publicContainer.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: ValueKey<String>('matrix_pub_${viewport.width.toInt()}'),
            container: publicContainer,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/',
          ),
        );
        await tester.pumpAndSettle();

        final Finder topBar = find.byKey(AsodyaPublicShell.topBarKey);
        expect(topBar, findsOneWidget);
        if (viewport.width < 1024) {
          expect(
            tester.getSize(topBar).height,
            AsodyaSpacing.mobileHeaderHeight,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byKey(AsodyaPublicShell.brandButtonKey),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byKey(AsodyaPublicShell.mobileMenuButtonKey),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byType(AsodyaThemeToggle),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byType(AsodyaLanguageSelector),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byKey(AsodyaPublicShell.signInButtonKey),
            ),
            findsNothing,
          );

          await tester.tap(find.byKey(AsodyaPublicShell.mobileMenuButtonKey));
          await tester.pumpAndSettle();
          final Finder drawer = find.byKey(AsodyaPublicShell.mobileDrawerKey);
          expect(drawer, findsOneWidget);
          expect(
            tester.getSize(drawer).width,
            viewport.width >= 600
                ? AsodyaSpacing.tabletDrawerWidth
                : AsodyaSpacing.mobileDrawerWidth,
          );
          expect(
            find.descendant(
              of: drawer,
              matching: find.byType(AsodyaThemeToggle),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawer,
              matching: find.byType(AsodyaLanguageSelector),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(AsodyaPublicShell.mobileDrawerCloseKey));
          await tester.pumpAndSettle();
        } else {
          expect(
            tester.getSize(topBar).height,
            AsodyaSpacing.publicDesktopTopBarHeight,
          );
          expect(
            find.byKey(AsodyaPublicShell.mobileMenuButtonKey),
            findsNothing,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byType(AsodyaLanguageSelector),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byType(AsodyaThemeToggle),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: topBar,
              matching: find.byKey(AsodyaPublicShell.signInButtonKey),
            ),
            findsOneWidget,
          );
        }
      }

      // Workspace Desktop 1440px: top bar stays clean, sidebar bottom owns account/theme/language.
      _setViewport(tester, const Size(1440, 900));
      final TasksAppContainer wsContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
            accessLevel: 1,
          ),
        ),
      );
      addTearDown(wsContainer.dispose);
      await wsContainer.authController.checkSession(loadLegalConsent: false);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('matrix_ws_desktop'),
          container: wsContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      final Finder wsTopBar = find.byKey(AsodyaWorkspaceShell.topBarKey);
      expect(wsTopBar, findsOneWidget);
      expect(
        tester.getSize(wsTopBar).height,
        AsodyaSpacing.workspaceDesktopTopBarHeight,
      );
      expect(
        find.descendant(
          of: wsTopBar,
          matching: find.byType(AsodyaThemeToggle),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: wsTopBar,
          matching: find.byType(AsodyaLanguageSelector),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: wsTopBar,
          matching: find.byType(AsodyaUserAvatar),
        ),
        findsNothing,
      );

      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();
      final Finder panel = find.byKey(
        AsodyaWorkspaceShell.sidebarAccountPanelKey,
      );
      expect(panel, findsOneWidget);
      expect(
        find.descendant(of: panel, matching: find.byType(AsodyaThemeToggle)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.byType(AsodyaLanguageSelector),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.byKey(AsodyaWorkspaceShell.sidebarSignOutKey),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Supports live EN, PT, and TH language switching with persistence across public and workspace views', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final InMemoryPreferencesStore store = InMemoryPreferencesStore();
      final TasksAppContainer container = TasksAppContainer.create(
        settings: const AppSettings(),
        preferencesStore: store,
        secureStorage: InMemorySecureSessionStorage(),
        authRepositoryOverride: _StubAuthRepo(session: null),
        workspacesRepositoryOverride: _StubWorkspacesRepo(),
        tasksRepositoryOverride: _StubTasksRepo(),
        planningRepositoryOverride: _StubPlanningRepo(),
        draftsRepositoryOverride: _StubDraftsRepo(),
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Turn intent\ninto motion.'), findsOneWidget);

      await tester.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AsodyaLanguageSelector.optionKey('pt')));
      await tester.pumpAndSettle();

      expect(container.preferences.preferences.localeCode, 'pt');
      expect(find.text('Transforme intencao\nem movimento.'), findsOneWidget);
      expect(await store.readString('tasks.preferences.locale'), 'pt');

      await tester.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AsodyaLanguageSelector.optionKey('th')));
      await tester.pumpAndSettle();

      expect(container.preferences.preferences.localeCode, 'th');
      expect(find.text('เปลี่ยนความตั้งใจ\nให้เป็นความคืบหน้า'), findsOneWidget);
      expect(await store.readString('tasks.preferences.locale'), 'th');
    });

    testWidgets('Auto-enters workspace on / when signed in, resolves /tasks/<id> and /drafts/<id> deep links, and degrades gracefully when signed out', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final _StubTasksRepo tasksRepo = _StubTasksRepo()
        ..tasks.add(
          TaskSummary(
            id: 'task-anno-42',
            workspaceId: 'ws-annotations',
            title: 'Review highlighted specification note',
            ownerAppId: 'annotations',
            createdViaAppId: 'annotations',
            actor: const Actor(actorType: ActorType.human, actorId: 'user-uuid-42'),
            taskKind: TaskKind.todo,
            status: TaskStatus.todo,
            priority: 2,
            isImportant: true,
            position: 0,
            visibility: 'private',
            revision: 1,
            hasBody: true,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );

      // 1. Initial load on / when signed in enters workspace automatically.
      final TasksAppContainer signedInHomeContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
        ),
        tasksRepo: tasksRepo,
      );
      addTearDown(signedInHomeContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('signed_in_auto_ws'),
          container: signedInHomeContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);

      // 2. Explicit click on sidebar logo returns to / public home without bouncing back.
      await tester.tap(find.byType(AsodyaLogo).first);
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaPublicShell), findsOneWidget);
      expect(find.byKey(TasksHomeView.primaryCtaKey), findsOneWidget);
      expect(find.text('Open Workspace'), findsOneWidget);

      // 3. Signed-in /tasks/task-anno-42 deep link switches workspace and opens TaskDetailInspector.
      final TasksAppContainer deepLinkContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
        ),
        tasksRepo: tasksRepo,
      );
      addTearDown(deepLinkContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('deep_link_task'),
          container: deepLinkContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/tasks/task-anno-42',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(
        deepLinkContainer.workspacesController.activeWorkspaceId,
        'ws-annotations',
      );
      expect(
        deepLinkContainer.tasksController.selectedTask?.id,
        'task-anno-42',
      );
      expect(find.byKey(TaskDetailInspector.inspectorKey), findsOneWidget);

      // 4. Signed-in /drafts/draft-1 deep link opens AI Drafts Inbox with draft-1 loaded.
      final TasksAppContainer draftLinkContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
        ),
        tasksRepo: tasksRepo,
      );
      addTearDown(draftLinkContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('deep_link_draft'),
          container: draftLinkContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/drafts/draft-1',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(
        find.text('Follow up on gateway release notes'),
        findsOneWidget,
      );

      // 5. Signed-out /tasks/<id> and /drafts/<id> render public landing gracefully.
      for (final String path in const <String>[
        '/tasks/task-anno-42',
        '/drafts/draft-1',
      ]) {
        final TasksAppContainer signedOutContainer = _buildContainer(
          authRepo: _StubAuthRepo(session: null),
        );
        addTearDown(signedOutContainer.dispose);
        await tester.pumpWidget(
          TasksApp(
            key: ValueKey<String>('signed_out_$path'),
            container: signedOutContainer,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: path,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AsodyaPublicShell), findsOneWidget);
        expect(find.byKey(TasksHomeView.primaryCtaKey), findsOneWidget);
      }
    });

    test('AS3.COPY.PLAIN.01 rejects internal database/vendor jargon in UI copy', () {
      final List<File> presentationDartFiles = Directory('lib/presentation')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList();
      final List<File> i18nDartFiles = Directory('lib/core/i18n')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList();

      final RegExp forbiddenUiPattern = RegExp(
        'postgre'
        'sql|couch'
        'db|supa'
        'base|red'
        'is|access_level ==',
        caseSensitive: false,
      );
      for (final File file in <File>[...presentationDartFiles, ...i18nDartFiles]) {
        final String content = file.readAsStringSync();
        expect(
          forbiddenUiPattern.hasMatch(content),
          isFalse,
          reason: 'Internal jargon found in ${file.path}',
        );
      }
    });

    testWidgets('AS3.NATIVE.UPDATER.01 renders Check for Updates in macOS and Linux desktop sidebars/drawers, compares versions, and hides on Web', (
      WidgetTester tester,
    ) async {
      // 1. Web workspace must NOT display native desktop updater button.
      _setViewport(tester, const Size(1440, 900));
      final TasksAppContainer webContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
        ),
      );
      addTearDown(webContainer.dispose);
      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('updater_web'),
          container: webContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(TasksWorkspaceView.checkForUpdatesButtonKey),
        findsNothing,
      );

      // 2. macOS Desktop displays Check for Updates in sidebarPreferencesExtra and runs verified in-place self-update via AsodyaDesktopUpdater.
      AsodyaDesktopRelease? appliedRelease;
      final _RecordingDesktopUpdater fakeUpdater = _RecordingDesktopUpdater(
        onInstall: (AsodyaDesktopRelease rel) {
          appliedRelease = rel;
        },
      );
      final TasksAppContainer macContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
          desktopUpdateOverride: PlatformReleaseLookup(
            platform: DownloadPlatform.macos,
            status: ReleaseLookupStatus.available,
            asset: ReleaseAssetMetadata(
              platform: DownloadPlatform.macos,
              version: '1.6.0',
              filename: 'tasks-macos-universal.dmg',
              sizeBytes: 24117248,
              sha256:
                  'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
              downloadUrl: Uri.parse(
                'https://api.asodya.com/apps/tasks/v1/downloads/macos/installer.dmg',
              ),
            ),
          ),
        ),
      );
      addTearDown(macContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('updater_macos'),
          container: macContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: false,
          platformOverride: TargetPlatform.macOS,
          initialConsentAccepted: true,
          avatarImageProviderOverride: MemoryImage(_transparentPng),
          desktopUpdater: fakeUpdater,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();
      final Finder updateBtn =
          find.byKey(TasksWorkspaceView.checkForUpdatesButtonKey);
      expect(updateBtn, findsOneWidget);
      await tester.ensureVisible(updateBtn);
      await tester.tap(updateBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(TasksWorkspaceView.updateDialogKey), findsOneWidget);
      expect(find.text('Update available: v1.6.0'), findsOneWidget);
      expect(
        find.textContaining('abcdef0123456789abcdef0123456789'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(TasksWorkspaceView.updateDownloadButtonKey));
      await tester.pumpAndSettle();
      expect(appliedRelease, isNotNull);
      expect(appliedRelease!.platform, AsodyaDesktopPlatform.macos);
      expect(appliedRelease!.version, '1.6.0');
      expect(
        appliedRelease!.downloadUrl,
        Uri.parse(
          'https://api.asodya.com/apps/tasks/v1/downloads/macos/installer.dmg',
        ),
      );

      // 3. Linux mobile/tablet drawer (< 1024px) shows Check for Updates and reports Up to date when version matches.
      _setViewport(tester, const Size(768, 1024));
      final TasksAppContainer linuxContainer = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
          desktopUpdateOverride: PlatformReleaseLookup(
            platform: DownloadPlatform.linux,
            status: ReleaseLookupStatus.available,
            asset: ReleaseAssetMetadata(
              platform: DownloadPlatform.linux,
              version: _testVersion.version,
              filename: 'tasks-linux-x64-0.1.0.tar.gz',
              sizeBytes: 18454938,
              sha256:
                  '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
              downloadUrl: Uri.parse(
                'https://api.asodya.com/apps/tasks/v1/downloads/linux-x64/tar.gz',
              ),
            ),
          ),
        ),
      );
      addTearDown(linuxContainer.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('updater_linux_drawer'),
          container: linuxContainer,
          initialVersionInfo: _testVersion,
          isWebOverride: false,
          platformOverride: TargetPlatform.linux,
          initialConsentAccepted: true,
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
      );
      await tester.pumpAndSettle();
      final Finder drawerUpdateBtn =
          find.byKey(TasksWorkspaceView.checkForUpdatesButtonKey);
      expect(drawerUpdateBtn, findsOneWidget);
      await tester.ensureVisible(drawerUpdateBtn);
      await tester.tap(drawerUpdateBtn);
      await tester.pumpAndSettle();
      expect(find.text('Up to date'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('Aggregates cross-workspace tasks (Annotations + Personal) immediately on load and supports workspace switcher filtering', (
      WidgetTester tester,
    ) async {
      _setViewport(tester, const Size(1280, 900));
      final _StubTasksRepo tasksRepo = _StubTasksRepo();
      tasksRepo.tasks
        ..clear()
        ..add(
          TaskSummary(
            id: 'task-anno-only',
            workspaceId: 'ws-annotations',
            title: 'Follow up highlighted note in Annotations',
            ownerAppId: 'annotations',
            createdViaAppId: 'annotations',
            actor: const Actor(
              actorType: ActorType.human,
              actorId: 'user-uuid-42',
            ),
            taskKind: TaskKind.todo,
            status: TaskStatus.todo,
            priority: 2,
            isImportant: false,
            position: 0,
            visibility: 'private',
            revision: 1,
            hasBody: false,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );

      final TasksAppContainer container = _buildContainer(
        authRepo: _StubAuthRepo(
          session: const AuthSessionUser(
            userUuidId: 'user-uuid-42',
            email: 'wilson@asodya.com',
            firstName: 'Wilson',
          ),
        ),
        tasksRepo: tasksRepo,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        TasksApp(
          key: const ValueKey<String>('cross_ws_aggregation'),
          container: container,
          initialVersionInfo: _testVersion,
          isWebOverride: true,
          initialRoute: '/workspace',
          avatarImageProviderOverride: MemoryImage(_transparentPng),
        ),
      );
      await tester.pumpAndSettle();

      // Personal workspace is empty, yet Annotations task appears immediately via GET /tasks.
      expect(
        find.text('Follow up highlighted note in Annotations'),
        findsOneWidget,
      );

      // Filter explicitly to Personal workspace -> Annotations task hides.
      await tester.tap(find.byKey(TasksWorkspaceView.workspaceSwitcherKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Personal').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Follow up highlighted note in Annotations'),
        findsNothing,
      );

      // Switch back to All Workspaces -> Annotations task returns.
      await tester.tap(find.byKey(TasksWorkspaceView.workspaceSwitcherKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Workspaces').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Follow up highlighted note in Annotations'),
        findsOneWidget,
      );
    });

    testWidgets(
      'supports TaskDetailInspector expand/collapse, workspace/role/goal linking, and drag-to-nest subtask confirmation',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1440, 960));
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_expand_link_drag'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        // 1) Open TaskDetailInspector on t-1 and expand to full workspace editor
        // while keeping the normal collapsible sidebar visible.
        await tester.tap(find.text('Write release checklist'));
        await tester.pumpAndSettle();
        expect(find.byKey(TaskDetailInspector.inspectorKey), findsOneWidget);
        expect(find.byKey(TaskDetailInspector.expandButtonKey), findsOneWidget);
        expect(find.byKey(TaskDetailInspector.workspaceDropdownKey), findsOneWidget);
        expect(find.byKey(TaskDetailInspector.roleDropdownKey), findsOneWidget);

        await tester.tap(find.byKey(TaskDetailInspector.expandButtonKey));
        await tester.pumpAndSettle();
        // Expanded editor replaces the task list pane while sidebar nav stays live.
        expect(find.byKey(TaskDetailInspector.inspectorKey), findsOneWidget);
        expect(find.byKey(AsodyaWorkspaceShell.navItemKey('goals')), findsOneWidget);
        expect(find.byKey(TasksHorizonListView.quickAddInputKey), findsNothing);

        // Bind Life Role directly from TaskDetailInspector.
        await tester.ensureVisible(
          find.byKey(TaskDetailInspector.roleDropdownKey),
        );
        await tester.tap(
          find.descendant(
            of: find.byKey(TaskDetailInspector.roleDropdownKey),
            matching: find.byType(DropdownButtonFormField<String?>),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sportsman').last);
        await tester.pumpAndSettle();
        expect(
          container.planningController
              .directRoleBinding(RoleTargetType.task, 't-1')
              ?.userRoleId,
          'role-1',
        );

        // Link Goal directly from TaskDetailInspector.
        await tester.ensureVisible(find.text('+ Run 600 km in 2027'));
        await tester.tap(find.text('+ Run 600 km in 2027'));
        await tester.pumpAndSettle();
        expect(find.text('✓ Run 600 km in 2027'), findsOneWidget);

        // Change Workspace and Save -> sends workspaceId in UpdateTaskRequest.
        await tester.ensureVisible(
          find.byKey(TaskDetailInspector.workspaceDropdownKey),
        );
        await tester.tap(
          find.descendant(
            of: find.byKey(TaskDetailInspector.workspaceDropdownKey),
            matching: find.byType(DropdownButtonFormField<String>),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Annotations').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(TaskDetailInspector.saveButtonKey));
        await tester.tap(find.byKey(TaskDetailInspector.saveButtonKey));
        await tester.pumpAndSettle();
        expect(tasksRepo.lastUpdatedTaskId, 't-1');
        expect(tasksRepo.lastUpdateRequest?.workspaceId, 'ws-annotations');

        // Collapse expanded editor back to split pane, then close inspector.
        await tester.tap(find.byKey(TaskDetailInspector.expandButtonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(TasksHorizonListView.quickAddInputKey), findsOneWidget);

        // Move t-1 back to ws-personal in stub so both tasks share ws-personal
        // for drag-to-nest verification.
        tasksRepo.tasks[0] = _task('t-1', title: 'Write release checklist');
        await container.tasksController.loadSmartView(SmartView.all);
        await tester.pumpAndSettle();

        // 2) Drag t-2 handle onto t-1 -> opens confirmation dialog -> confirms subtask.
        final Offset start = tester.getCenter(
          find.byKey(const ValueKey<String>('tasks_drag_handle_t-2')),
        );
        final Offset end = tester.getCenter(
          find.byKey(const ValueKey<String>('tasks_drop_target_t-1')),
        );
        final TestGesture gesture = await tester.startGesture(start);
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveTo(end);
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('tasks_confirm_nest_subtask_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('tasks_confirm_nest_subtask_submit')),
        );
        await tester.pumpAndSettle();
        expect(tasksRepo.lastUpdatedTaskId, 't-2');
        expect(tasksRepo.lastUpdateRequest?.parentTaskId.value, 't-1');
        // Moving a task into another task MUST move it out of top-level list
        // with zero duplication on screen (appears once, strictly as subtask).
        expect(
          container.tasksController.tasks.any((TaskSummary t) => t.id == 't-2'),
          isFalse,
        );
        expect(
          container.tasksController
              .subtasksFor('t-1')
              .any((TaskSummary t) => t.id == 't-2'),
          isTrue,
        );
        expect(
          find.byKey(const ValueKey<String>('tasks_drop_target_t-2')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(TasksHorizonListView),
            matching: find.text('Build Kanban columns'),
          ),
          findsOneWidget,
        );

        // Reloading from backend (where GET /tasks returns both top-level and
        // subtask rows) MUST keep t-2 strictly under t-1 with zero duplication.
        await container.tasksController.loadSmartView(SmartView.all);
        await tester.pumpAndSettle();
        expect(
          container.tasksController.tasks.any((TaskSummary t) => t.id == 't-2'),
          isFalse,
        );
        expect(
          container.tasksController
              .subtasksFor('t-1')
              .any((TaskSummary t) => t.id == 't-2'),
          isTrue,
        );
        expect(
          find.byKey(const ValueKey<String>('tasks_drop_target_t-2')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(TasksHorizonListView),
            matching: find.text('Build Kanban columns'),
          ),
          findsOneWidget,
        );

        // Moving subtask back out to top-level via TaskDetailInspector removes
        // it from t-1's subtasks and restores it once in the top-level list.
        await tester.tap(
          find.descendant(
            of: find.byType(TasksHorizonListView),
            matching: find.text('Build Kanban columns'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(TaskDetailInspector.parentTaskDropdownKey),
        );
        await tester.tap(find.byKey(TaskDetailInspector.parentTaskDropdownKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ParentTaskPickerSheet.clearParentOptionKey));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(TaskDetailInspector.saveButtonKey));
        await tester.tap(find.byKey(TaskDetailInspector.saveButtonKey));
        await tester.pumpAndSettle();
        expect(
          container.tasksController.tasks.any((TaskSummary t) => t.id == 't-2'),
          isTrue,
        );
        expect(
          container.tasksController
              .subtasksFor('t-1')
              .any((TaskSummary t) => t.id == 't-2'),
          isFalse,
        );
      },
    );

    testWidgets(
      'TASKS.HIERARCHY.01 renders two-tier Standalone Lists vs Projects tree and inline Role/Goal bindings',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1440, 960));
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        wsRepo.lists.add(
          const TaskList(
            id: 'list-child-1',
            workspaceId: 'ws-personal',
            projectId: 'proj-1',
            name: 'Sprint Backlog',
            visibility: 'private',
            position: 1,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        tasksRepo.tasks.add(
          _task(
            't-sprint',
            title: 'Ship sprint API',
            projectId: 'proj-1',
            listId: 'list-child-1',
          ),
        );
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          workspacesRepo: wsRepo,
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_two_tier_hierarchy'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('board')));
        await tester.pumpAndSettle();

        expect(find.text('STANDALONE LISTS'), findsOneWidget);
        expect(find.text('PROJECTS'), findsOneWidget);
        expect(
          find.byKey(TasksKanbanView.listTreeNodeKey('list-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(TasksKanbanView.projectTreeNodeKey('proj-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(TasksKanbanView.listTreeNodeKey('list-child-1')),
          findsOneWidget,
        );

        // Select child list under project -> shows breadcrumb + inline Role/Goal binding actions.
        await tester.tap(
          find.byKey(TasksKanbanView.listTreeNodeKey('list-child-1')),
        );
        await tester.pumpAndSettle();
        expect(find.text('+ Bind Role'), findsOneWidget);
        expect(find.text('+ Link Goal'), findsOneWidget);
        expect(find.text('Ship sprint API'), findsOneWidget);
      },
    );

    testWidgets(
      'TASKS.SUBTASKS.DEEP.01 creates and deletes 3-level nested subtasks from TaskDetailInspector',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1440, 960));
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_deep_nested_subtasks'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Write release checklist'));
        await tester.pumpAndSettle();
        expect(find.text('Verify checksums'), findsOneWidget);

        // Add nested child (Level 2) under sub-1.
        final Finder addNestedBtn = find.byKey(
          const ValueKey<String>('task_inspector_add_nested_subtask_sub-1'),
        );
        await tester.ensureVisible(addNestedBtn);
        await tester.tap(addNestedBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'Verify SHA256SUMS signature',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Add'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Verify SHA256SUMS signature'), findsOneWidget);

        final List<TaskSummary> grandChildren =
            container.tasksController.subtasksFor('sub-1');
        expect(grandChildren, hasLength(1));
        final String grandChildId = grandChildren.first.id;

        // Delete the grandchild subtask via its inline trash button.
        final Finder deleteGrandChildBtn = find.byKey(
          ValueKey<String>('task_inspector_delete_subtask_$grandChildId'),
        );
        await tester.ensureVisible(deleteGrandChildBtn);
        await tester.tap(deleteGrandChildBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Delete'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verify SHA256SUMS signature'), findsNothing);
        expect(container.tasksController.subtasksFor('sub-1'), isEmpty);
      },
    );

    testWidgets(
      'TASKS.DRAFTS.REFRESH.01 shows timestamped SnackBar and View All action when 0 pending drafts exist',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(412, 915));
        final _StubDraftsRepo draftsRepo = _StubDraftsRepo(
          initialDraftStatuses: const <DraftStatus>[
            DraftStatus.applied,
            DraftStatus.discarded,
          ],
        );
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          draftsRepo: draftsRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_mobile_drafts_refresh'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: false,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          MaterialApp(
            theme: AsodyaTheme.dark(),
            home: Scaffold(
              body: AiDraftsView(
                workspaceId: 'ws-personal',
                draftsController: container.draftsController,
                onDraftApplied: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('View All (2)'), findsOneWidget);
        expect(find.text('Refresh Drafts'), findsOneWidget);

        await tester.ensureVisible(find.text('Refresh Drafts'));
        await tester.tap(find.text('Refresh Drafts'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('0 pending drafts (2 in Applied/Discarded)'),
          findsWidgets,
        );
        expect(find.byType(SnackBar), findsOneWidget);

        // Tap the SnackBar's "View All" action to inspect applied/discarded drafts.
        await tester.tap(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.text('View All'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AI Drafts inbox is clear'), findsNothing);
      },
    );

    testWidgets(
      'TASKS.ATTACHMENTS.01 uploads, lists, opens, and deletes task attachments in TaskDetailInspector',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1280, 900));
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        final TasksAppContainer container = _buildContainer(
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        Uri? openedUri;
        final TaskDetail detail = TaskDetail(
          summary: _task('t-1', title: 'Write release checklist'),
          description: 'Checklist notes',
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AsodyaTheme.dark(),
            home: Scaffold(
              body: TaskDetailInspector(
                task: detail,
                settings: const AppSettings(),
                tasksController: container.tasksController,
                workspacesController: container.workspacesController,
                planningController: container.planningController,
                workspaceAllowsPublicSharing: true,
                onClose: () {},
                onOpenPublicRoute: (_) {},
                onOpenUri: (Uri uri) => openedUri = uri,
                onPickAttachmentOverride: () async => (
                  filename: 'release-notes.pdf',
                  bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 sample')),
                  contentType: 'application/pdf',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No files attached yet.'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(TaskDetailInspector.attachFileButtonKey),
        );
        await tester.tap(find.byKey(TaskDetailInspector.attachFileButtonKey));
        await tester.pumpAndSettle();

        expect(find.text('release-notes.pdf'), findsOneWidget);
        expect(tasksRepo.attachments, hasLength(1));

        // Open / download attachment.
        final Finder downloadBtn = find.byKey(
          const ValueKey<String>('task_inspector_download_attachment_att-1'),
        );
        await tester.ensureVisible(downloadBtn);
        await tester.tap(downloadBtn);
        await tester.pumpAndSettle();
        expect(
          openedUri?.toString(),
          'https://api.asodya.com/apps/tasks/v1/attachments/att-1',
        );

        // Delete attachment with confirmation.
        final Finder deleteBtn = find.byKey(
          const ValueKey<String>('task_inspector_delete_attachment_att-1'),
        );
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Remove'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('release-notes.pdf'), findsNothing);
        expect(tasksRepo.attachments, isEmpty);
      },
    );

    testWidgets(
      'TASKS.SCHEDULE.SYNC.01 updates selectedTask revision after schedule save and preserves unsaved edits without 409 conflict',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1280, 900));
        final _StubTasksRepo tasksRepo = _StubTasksRepo()
          ..enforceRevisionMatch = true;
        final TasksAppContainer container = _buildContainer(
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);
        await container.workspacesController.loadWorkspaces();
        await container.tasksController.selectTask('t-1');
        expect(container.tasksController.selectedTask!.revision, 1);

        await tester.pumpWidget(
          MaterialApp(
            theme: AsodyaTheme.dark(),
            home: Scaffold(
              body: ListenableBuilder(
                listenable: container.tasksController,
                builder: (BuildContext context, Widget? _) {
                  return TaskDetailInspector(
                    task: container.tasksController.selectedTask!,
                    settings: const AppSettings(),
                    tasksController: container.tasksController,
                    workspacesController: container.workspacesController,
                    workspaceAllowsPublicSharing: true,
                    onClose: () {},
                    onOpenPublicRoute: (_) {},
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. User makes unsaved edits in title & description before changing schedule.
        await tester.enterText(
          find.byType(TextField).first,
          'Draft title before schedule edit',
        );
        await tester.enterText(
          find.byType(TextField).at(1),
          'Unsaved notes that must not be lost',
        );
        await tester.pump();

        // 2. Schedule/recurrence save bumps backend revision 1 -> 2.
        await container.tasksController.saveTaskSchedule(
          't-1',
          const ScheduleSpec(
            mode: ScheduleMode.interval,
            startAt: '2027-01-20T09:00:00+07:00',
            everyN: 1,
            unit: IntervalUnit.week,
          ),
        );
        await tester.pumpAndSettle();
        expect(container.tasksController.selectedTask!.revision, 2);

        // 3. Unsaved edits remain intact (not wiped by revision bump).
        expect(
          find.text('Draft title before schedule edit'),
          findsOneWidget,
        );
        expect(
          find.text('Unsaved notes that must not be lost'),
          findsOneWidget,
        );

        // 4. Saving submits fresh revision=2 -> succeeds with zero 409 conflict!
        await tester.ensureVisible(
          find.byKey(TaskDetailInspector.saveButtonKey),
        );
        await tester.tap(find.byKey(TaskDetailInspector.saveButtonKey));
        await tester.pumpAndSettle();

        expect(tasksRepo.lastUpdateRequest?.revision, 2);
        expect(find.text('Saved task changes.'), findsOneWidget);
        expect(
          find.byKey(TaskDetailInspector.rebaseConflictButtonKey),
          findsNothing,
        );
      },
    );

    test('AS3.LOGO.ALLPLATFORMS.01 verifies native and web L1 launcher icon presence', () {
      for (final String density in const <String>[
        'mdpi',
        'hdpi',
        'xhdpi',
        'xxhdpi',
        'xxxhdpi',
      ]) {
        expect(
          File('android/app/src/main/res/mipmap-$density/ic_launcher.png')
              .existsSync(),
          isTrue,
        );
      }

      final List<File> iosIcons = Directory(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset',
      )
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.png'))
          .toList();
      expect(iosIcons, hasLength(15));

      final List<File> macosIcons = Directory(
        'macos/Runner/Assets.xcassets/AppIcon.appiconset',
      )
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.png'))
          .toList();
      expect(macosIcons, hasLength(7));

      expect(File('linux/tasks.png').existsSync(), isTrue);
      for (final String webIcon in const <String>[
        'web/favicon.png',
        'web/icons/Icon-192.png',
        'web/icons/Icon-512.png',
        'web/icons/Icon-maskable-192.png',
        'web/icons/Icon-maskable-512.png',
      ]) {
        expect(File(webIcon).existsSync(), isTrue);
      }
    });

    testWidgets(
      'TASKS.DRAFTS.V3.01 supports sticky bulk allocation, 1-click semantic chips (1A+4B), and inline 1-level subtasks',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1440, 960));
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        final _StubPlanningRepo planRepo = _StubPlanningRepo();
        final _StubDraftsRepo draftsRepo = _StubDraftsRepo();
        draftsRepo.items = const <DraftTaskItem>[
          DraftTaskItem(
            title: 'Pay monthly bills',
            suggestedDueDate: '2026-12-30',
            subtasks: <DraftSubtaskItem>[
              DraftSubtaskItem(title: 'Pay rent'),
              DraftSubtaskItem(title: 'Pay internet'),
            ],
            linkCandidates: <DraftLinkCandidate>[
              DraftLinkCandidate(
                entityType: 'list',
                entityId: 'list-1',
                label: 'Inbox',
                score: 0.66,
                workspaceId: 'ws-personal',
              ),
              DraftLinkCandidate(
                entityType: 'parent_task',
                entityId: 't-1',
                label: 'Existing anchor task',
                score: 0.68,
                workspaceId: 'ws-personal',
              ),
            ],
          ),
          DraftTaskItem(
            title: 'Finish AWS study module 4',
            targetWorkspaceId: 'ws-personal',
            targetProjectId: 'proj-1',
            linkConfidence: 0.85,
            linkReason: 'Auto-matched project',
          ),
        ];

        final TasksAppContainer container = _buildContainer(
          workspacesRepo: wsRepo,
          tasksRepo: tasksRepo,
          planningRepo: planRepo,
          draftsRepo: draftsRepo,
        );
        addTearDown(container.dispose);

        await container.workspacesController.loadWorkspaces();
        await container.planningController.loadAll();
        await container.draftsController.loadDrafts();

        await tester.pumpWidget(
          MaterialApp(
            theme: AsodyaTheme.dark(),
            home: Scaffold(
              body: AiDraftsView(
                workspaceId: 'ws-personal',
                draftsController: container.draftsController,
                workspacesController: container.workspacesController,
                planningController: container.planningController,
                tasksController: container.tasksController,
                onDraftApplied: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open v3 draft.
        await tester.tap(find.text('Draft from note note-88'));
        await tester.pumpAndSettle();

        expect(find.byKey(AiDraftsView.bulkAllocationBarKey), findsOneWidget);
        expect(find.text('Apply 2 tasks (2 subtasks)'), findsOneWidget);
        expect(find.text('Pay rent'), findsOneWidget);
        expect(find.text('Pay internet'), findsOneWidget);
        expect(find.text('+ List: Inbox 66%'), findsOneWidget);
        expect(find.text('Under "Existing anchor task"? 68%'), findsOneWidget);

        // Option 1A: 1-click semantic candidate chip attaches target list.
        await tester.ensureVisible(find.text('+ List: Inbox 66%'));
        await tester.tap(find.text('+ List: Inbox 66%'));
        await tester.pumpAndSettle();
        expect(
          container.draftsController.selectedDraft!.items[0].targetListId,
          'list-1',
        );

        // Option 4B: Parent suggestion is manual only until tapped.
        expect(
          container.draftsController.selectedDraft!.items[0].targetParentTaskId,
          isNull,
        );
        await tester.ensureVisible(
          find.text('Under "Existing anchor task"? 68%'),
        );
        await tester.tap(find.text('Under "Existing anchor task"? 68%'));
        await tester.pumpAndSettle();
        expect(
          container.draftsController.selectedDraft!.items[0].targetParentTaskId,
          't-1',
        );

        // Bulk allocation bar sets priority across all selected items at once.
        await tester.ensureVisible(
          find.byKey(AiDraftsView.bulkPriorityButtonKey),
        );
        await tester.tap(find.byKey(AiDraftsView.bulkPriorityButtonKey));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('P1'));
        await tester.pumpAndSettle();
        expect(
          container.draftsController.selectedDraft!.items[0].priority,
          1,
        );
        expect(
          container.draftsController.selectedDraft!.items[1].priority,
          1,
        );
      },
    );

    testWidgets(
      'TASKS.PARENT_PICKER.01 paginates, filters, excludes cycles, and renders full-screen on mobile',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(390, 844));
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        tasksRepo.tasks
          ..clear()
          ..addAll(<TaskSummary>[
            _task('t-self', title: 'Self task'),
            _task(
              't-child',
              title: 'Child of self',
              parentTaskId: 't-self',
            ),
            for (int i = 1; i <= 30; i++)
              _task(
                't-p-$i',
                title: i == 28 ? 'Pay electric bill' : 'Backlog item $i',
              ),
          ]);
        final TasksAppContainer container = _buildContainer(
          workspacesRepo: wsRepo,
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await container.workspacesController.loadWorkspaces();
        await container.tasksController.loadSmartView(SmartView.all);

        ParentTaskPickerResult? outcome;
        await tester.pumpWidget(
          MaterialApp(
            theme: AsodyaTheme.dark(),
            home: Builder(
              builder: (BuildContext ctx) => Scaffold(
                body: Center(
                  child: AsodyaButton(
                    label: 'Open Picker',
                    onPressed: () async {
                      outcome = await showParentTaskPicker(
                        ctx,
                        tasksController: container.tasksController,
                        workspacesController: container.workspacesController,
                        excludeTaskId: 't-self',
                        pageSize: 10,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        // Full-screen Dialog rendered on mobile width (390px).
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byKey(ParentTaskPickerSheet.sheetKey), findsOneWidget);
        // Self and child excluded from results.
        expect(find.text('Self task'), findsNothing);
        expect(find.text('Child of self'), findsNothing);

        // Search narrows results across all pages.
        await tester.enterText(
          find.byKey(ParentTaskPickerSheet.searchFieldKey),
          'electric',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text('Pay electric bill'), findsOneWidget);

        await tester.tap(find.text('Pay electric bill'));
        await tester.pumpAndSettle();
        expect(outcome?.selection?.taskId, 't-p-28');
      },
    );

    testWidgets(
      'TASKS.SYNC.PAGINATION.01 drains all cursor pages, cascades container edits to subtasks, and syncs list project moves',
      (WidgetTester tester) async {
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        final _StubTasksRepo tasksRepo = _StubTasksRepo()
          ..simulatePageSize = 20;
        tasksRepo.tasks
          ..clear()
          ..addAll(<TaskSummary>[
            _task(
              't-root',
              title: 'Guide - Shenzhen master',
              projectId: 'proj-1',
              listId: 'list-1',
            ),
            for (int i = 1; i <= 55; i++)
              _task(
                't-sub-$i',
                title: 'Shenzhen step $i',
                parentTaskId: 't-root',
                projectId: 'proj-1',
                listId: 'list-1',
                status: i <= 40 ? TaskStatus.completed : TaskStatus.todo,
              ),
          ]);
        final TasksAppContainer container = _buildContainer(
          workspacesRepo: wsRepo,
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await container.workspacesController.loadWorkspaces();
        await container.tasksController.loadSmartView(SmartView.all);

        // Drained 3 cursor pages (20 + 20 + 16 = 56 rows) without truncating at page 1.
        expect(tasksRepo.listCallCount, 3);
        expect(container.tasksController.allLoadedTasks, hasLength(56));
        expect(container.tasksController.descendantCountFor('t-root'), 55);

        // Recursive container cascade on updateTask updates cached subtasks immediately.
        await container.tasksController.updateTask(
          't-root',
          const UpdateTaskRequest(
            projectId: PatchValue<String>.value('proj-new'),
          ),
        );
        expect(
          container.tasksController
              .subtasksFor('t-root')
              .every((TaskSummary s) => s.projectId == 'proj-new'),
          isTrue,
        );

        // syncListProjectId mirrors PATCH /lists/{id} project moves onto cached tasks.
        container.tasksController
            .syncListProjectId('ws-personal', 'list-1', 'proj-master');
        expect(
          container.tasksController.allLoadedTasks
              .every((TaskSummary t) => t.projectId == 'proj-master'),
          isTrue,
        );
      },
    );

    testWidgets(
      'TASKS.FILTERS.STATIC.01 filters All Tasks by Status, Date, Role, Goal, Workspace, Project, List, Priority, and Include Subtasks',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1440, 960));
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        wsRepo.projects.add(
          const Project(
            id: 'proj-master',
            workspaceId: 'ws-personal',
            name: 'Master Eletronics',
            keyPrefix: 'MST',
            visibility: 'private',
            position: 1,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );
        wsRepo.lists.add(
          const TaskList(
            id: 'list-shenzhen',
            workspaceId: 'ws-personal',
            projectId: 'proj-master',
            name: 'Mestrado Shenzhen',
            visibility: 'private',
            position: 1,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );
        final _StubPlanningRepo planningRepo = _StubPlanningRepo();
        planningRepo.roles.add(
          const UserRole(
            id: 'role-academic',
            userUuidId: 'user-uuid-42',
            name: 'Academic',
            createdAt: '2026-12-27T00:00:00Z',
          ),
        );
        planningRepo.roleBindings.add(
          const UserRoleBinding(
            userUuidId: 'user-uuid-42',
            userRoleId: 'role-academic',
            targetType: RoleTargetType.project,
            targetId: 'proj-master',
            createdAt: '2026-12-27T00:00:00Z',
          ),
        );
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        tasksRepo.tasks
          ..clear()
          ..addAll(<TaskSummary>[
            _task(
              't-guide',
              title: 'Guide - Shenzhen master',
              workspaceId: 'ws-personal',
              projectId: 'proj-master',
              listId: 'list-shenzhen',
              status: TaskStatus.todo,
              dueDate: '2020-01-01',
              priority: 1,
              isImportant: true,
            ),
            _task(
              't-sub-done',
              title: 'Submit diploma notarization',
              workspaceId: 'ws-personal',
              projectId: 'proj-master',
              listId: 'list-shenzhen',
              parentTaskId: 't-guide',
              status: TaskStatus.completed,
            ),
            _task(
              't-ann',
              title: 'Annotations note follow-up',
              workspaceId: 'ws-annotations',
              status: TaskStatus.todo,
              priority: 3,
            ),
          ]);
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          workspacesRepo: wsRepo,
          planningRepo: planningRepo,
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_static_filters_test'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(TaskStructuredFilterBar.barKey), findsOneWidget);
        expect(find.byKey(TaskStructuredFilterBar.workspaceFacetKey), findsOneWidget);
        expect(find.text('Guide - Shenzhen master'), findsOneWidget);
        expect(find.text('Annotations note follow-up'), findsOneWidget);

        // Filter by Status: Completed -> surfaces completed subtask even though parent is To Do!
        await tester.tap(find.byKey(TaskStructuredFilterBar.statusFacetKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Completed Only'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();

        expect(find.text('Submit diploma notarization'), findsOneWidget);
        expect(find.text('Guide - Shenzhen master'), findsNothing);
        expect(find.text('Annotations note follow-up'), findsNothing);

        // Clear filters, then filter by inherited Life Role: Academic.
        await tester.tap(find.byKey(TaskStructuredFilterBar.clearAllButtonKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(TaskStructuredFilterBar.roleFacetKey));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Academic'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Guide - Shenzhen master'), findsOneWidget);
        expect(find.text('Annotations note follow-up'), findsNothing);

        // Toggle Include subtasks ON -> surfaces both parent and subtask flat!
        await tester.ensureVisible(
          find.byKey(TaskStructuredFilterBar.includeSubtasksToggleKey),
        );
        await tester.tap(
          find.byKey(TaskStructuredFilterBar.includeSubtasksToggleKey),
        );
        await tester.pumpAndSettle();
        expect(find.text('Guide - Shenzhen master'), findsOneWidget);
        expect(find.text('Submit diploma notarization'), findsOneWidget);
      },
    );

    testWidgets(
      'TASKS.KANBAN.PAGING.01 enforces horizontal column limit, per-status card pagination, and shows completed subtasks',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(1280, 900));
        final _StubWorkspacesRepo wsRepo = _StubWorkspacesRepo();
        wsRepo.projects.add(
          const Project(
            id: 'proj-master',
            workspaceId: 'ws-personal',
            name: 'Master Eletronics',
            keyPrefix: 'MST',
            visibility: 'private',
            position: 1,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );
        wsRepo.lists.add(
          const TaskList(
            id: 'list-shenzhen',
            workspaceId: 'ws-personal',
            projectId: 'proj-master',
            name: 'Mestrado Shenzhen',
            visibility: 'private',
            position: 1,
            createdAt: '2026-12-27T00:00:00Z',
            updatedAt: '2026-12-27T00:00:00Z',
          ),
        );
        final _StubTasksRepo tasksRepo = _StubTasksRepo();
        tasksRepo.tasks
          ..clear()
          ..addAll(<TaskSummary>[
            _task(
              't-guide',
              title: 'Guide - Shenzhen master',
              projectId: 'proj-master',
              listId: 'list-shenzhen',
              status: TaskStatus.todo,
            ),
            for (int i = 1; i <= 12; i++)
              _task(
                't-done-$i',
                title: 'Completed step $i',
                parentTaskId: 't-guide',
                projectId: 'proj-master',
                listId: 'list-shenzhen',
                status: TaskStatus.completed,
              ),
          ]);
        final TasksAppContainer container = _buildContainer(
          authRepo: _StubAuthRepo(
            session: const AuthSessionUser(
              userUuidId: 'user-uuid-42',
              email: 'wilson@asodya.com',
              firstName: 'Wilson',
            ),
          ),
          workspacesRepo: wsRepo,
          tasksRepo: tasksRepo,
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          TasksApp(
            key: const ValueKey<String>('tasks_kanban_paging_test'),
            container: container,
            initialVersionInfo: _testVersion,
            isWebOverride: true,
            initialRoute: '/workspace',
            avatarImageProviderOverride: MemoryImage(_transparentPng),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('board')));
        await tester.pumpAndSettle();

        // Select Mestrado Shenzhen list: count shows all 13 (1 parent + 12 completed subtasks).
        await tester.tap(
          find.byKey(TasksKanbanView.listTreeNodeKey('list-shenzhen')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Subtasks: Shown (13)'), findsOneWidget);

        // Initial horizontal column limit shows Idea, To Do, In Progress (3 cols).
        expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.todo)), findsOneWidget);
        expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.completed)), findsNothing);

        // Tap Completed status jump chip -> brings Completed column into view with per-status paging (8/page).
        await tester.tap(
          find.byKey(TasksKanbanView.statusJumpChipKey(TaskStatus.completed)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(TasksKanbanView.columnKey(TaskStatus.completed)), findsOneWidget);
        expect(find.text('1-8 of 12'), findsOneWidget);
        expect(find.text('Completed step 1'), findsOneWidget);
        expect(find.text('Completed step 9'), findsNothing);

        // Advance to Page 2 inside Completed status column -> shows remaining 4 completed subtasks.
        await tester.tap(
          find.byKey(TasksKanbanView.columnNextPageKey(TaskStatus.completed)),
        );
        await tester.pumpAndSettle();
        expect(find.text('9-12 of 12'), findsOneWidget);
        expect(find.text('Completed step 9'), findsOneWidget);
        expect(find.text('Completed step 12'), findsOneWidget);

        // Toggling Subtasks OFF reduces visible scope to top-level only (1).
        await tester.tap(find.byKey(TasksKanbanView.includeSubtasksChipKey));
        await tester.pumpAndSettle();
        expect(find.text('Subtasks: Hidden (1)'), findsOneWidget);
      },
    );
  });
}

class _RecordingDesktopUpdater implements AsodyaDesktopUpdater {
  _RecordingDesktopUpdater({required this.onInstall});

  final void Function(AsodyaDesktopRelease release) onInstall;

  @override
  bool get supported => true;

  @override
  AsodyaDesktopPlatform? get currentPlatform => AsodyaDesktopPlatform.macos;

  @override
  Future<AsodyaDesktopUpdateCheck> checkForUpdate({
    required AsodyaDesktopUpdateConfig config,
    required String currentVersion,
    http.Client? client,
  }) async {
    return AsodyaDesktopUpdateCheck(
      currentVersion: currentVersion,
      updateAvailable: false,
    );
  }

  @override
  Future<AsodyaDesktopInstallOutcome> installAndRestart({
    required AsodyaDesktopUpdateConfig config,
    required AsodyaDesktopRelease release,
    AsodyaDesktopUpdateProgressCallback? onProgress,
    http.Client? client,
  }) async {
    onProgress?.call(
      const AsodyaDesktopUpdateProgress(
        AsodyaDesktopUpdateStage.downloading,
        receivedBytes: 100,
        totalBytes: 100,
      ),
    );
    onProgress?.call(
      const AsodyaDesktopUpdateProgress(AsodyaDesktopUpdateStage.restarting),
    );
    onInstall(release);
    return AsodyaDesktopInstallOutcome.restarted;
  }

  @override
  Future<bool> migrateMacosSandboxDataIfNeeded({
    required String macosBundleId,
    required String appSupportSubdir,
  }) async {
    return false;
  }
}
