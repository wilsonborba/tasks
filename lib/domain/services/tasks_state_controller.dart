/// Domain `ChangeNotifier` state controllers for authentication, workspaces,
/// tasks/subtasks/horizons/public shares, goals/life roles/schedules, and AI
/// drafts.
library;

import 'package:flutter/foundation.dart';

import '../../core/api_envelope.dart';
import '../models/auth_models.dart';
import '../models/draft_models.dart';
import '../models/planning_models.dart';
import '../models/schedule_models.dart';
import '../models/task_models.dart';
import '../models/workspace_models.dart';
import '../repositories/tasks_repository.dart';
import 'recurrence_engine.dart';

/// Session lifecycle status for wildcard `.asodya.com` SSO and native handoff.
enum AuthSessionStatus { checking, signedOut, signedIn }

/// Manages authenticated user state, legal consent, and download catalog.
class AuthStateController extends ChangeNotifier {
  AuthStateController({required AuthRepository repository})
      : _repository = repository;

  final AuthRepository _repository;

  AuthSessionStatus _status = AuthSessionStatus.checking;
  AuthSessionUser? _user;
  LegalConsentState? _legalConsent;
  PendingNativeHandoff? _pendingHandoff;
  bool _pendingHandoffSignUp = false;
  PlatformDownloadCatalog? _downloadCatalog;
  bool _loadingDownloads = false;
  String? _downloadsError;
  String? _errorMessage;
  bool _busy = false;

  AuthSessionStatus get status => _status;
  AuthSessionUser? get user => _user;
  bool get isSignedIn =>
      _status == AuthSessionStatus.signedIn && _user != null;
  LegalConsentState? get legalConsent => _legalConsent;
  PendingNativeHandoff? get pendingHandoff => _pendingHandoff;
  bool get pendingHandoffSignUp => _pendingHandoffSignUp;
  PlatformDownloadCatalog? get downloadCatalog => _downloadCatalog;
  bool get isLoadingDownloads => _loadingDownloads;
  String? get downloadsError => _downloadsError;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;

  Future<PlatformDownloadCatalog?> loadDownloadCatalog({
    bool forceRefresh = false,
  }) async {
    if (_downloadCatalog != null && !forceRefresh) {
      return _downloadCatalog;
    }
    _loadingDownloads = true;
    _downloadsError = null;
    notifyListeners();
    try {
      _downloadCatalog = await _repository.loadDownloadCatalog();
      return _downloadCatalog;
    } on ApiException catch (error) {
      _downloadsError = error.text;
      return null;
    } catch (_) {
      _downloadsError = 'Could not load release downloads.';
      return null;
    } finally {
      _loadingDownloads = false;
      notifyListeners();
    }
  }

  Future<PlatformReleaseLookup> checkDesktopUpdate(DownloadPlatform platform) {
    return _repository.checkDesktopUpdate(platform);
  }

  String? get avatarUrl {
    final AuthSessionUser? current = _user;
    if (current == null) {
      return null;
    }
    final String? explicit = current.avatarUrl?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      if (explicit.startsWith('http://') || explicit.startsWith('https://')) {
        return explicit;
      }
      if (explicit.startsWith('/')) {
        final Uri base = Uri.parse(_repository.buildAvatarUrl(current.userUuidId));
        return Uri.parse('${base.scheme}://${base.authority}$explicit')
            .toString();
      }
    }
    return _repository.buildAvatarUrl(current.userUuidId);
  }

  Future<void> checkSession({bool loadLegalConsent = false}) async {
    _status = AuthSessionStatus.checking;
    _errorMessage = null;
    notifyListeners();
    try {
      final AuthSessionUser? sessionUser = await _repository.checkSession();
      if (sessionUser == null) {
        _user = null;
        _legalConsent = null;
        _status = AuthSessionStatus.signedOut;
        await restorePendingNativeHandoff(notify: false);
      } else {
        _user = sessionUser;
        _pendingHandoff = null;
        _pendingHandoffSignUp = false;
        _status = AuthSessionStatus.signedIn;
        await _repository.clearPendingNativeHandoff();
        if (loadLegalConsent) {
          await refreshLegalConsent();
        }
      }
    } on ApiException catch (error) {
      _user = null;
      _status = AuthSessionStatus.signedOut;
      _errorMessage = error.text;
    } catch (_) {
      _user = null;
      _status = AuthSessionStatus.signedOut;
      _errorMessage = 'Could not verify session.';
    }
    notifyListeners();
  }

  Future<bool> exchangeWebToken(String token) async {
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final bool exchanged = await _repository.exchangeWebToken(token);
      if (!exchanged) {
        _status = AuthSessionStatus.signedOut;
        _errorMessage = 'Could not complete sign-in exchange.';
        return false;
      }
      await checkSession(loadLegalConsent: true);
      return isSignedIn;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<PendingNativeHandoff?> restorePendingNativeHandoff({
    bool notify = true,
  }) async {
    if (_pendingHandoff != null) {
      if (DateTime.now().toUtc().difference(_pendingHandoff!.startedAt) <
          const Duration(minutes: 30)) {
        return _pendingHandoff;
      }
      _pendingHandoff = null;
      _pendingHandoffSignUp = false;
      await _repository.clearPendingNativeHandoff();
    }
    final ({PendingNativeHandoff handoff, bool signUp})? restored =
        await _repository.readPendingNativeHandoff();
    if (restored != null) {
      _pendingHandoff = restored.handoff;
      _pendingHandoffSignUp = restored.signUp;
      if (notify) {
        notifyListeners();
      }
    }
    return _pendingHandoff;
  }

  PendingNativeHandoff startNativeHandoff({
    bool signUp = false,
    bool forceNew = false,
  }) {
    final PendingNativeHandoff? existing = _pendingHandoff;
    if (!forceNew &&
        existing != null &&
        _pendingHandoffSignUp == signUp &&
        DateTime.now().toUtc().difference(existing.startedAt) <
            const Duration(minutes: 30)) {
      _errorMessage = null;
      notifyListeners();
      return existing;
    }
    final PendingNativeHandoff handoff = _repository.prepareNativeHandoff();
    _pendingHandoff = handoff;
    _pendingHandoffSignUp = signUp;
    _errorMessage = null;
    notifyListeners();
    _repository.savePendingNativeHandoff(handoff, signUp: signUp);
    return handoff;
  }

  Future<void> cancelPendingNativeHandoff() async {
    _pendingHandoff = null;
    _pendingHandoffSignUp = false;
    _errorMessage = null;
    await _repository.clearPendingNativeHandoff();
    notifyListeners();
  }

  Future<NativeHandoffResult> finishNativeHandoff() async {
    final PendingNativeHandoff? handoff =
        _pendingHandoff ?? await restorePendingNativeHandoff(notify: false);
    if (handoff == null) {
      return const NativeHandoffResult(
        status: NativeHandoffStatus.used,
        message: 'Start sign-in again.',
      );
    }
    _busy = true;
    notifyListeners();
    try {
      final NativeHandoffResult result =
          await _repository.finishNativeHandoff(handoff);
      if (result.status == NativeHandoffStatus.success) {
        _pendingHandoff = null;
        _pendingHandoffSignUp = false;
        await checkSession(loadLegalConsent: true);
      } else if (result.status != NativeHandoffStatus.notFinished) {
        _pendingHandoff = null;
        _pendingHandoffSignUp = false;
        _errorMessage = result.message;
      }
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshLegalConsent() async {
    if (!isSignedIn) {
      return;
    }
    try {
      _legalConsent = await _repository.getLegalStatus();
      notifyListeners();
    } on ApiException catch (error) {
      _errorMessage = error.text;
      notifyListeners();
    }
  }

  Future<void> acceptLegalDocument(String documentType) async {
    final LegalDocumentStatus updated =
        await _repository.acceptLegalDocument(documentType);
    final Map<String, LegalDocumentStatus> nextDocs =
        Map<String, LegalDocumentStatus>.from(
      _legalConsent?.documents ?? const <String, LegalDocumentStatus>{},
    );
    nextDocs[documentType] = updated;
    _legalConsent = LegalConsentState(
      documents: Map<String, LegalDocumentStatus>.unmodifiable(nextDocs),
    );
    notifyListeners();
  }

  Future<void> logout() async {
    _busy = true;
    notifyListeners();
    try {
      await _repository.logout();
    } finally {
      _user = null;
      _legalConsent = null;
      _pendingHandoff = null;
      _status = AuthSessionStatus.signedOut;
      _busy = false;
      notifyListeners();
    }
  }
}

/// Manages workspaces, projects, list groups, lists, workflow flags, and tags.
class WorkspacesController extends ChangeNotifier {
  WorkspacesController({required WorkspacesRepository repository})
      : _repository = repository;

  final WorkspacesRepository _repository;

  List<Workspace> _workspaces = const <Workspace>[];
  String? _activeWorkspaceId;
  List<Project> _projects = const <Project>[];
  List<ListGroup> _listGroups = const <ListGroup>[];
  List<TaskList> _lists = const <TaskList>[];
  final Map<String, List<Project>> _projectsByWorkspace =
      <String, List<Project>>{};
  final Map<String, List<TaskList>> _listsByWorkspace =
      <String, List<TaskList>>{};
  List<WorkflowFlag> _workflowFlags = const <WorkflowFlag>[];
  List<Tag> _tags = const <Tag>[];
  bool _loading = false;
  String? _errorMessage;

  List<Workspace> get workspaces => _workspaces;
  String? get activeWorkspaceId => _activeWorkspaceId;
  Workspace? get activeWorkspace {
    if (_activeWorkspaceId == null) {
      return null;
    }
    for (final Workspace ws in _workspaces) {
      if (ws.id == _activeWorkspaceId) {
        return ws;
      }
    }
    return null;
  }

  List<Project> get projects => _projects;
  List<ListGroup> get listGroups => _listGroups;
  List<TaskList> get lists => _lists;
  List<Project> projectsFor(String workspaceId) =>
      _projectsByWorkspace[workspaceId] ??
      (_activeWorkspaceId == workspaceId ? _projects : const <Project>[]);
  List<TaskList> listsFor(String workspaceId) =>
      _listsByWorkspace[workspaceId] ??
      (_activeWorkspaceId == workspaceId ? _lists : const <TaskList>[]);
  List<Project> get allProjects {
    if (_projectsByWorkspace.isEmpty) return _projects;
    final Map<String, Project> unique = <String, Project>{};
    for (final List<Project> items in _projectsByWorkspace.values) {
      for (final Project item in items) {
        unique[item.id] = item;
      }
    }
    return List<Project>.unmodifiable(unique.values);
  }

  List<TaskList> get allLists {
    if (_listsByWorkspace.isEmpty) return _lists;
    final Map<String, TaskList> unique = <String, TaskList>{};
    for (final List<TaskList> items in _listsByWorkspace.values) {
      for (final TaskList item in items) {
        unique[item.id] = item;
      }
    }
    return List<TaskList>.unmodifiable(unique.values);
  }
  List<WorkflowFlag> get workflowFlags => _workflowFlags;
  List<Tag> get tags => _tags;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  Future<void> loadWorkspaces({String? selectWorkspaceId}) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _workspaces = List<Workspace>.unmodifiable(
        await _repository.listWorkspaces(),
      );
      if (_workspaces.isEmpty) {
        _activeWorkspaceId = null;
        _clearWorkspaceChildren();
      } else {
        final String targetId = selectWorkspaceId ??
            (_activeWorkspaceId != null &&
                    _workspaces.any((Workspace w) => w.id == _activeWorkspaceId)
                ? _activeWorkspaceId!
                : _workspaces.first.id);
        await selectWorkspace(targetId);
        // Preload projects and lists for sibling workspaces so All Workspaces
        // filtering and cross-workspace pickers have complete catalog metadata.
        for (final Workspace ws in _workspaces) {
          if (ws.id != targetId) {
            await ensureWorkspaceLoaded(ws.id);
          }
        }
      }
    } on ApiException catch (error) {
      _errorMessage = error.text;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> selectWorkspace(String workspaceId) async {
    _activeWorkspaceId = workspaceId;
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final List<Object> loaded = await Future.wait<Object>(<Future<Object>>[
        _repository.listProjects(workspaceId),
        _repository.listListGroups(workspaceId),
        _repository.listLists(workspaceId),
        _repository.listWorkflowFlags(workspaceId),
        _repository.listTags(workspaceId),
      ]);
      _projects = List<Project>.unmodifiable(loaded[0] as List<Project>);
      _listGroups = List<ListGroup>.unmodifiable(loaded[1] as List<ListGroup>);
      _lists = List<TaskList>.unmodifiable(loaded[2] as List<TaskList>);
      _projectsByWorkspace[workspaceId] = _projects;
      _listsByWorkspace[workspaceId] = _lists;
      _workflowFlags = List<WorkflowFlag>.unmodifiable(
        loaded[3] as List<WorkflowFlag>,
      );
      _tags = List<Tag>.unmodifiable(loaded[4] as List<Tag>);
    } on ApiException catch (error) {
      _errorMessage = error.text;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Ensures projects and lists for [workspaceId] are cached without switching
  /// the active workspace selection.
  Future<void> ensureWorkspaceLoaded(String workspaceId) async {
    if (_projectsByWorkspace.containsKey(workspaceId) &&
        _listsByWorkspace.containsKey(workspaceId)) {
      return;
    }
    try {
      final List<Object> loaded = await Future.wait<Object>(<Future<Object>>[
        _repository.listProjects(workspaceId),
        _repository.listLists(workspaceId),
      ]);
      _projectsByWorkspace[workspaceId] =
          List<Project>.unmodifiable(loaded[0] as List<Project>);
      _listsByWorkspace[workspaceId] =
          List<TaskList>.unmodifiable(loaded[1] as List<TaskList>);
      notifyListeners();
    } catch (_) {
      // Optional preload falls back cleanly in stubs or offline mode.
    }
  }

  Future<Workspace> createWorkspace(CreateWorkspaceRequest request) async {
    final Workspace created = await _repository.createWorkspace(request);
    _workspaces = List<Workspace>.unmodifiable(<Workspace>[
      ..._workspaces,
      created,
    ]);
    await selectWorkspace(created.id);
    return created;
  }

  Future<Workspace> updateWorkspace(
    String workspaceId,
    UpdateWorkspaceRequest request,
  ) async {
    final Workspace updated =
        await _repository.updateWorkspace(workspaceId, request);
    _workspaces = List<Workspace>.unmodifiable(
      _workspaces.map((Workspace w) => w.id == updated.id ? updated : w),
    );
    notifyListeners();
    return updated;
  }

  Future<void> deleteWorkspace(String workspaceId) async {
    await _repository.deleteWorkspace(workspaceId);
    _projectsByWorkspace.remove(workspaceId);
    _listsByWorkspace.remove(workspaceId);
    _workspaces = List<Workspace>.unmodifiable(
      _workspaces.where((Workspace w) => w.id != workspaceId),
    );
    if (_activeWorkspaceId == workspaceId) {
      if (_workspaces.isNotEmpty) {
        await selectWorkspace(_workspaces.first.id);
      } else {
        _activeWorkspaceId = null;
        _clearWorkspaceChildren();
        notifyListeners();
      }
    } else {
      notifyListeners();
    }
  }

  Future<Project> createProject(
    CreateProjectRequest request, {
    String? workspaceId,
  }) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    final Project created = await _repository.createProject(wsId, request);
    final List<Project> next = List<Project>.unmodifiable(<Project>[
      ...(_projectsByWorkspace[wsId] ?? _projects),
      created,
    ]);
    _projectsByWorkspace[wsId] = next;
    if (_activeWorkspaceId == wsId) {
      _projects = next;
    }
    notifyListeners();
    return created;
  }

  Future<Project> updateProject(
    String projectId,
    UpdateProjectRequest request, {
    String? workspaceId,
  }) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    final Project updated =
        await _repository.updateProject(wsId, projectId, request);
    final List<Project> next = List<Project>.unmodifiable(
      (_projectsByWorkspace[wsId] ?? _projects)
          .map((Project p) => p.id == updated.id ? updated : p),
    );
    _projectsByWorkspace[wsId] = next;
    if (_activeWorkspaceId == wsId) {
      _projects = next;
    }
    notifyListeners();
    return updated;
  }

  Future<void> deleteProject(String projectId, {String? workspaceId}) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    await _repository.deleteProject(wsId, projectId);
    final List<Project> remainingProjects = List<Project>.unmodifiable(
      (_projectsByWorkspace[wsId] ?? _projects)
          .where((Project p) => p.id != projectId),
    );
    final List<TaskList> remainingLists = List<TaskList>.unmodifiable(
      (_listsByWorkspace[wsId] ?? _lists)
          .where((TaskList l) => l.projectId != projectId),
    );
    _projectsByWorkspace[wsId] = remainingProjects;
    _listsByWorkspace[wsId] = remainingLists;
    if (_activeWorkspaceId == wsId) {
      _projects = remainingProjects;
      _lists = remainingLists;
    }
    notifyListeners();
  }

  Future<TaskList> createList(
    CreateListRequest request, {
    String? workspaceId,
  }) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    final TaskList created = await _repository.createList(wsId, request);
    final List<TaskList> next = List<TaskList>.unmodifiable(<TaskList>[
      ...(_listsByWorkspace[wsId] ?? _lists),
      created,
    ]);
    _listsByWorkspace[wsId] = next;
    if (_activeWorkspaceId == wsId) {
      _lists = next;
    }
    notifyListeners();
    return created;
  }

  Future<TaskList> updateList(
    String listId,
    UpdateListRequest request, {
    String? workspaceId,
  }) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    final TaskList updated =
        await _repository.updateList(wsId, listId, request);
    final List<TaskList> next = List<TaskList>.unmodifiable(
      (_listsByWorkspace[wsId] ?? _lists)
          .map((TaskList l) => l.id == updated.id ? updated : l),
    );
    _listsByWorkspace[wsId] = next;
    if (_activeWorkspaceId == wsId) {
      _lists = next;
    }
    notifyListeners();
    return updated;
  }

  Future<void> deleteList(String listId, {String? workspaceId}) async {
    final String? wsId = workspaceId ?? _activeWorkspaceId;
    if (wsId == null) {
      throw StateError('No active workspace selected.');
    }
    await _repository.deleteList(wsId, listId);
    final List<TaskList> remainingLists = List<TaskList>.unmodifiable(
      (_listsByWorkspace[wsId] ?? _lists)
          .where((TaskList l) => l.id != listId),
    );
    _listsByWorkspace[wsId] = remainingLists;
    if (_activeWorkspaceId == wsId) {
      _lists = remainingLists;
    }
    notifyListeners();
  }

  void _clearWorkspaceChildren() {
    _projects = const <Project>[];
    _listGroups = const <ListGroup>[];
    _lists = const <TaskList>[];
    _workflowFlags = const <WorkflowFlag>[];
    _tags = const <Tag>[];
  }
}

/// Manages task lists, subtasks, smart views, Today/Week/Month/Semester/Year
/// horizon views, task detail hydration, and public share toggles.
class TasksController extends ChangeNotifier {
  TasksController({required TasksRepository repository})
      : _repository = repository;

  final TasksRepository _repository;

  List<TaskSummary> _tasks = const <TaskSummary>[];
  List<TaskSummary> _suggestions = const <TaskSummary>[];
  final Map<String, List<TaskSummary>> _subtasksByParent =
      <String, List<TaskSummary>>{};
  final Map<String, List<Attachment>> _attachmentsByTask =
      <String, List<Attachment>>{};
  bool _uploadingAttachment = false;
  TaskDetail? _selectedTask;
  TaskScheduleState? _selectedSchedule;
  List<TaskReminder> _selectedReminders = const <TaskReminder>[];
  TaskVisibilityState? _lastVisibilityState;
  SmartView _activeSmartView = SmartView.myDay;
  TaskHorizon? _activeHorizon;
  String? _activeHorizonKey;
  String? _nextCursor;
  bool _hasMore = false;
  bool _loading = false;
  String? _errorMessage;

  List<TaskSummary> get tasks => _tasks;
  Map<String, TaskSummary> get allTasksById {
    final Map<String, TaskSummary> byId = <String, TaskSummary>{
      for (final TaskSummary t in _tasks) t.id: t,
    };
    for (final List<TaskSummary> group in _subtasksByParent.values) {
      for (final TaskSummary sub in group) {
        byId[sub.id] = sub;
      }
    }
    return byId;
  }

  List<TaskSummary> get allLoadedTasks =>
      List<TaskSummary>.unmodifiable(allTasksById.values);

  /// Returns all cached descendants (children, grandchildren, ...) under [taskId].
  List<TaskSummary> descendantsOf(String taskId) {
    final List<TaskSummary> out = <TaskSummary>[];
    final Set<String> seen = <String>{taskId};
    void visit(String parentId) {
      for (final TaskSummary child in subtasksFor(parentId)) {
        if (seen.add(child.id)) {
          out.add(child);
          visit(child.id);
        }
      }
    }

    visit(taskId);
    return List<TaskSummary>.unmodifiable(out);
  }

  /// Total cached subtask + nested descendant count under [taskId].
  int descendantCountFor(String taskId) => descendantsOf(taskId).length;
  List<TaskSummary> get suggestions => _suggestions;
  TaskDetail? get selectedTask => _selectedTask;
  TaskScheduleState? get selectedSchedule => _selectedSchedule;
  List<TaskReminder> get selectedReminders => _selectedReminders;
  TaskVisibilityState? get lastVisibilityState => _lastVisibilityState;
  SmartView get activeSmartView => _activeSmartView;
  TaskHorizon? get activeHorizon => _activeHorizon;
  String? get activeHorizonKey => _activeHorizonKey;
  bool get hasMore => _hasMore;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  List<TaskSummary> subtasksFor(String parentTaskId) =>
      _subtasksByParent[parentTaskId] ?? const <TaskSummary>[];

  /// Loads tasks across all accessible user workspaces (`GET /tasks`).
  Future<void> loadCrossWorkspaceTasks({
    SmartView view = SmartView.all,
    TaskHorizon? horizon,
    DateTime? anchor,
  }) async {
    if (horizon != null) {
      await loadHorizonView(horizon, anchor: anchor, workspaceId: null);
      return;
    }
    await loadSmartView(view, workspaceId: null, referenceDate: anchor);
  }

  /// Loads tasks for a smart view (My Day, Important, Planned, Inbox, etc.).
  /// When [view] is [SmartView.all], drains all cursor pages by default so
  /// structured filters, Board & Lists, and subtask counts stay 100% accurate.
  Future<void> loadSmartView(
    SmartView view, {
    String? workspaceId,
    String? listId,
    String? projectId,
    DateTime? referenceDate,
    bool includeSuggestions = false,
    bool? drainAllPages,
  }) async {
    _activeSmartView = view;
    _activeHorizon = null;
    _activeHorizonKey = null;
    final String? dateParam = referenceDate == null
        ? null
        : RecurrenceEngine.horizonKeyFor(TaskHorizon.day, referenceDate);
    final bool shouldDrain =
        drainAllPages ?? (view == SmartView.all || view == SmartView.completed);
    await _fetchTasks(
      workspaceId: workspaceId,
      drainAllPages: shouldDrain,
      query: TaskListQuery(
        view: view,
        date: dateParam,
        includeSuggestions: includeSuggestions,
        listId: listId,
        projectId: projectId,
        limit: shouldDrain ? 200 : null,
      ),
    );
  }

  /// Loads Today / Week / Month / Quarter / Semester / Year horizon views.
  Future<void> loadHorizonView(
    TaskHorizon horizon, {
    DateTime? anchor,
    String? workspaceId,
  }) async {
    final DateTime effectiveAnchor = (anchor ?? DateTime.now()).toUtc();
    final String key = RecurrenceEngine.horizonKeyFor(horizon, effectiveAnchor);
    _activeHorizon = horizon;
    _activeHorizonKey = key;
    _activeSmartView = SmartView.all;
    await _fetchTasks(
      workspaceId: workspaceId,
      query: TaskListQuery(
        horizon: horizon,
        horizonKey: key,
      ),
    );
  }

  /// Loads child subtasks for [parentTaskId].
  Future<List<TaskSummary>> loadSubtasks(
    String parentTaskId, {
    String? workspaceId,
  }) async {
    final TaskListQuery query = TaskListQuery(parentTaskId: parentTaskId);
    final TaskPage page = workspaceId != null
        ? await _repository.listWorkspaceTasks(workspaceId, query)
        : await _repository.listUnifiedTasks(query);
    _subtasksByParent[parentTaskId] = List<TaskSummary>.unmodifiable(page.items);
    if (page.items.isNotEmpty) {
      final Set<String> childIds =
          page.items.map((TaskSummary t) => t.id).toSet();
      _tasks = List<TaskSummary>.unmodifiable(
        _tasks.where((TaskSummary t) => !childIds.contains(t.id)),
      );
    }
    notifyListeners();
    return _subtasksByParent[parentTaskId]!;
  }

  Future<TaskDetail> selectTask(String taskId) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final TaskDetail detail = await _repository.getTask(taskId);
      _selectedTask = detail;
      return detail;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<TaskDetail> createTask(
    String workspaceId,
    CreateTaskRequest request,
  ) async {
    final TaskDetail created = await _repository.createTask(
      workspaceId,
      request,
    );
    if (created.summary.parentTaskId != null) {
      final String parentId = created.summary.parentTaskId!;
      _subtasksByParent[parentId] = List<TaskSummary>.unmodifiable(<TaskSummary>[
        ...subtasksFor(parentId),
        created.summary,
      ]);
    } else {
      _tasks = List<TaskSummary>.unmodifiable(<TaskSummary>[
        created.summary,
        ..._tasks,
      ]);
    }
    if (created.summary.parentTaskId == null || _selectedTask == null) {
      _selectedTask = created;
    }
    notifyListeners();
    return created;
  }

  Future<TaskDetail> updateTask(
    String taskId,
    UpdateTaskRequest request,
  ) async {
    final TaskSummary? prev = allTasksById[taskId] ??
        (_selectedTask?.id == taskId ? _selectedTask!.summary : null);
    final TaskDetail updated = await _repository.updateTask(taskId, request);
    _replaceTaskSummary(updated.summary);

    // Mirror backend recursive cascade on cached descendants immediately so
    // Board, All Tasks, and Inspector views stay consistent with PostgreSQL.
    final bool containerChanged = prev != null &&
        (prev.workspaceId != updated.summary.workspaceId ||
            prev.projectId != updated.summary.projectId ||
            prev.listId != updated.summary.listId);
    if (containerChanged) {
      _cascadeContainerToDescendants(
        taskId,
        workspaceId: updated.summary.workspaceId,
        projectId: updated.summary.projectId,
        listId: updated.summary.listId,
      );
    }
    if (_selectedTask?.id == taskId) {
      _selectedTask = updated;
    }
    notifyListeners();
    if (prev != null && prev.workspaceId != updated.summary.workspaceId) {
      try {
        await loadSubtasks(taskId, workspaceId: updated.summary.workspaceId);
      } catch (_) {}
    }
    return updated;
  }

  /// Mirrors `PATCH /lists/{id}` project linkage changes onto cached tasks.
  void syncListProjectId(
    String workspaceId,
    String listId,
    String? nextProjectId,
  ) {
    bool changed = false;
    TaskSummary rewrite(TaskSummary t) {
      if (t.workspaceId == workspaceId &&
          t.listId == listId &&
          t.projectId != nextProjectId) {
        changed = true;
        return t.copyWithContainer(
          projectId: nextProjectId,
          clearProjectId: nextProjectId == null,
        );
      }
      return t;
    }

    _tasks = List<TaskSummary>.unmodifiable(_tasks.map(rewrite));
    for (final String parentId in _subtasksByParent.keys.toList()) {
      _subtasksByParent[parentId] = List<TaskSummary>.unmodifiable(
        _subtasksByParent[parentId]!.map(rewrite),
      );
    }
    if (_selectedTask != null) {
      final TaskSummary nextSel = rewrite(_selectedTask!.summary);
      if (nextSel != _selectedTask!.summary) {
        _selectedTask = _selectedTask!.copyWithSummary(nextSel);
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  void _cascadeContainerToDescendants(
    String parentId, {
    required String workspaceId,
    required String? projectId,
    required String? listId,
  }) {
    final Set<String> visited = <String>{parentId};
    void walk(String pid) {
      final List<TaskSummary>? children = _subtasksByParent[pid];
      if (children == null || children.isEmpty) {
        return;
      }
      final List<TaskSummary> updatedChildren = children.map((TaskSummary c) {
        return c.copyWithContainer(
          workspaceId: workspaceId,
          projectId: projectId,
          clearProjectId: projectId == null,
          listId: listId,
          clearListId: listId == null,
        );
      }).toList(growable: false);
      _subtasksByParent[pid] = List<TaskSummary>.unmodifiable(updatedChildren);
      for (final TaskSummary c in updatedChildren) {
        if (visited.add(c.id)) {
          walk(c.id);
        }
      }
    }

    walk(parentId);
  }

  Future<TaskDetail> promoteTask(
    String taskId, {
    String? workspaceId,
    PromoteTaskRequest? request,
  }) async {
    final TaskDetail promoted = await _repository.promoteTask(
      taskId,
      workspaceId: workspaceId,
      request: request,
    );
    _replaceTaskSummary(promoted.summary);
    if (_selectedTask?.id == taskId) {
      _selectedTask = promoted;
    }
    notifyListeners();
    return promoted;
  }

  void clearSelectedTask() {
    if (_selectedTask == null && _selectedSchedule == null) {
      return;
    }
    _selectedTask = null;
    _selectedSchedule = null;
    _selectedReminders = const <TaskReminder>[];
    _lastVisibilityState = null;
    notifyListeners();
  }

  Future<PublicTaskView> loadPublicTask(String publicShareId) {
    return _repository.getPublicTask(publicShareId);
  }

  Future<TaskDetail> toggleTaskCompleted(TaskSummary task) {
    final TaskStatus nextStatus =
        task.isCompleted ? TaskStatus.todo : TaskStatus.completed;
    return updateTask(
      task.id,
      UpdateTaskRequest(status: nextStatus, revision: task.revision),
    );
  }

  List<Attachment> attachmentsFor(String taskId) =>
      _attachmentsByTask[taskId] ?? const <Attachment>[];
  bool get isUploadingAttachment => _uploadingAttachment;

  Future<List<Attachment>> loadAttachments(String taskId) async {
    final List<Attachment> items = await _repository.listAttachments(taskId);
    _attachmentsByTask[taskId] = List<Attachment>.unmodifiable(items);
    notifyListeners();
    return _attachmentsByTask[taskId]!;
  }

  Future<Attachment> uploadAttachment({
    required String taskId,
    required String filename,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) async {
    _uploadingAttachment = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final Attachment created = await _repository.uploadAttachment(
        taskId: taskId,
        filename: filename,
        bytes: bytes,
        contentType: contentType,
      );
      _attachmentsByTask[taskId] = List<Attachment>.unmodifiable(<Attachment>[
        created,
        ...attachmentsFor(taskId).where((Attachment a) => a.id != created.id),
      ]);
      return created;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      rethrow;
    } finally {
      _uploadingAttachment = false;
      notifyListeners();
    }
  }

  Future<void> deleteAttachment(String taskId, String attachmentId) async {
    await _repository.deleteAttachment(attachmentId);
    _attachmentsByTask[taskId] = List<Attachment>.unmodifiable(
      attachmentsFor(taskId).where((Attachment a) => a.id != attachmentId),
    );
    notifyListeners();
  }

  Future<void> deleteTask(String taskId) async {
    await _repository.deleteTask(taskId);
    _tasks = List<TaskSummary>.unmodifiable(
      _tasks.where((TaskSummary item) => item.id != taskId),
    );
    _attachmentsByTask.remove(taskId);
    for (final String parentId in _subtasksByParent.keys.toList()) {
      _subtasksByParent[parentId] = List<TaskSummary>.unmodifiable(
        _subtasksByParent[parentId]!.where((TaskSummary item) => item.id != taskId),
      );
    }
    if (_selectedTask?.id == taskId) {
      _selectedTask = null;
    }
    notifyListeners();
  }

  /// Preview or toggle explicit public sharing on a task (T2.25).
  Future<PublicTaskView> previewPublicTask(
    String taskId, {
    bool includeDescription = false,
    bool includeSubtasks = false,
  }) {
    return _repository.getPublicPreview(
      taskId,
      includeDescription: includeDescription,
      includeSubtasks: includeSubtasks,
    );
  }

  Future<TaskVisibilityState> publishTaskPublicly(
    String taskId, {
    bool includeDescription = false,
    bool includeSubtasks = false,
  }) async {
    final TaskVisibilityState state = await _repository.updateTaskVisibility(
      taskId,
      UpdateTaskVisibilityRequest(
        visibility: 'public',
        confirmPublic: true,
        publicIncludeDescription: includeDescription,
        publicIncludeSubtasks: includeSubtasks,
      ),
    );
    _lastVisibilityState = state;
    if (_selectedTask?.id == taskId) {
      try {
        final TaskDetail refreshed = await _repository.getTask(taskId);
        _selectedTask = refreshed;
        _replaceTaskSummary(refreshed.summary);
      } catch (_) {}
    }
    notifyListeners();
    return state;
  }

  Future<TaskVisibilityState> revokePublicTask(String taskId) async {
    final TaskVisibilityState state = await _repository.updateTaskVisibility(
      taskId,
      const UpdateTaskVisibilityRequest(visibility: 'private'),
    );
    _lastVisibilityState = state;
    if (_selectedTask?.id == taskId) {
      try {
        final TaskDetail refreshed = await _repository.getTask(taskId);
        _selectedTask = refreshed;
        _replaceTaskSummary(refreshed.summary);
      } catch (_) {}
    }
    notifyListeners();
    return state;
  }

  /// Loads schedule and reminders for [taskId].
  Future<void> loadTaskScheduleAndReminders(String taskId) async {
    final List<Object> loaded = await Future.wait<Object>(<Future<Object>>[
      _repository.getSchedule(taskId),
      _repository.listTaskReminders(taskId),
    ]);
    _selectedSchedule = loaded[0] as TaskScheduleState;
    _selectedReminders = List<TaskReminder>.unmodifiable(
      loaded[1] as List<TaskReminder>,
    );
    notifyListeners();
  }

  /// Saves a flexible recurrence [spec] (interval, custom_dates, custom_cycle).
  Future<TaskScheduleState> saveTaskSchedule(
    String taskId,
    ScheduleSpec spec,
  ) async {
    final TaskScheduleState updated = await _repository.setSchedule(taskId, spec);
    _selectedSchedule = updated;
    _replaceTaskSummary(updated.task);
    notifyListeners();
    return updated;
  }

  /// Advances a recurring task to its next occurrence.
  Future<TaskScheduleState> completeTaskOccurrence(
    String taskId, {
    String? completedAt,
  }) async {
    final TaskScheduleState updated = await _repository.completeOccurrence(
      taskId,
      completedAt: completedAt,
    );
    _selectedSchedule = updated;
    _replaceTaskSummary(updated.task);
    notifyListeners();
    return updated;
  }

  /// Creates a notification or alarm reminder attached to [taskId].
  Future<TaskReminder> createTaskReminder({
    required String taskId,
    required String remindAt,
    ReminderKind kind = ReminderKind.notification,
  }) async {
    final TaskReminder created = await _repository.createReminder(
      taskId: taskId,
      remindAt: remindAt,
      kind: kind,
    );
    _selectedReminders = List<TaskReminder>.unmodifiable(<TaskReminder>[
      ..._selectedReminders,
      created,
    ]);
    notifyListeners();
    return created;
  }

  Future<void> _fetchTasks({
    required TaskListQuery query,
    String? workspaceId,
    bool append = false,
    bool drainAllPages = false,
  }) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final List<TaskSummary> collectedItems = <TaskSummary>[];
      List<TaskSummary> suggestions = const <TaskSummary>[];
      String? nextCursor = query.cursor;
      bool hasMore = false;
      final Set<String> seenCursors = <String>{};
      int pagesFetched = 0;

      while (true) {
        final TaskListQuery pageQuery = pagesFetched == 0
            ? query
            : TaskListQuery(
                view: query.view,
                date: query.date,
                includeSuggestions: false,
                projectId: query.projectId,
                listId: query.listId,
                parentTaskId: query.parentTaskId,
                taskKind: query.taskKind,
                status: query.status,
                workflowFlagId: query.workflowFlagId,
                tagId: query.tagId,
                horizon: query.horizon,
                horizonKey: query.horizonKey,
                cursor: nextCursor,
                limit: query.limit ?? 200,
              );
        final TaskPage page = workspaceId != null
            ? await _repository.listWorkspaceTasks(workspaceId, pageQuery)
            : await _repository.listUnifiedTasks(pageQuery);
        if (pagesFetched == 0 && page.suggestions != null) {
          suggestions = page.suggestions!;
        }
        collectedItems.addAll(page.items);
        nextCursor = page.nextCursor;
        hasMore = page.hasMore;
        pagesFetched += 1;

        if (!drainAllPages ||
            !hasMore ||
            nextCursor == null ||
            nextCursor.isEmpty ||
            !seenCursors.add(nextCursor) ||
            pagesFetched >= 20) {
          break;
        }
      }

      final List<TaskSummary> topLevel = append
          ? List<TaskSummary>.from(_tasks)
          : <TaskSummary>[];
      final Set<String> topLevelIds =
          topLevel.map((TaskSummary item) => item.id).toSet();
      if (!append) {
        _subtasksByParent.clear();
      }
      for (final TaskSummary item in collectedItems) {
        final String? pid =
            (item.parentTaskId != null && item.parentTaskId!.isNotEmpty)
                ? item.parentTaskId
                : null;
        if (pid != null) {
          topLevel.removeWhere((TaskSummary existing) => existing.id == item.id);
          topLevelIds.remove(item.id);
          final List<TaskSummary> group = List<TaskSummary>.from(
            _subtasksByParent[pid] ?? const <TaskSummary>[],
          );
          final int existingIdx =
              group.indexWhere((TaskSummary sub) => sub.id == item.id);
          if (existingIdx >= 0) {
            group[existingIdx] = item;
          } else {
            group.add(item);
          }
          _subtasksByParent[pid] = List<TaskSummary>.unmodifiable(group);
        } else if (topLevelIds.add(item.id)) {
          topLevel.add(item);
        }
      }
      _tasks = List<TaskSummary>.unmodifiable(topLevel);
      _suggestions = List<TaskSummary>.unmodifiable(suggestions);
      _nextCursor = nextCursor;
      _hasMore = hasMore;
    } on ApiException catch (error) {
      _errorMessage = error.text;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// On-demand paginated task search for the parent-task picker.
  /// Delegates to `GET /tasks/search` when backed by [RemoteTasksRepository],
  /// and falls back cleanly to local subtree-aware filtering in unit tests.
  Future<TaskSearchPage> searchTasks({
    String? query,
    String? workspaceId,
    String? excludeTaskId,
    int limit = 25,
    String? cursor,
    Map<String, String> workspaceNames = const <String, String>{},
    Map<String, String> projectNames = const <String, String>{},
    Map<String, String> listNames = const <String, String>{},
  }) async {
    final TasksRepository repo = _repository;
    if (repo is RemoteTasksRepository) {
      return repo.searchTasks(
        query: query,
        workspaceId: workspaceId,
        excludeTaskId: excludeTaskId,
        limit: limit,
        cursor: cursor,
      );
    }

    final List<TaskSummary> pool = allLoadedTasks;
    final Set<String> excluded = <String>{};
    if (excludeTaskId != null && excludeTaskId.trim().isNotEmpty) {
      final String rootId = excludeTaskId.trim();
      excluded.add(rootId);
      bool grew = true;
      while (grew) {
        grew = false;
        for (final TaskSummary t in pool) {
          if (t.parentTaskId != null &&
              excluded.contains(t.parentTaskId) &&
              excluded.add(t.id)) {
            grew = true;
          }
        }
      }
    }

    final String q = (query ?? '').trim().toLowerCase();
    final List<TaskSummary> filtered = pool.where((TaskSummary t) {
      if (excluded.contains(t.id)) {
        return false;
      }
      if (workspaceId != null &&
          workspaceId.trim().isNotEmpty &&
          t.workspaceId != workspaceId.trim()) {
        return false;
      }
      if (q.isNotEmpty && !t.title.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList()
      ..sort(
        (TaskSummary a, TaskSummary b) => b.updatedAt.compareTo(a.updatedAt),
      );

    final int clampedLimit = limit.clamp(1, 50);
    final int offset = int.tryParse((cursor ?? '').trim()) ?? 0;
    final int safeOffset = offset < 0 ? 0 : offset;
    final List<TaskSummary> slice = safeOffset >= filtered.length
        ? const <TaskSummary>[]
        : filtered.sublist(
            safeOffset,
            (safeOffset + clampedLimit).clamp(0, filtered.length),
          );
    final int nextOffset = safeOffset + slice.length;
    final bool more = nextOffset < filtered.length;

    return TaskSearchPage(
      items: slice
          .map(
            (TaskSummary t) => TaskSearchItem(
              id: t.id,
              workspaceId: t.workspaceId,
              workspaceName: workspaceNames[t.workspaceId] ?? t.workspaceId,
              projectId: t.projectId,
              projectName:
                  t.projectId == null ? null : projectNames[t.projectId!],
              listId: t.listId,
              listName: t.listId == null ? null : listNames[t.listId!],
              parentTaskId: t.parentTaskId,
              title: t.title,
              status: t.status,
              dueDate: t.dueDate,
              updatedAt: t.updatedAt,
            ),
          )
          .toList(growable: false),
      nextCursor: more ? '$nextOffset' : null,
      hasMore: more,
    );
  }

  Future<void> loadMore({String? workspaceId}) async {
    if (!_hasMore || _nextCursor == null || _loading) {
      return;
    }
    await _fetchTasks(
      workspaceId: workspaceId,
      append: true,
      query: TaskListQuery(
        view: _activeHorizon == null ? _activeSmartView : null,
        horizon: _activeHorizon,
        horizonKey: _activeHorizonKey,
        cursor: _nextCursor,
      ),
    );
  }

  void _replaceTaskSummary(TaskSummary summary) {
    if (_selectedTask != null && _selectedTask!.id == summary.id) {
      _selectedTask = _selectedTask!.copyWithSummary(summary);
    }
    final String? parentId =
        (summary.parentTaskId != null && summary.parentTaskId!.isNotEmpty)
            ? summary.parentTaskId
            : null;

    // Remove this task from any previous parent's subtask cache.
    for (final String existingParentId in _subtasksByParent.keys.toList()) {
      if (existingParentId == parentId) {
        continue;
      }
      final List<TaskSummary> existing = _subtasksByParent[existingParentId]!;
      if (existing.any((TaskSummary item) => item.id == summary.id)) {
        _subtasksByParent[existingParentId] = List<TaskSummary>.unmodifiable(
          existing.where((TaskSummary item) => item.id != summary.id),
        );
      }
    }

    if (parentId != null) {
      // Moved under a parent task: remove from top-level list and upsert under parent.
      _tasks = List<TaskSummary>.unmodifiable(
        _tasks.where((TaskSummary item) => item.id != summary.id),
      );
      final List<TaskSummary> children = List<TaskSummary>.from(
        _subtasksByParent[parentId] ?? const <TaskSummary>[],
      );
      final int childIdx =
          children.indexWhere((TaskSummary item) => item.id == summary.id);
      if (childIdx >= 0) {
        children[childIdx] = summary;
      } else {
        children.add(summary);
      }
      _subtasksByParent[parentId] = List<TaskSummary>.unmodifiable(children);
    } else {
      // Top-level task (or moved out of a parent back to top-level).
      final List<TaskSummary> copy = List<TaskSummary>.from(_tasks);
      final int idx =
          copy.indexWhere((TaskSummary item) => item.id == summary.id);
      if (idx >= 0) {
        copy[idx] = summary;
      } else {
        copy.insert(0, summary);
      }
      _tasks = List<TaskSummary>.unmodifiable(copy);
    }
  }
}

/// Manages strategic Goals, personal Life Roles, bindings, and role buckets.
class PlanningController extends ChangeNotifier {
  PlanningController({required PlanningRepository repository})
      : _repository = repository;

  final PlanningRepository _repository;

  List<GoalSummary> _goals = const <GoalSummary>[];
  final Map<String, List<GoalLink>> _goalLinksByGoal =
      <String, List<GoalLink>>{};
  List<UserRole> _roles = const <UserRole>[];
  List<UserRoleBinding> _bindings = const <UserRoleBinding>[];
  List<RolePlanningBucket> _roleBuckets = const <RolePlanningBucket>[];
  bool _loading = false;
  String? _errorMessage;

  List<GoalSummary> get goals => _goals;
  List<GoalLink> linksForGoal(String goalId) =>
      _goalLinksByGoal[goalId] ?? const <GoalLink>[];
  List<GoalSummary> goalsLinkedTo(GoalTargetType targetType, String targetId) {
    return _goals
        .where(
          (GoalSummary g) => (_goalLinksByGoal[g.id] ?? const <GoalLink>[])
              .any(
                (GoalLink l) =>
                    l.targetType == targetType && l.targetId == targetId,
              ),
        )
        .toList(growable: false);
  }

  UserRoleBinding? directRoleBinding(
    RoleTargetType targetType,
    String targetId,
  ) {
    for (final UserRoleBinding b in _bindings) {
      if (b.targetType == targetType && b.targetId == targetId) {
        return b;
      }
    }
    return null;
  }

  UserRole? roleById(String? roleId) {
    if (roleId == null || roleId.isEmpty) {
      return null;
    }
    for (final UserRole r in _roles) {
      if (r.id == roleId) {
        return r;
      }
    }
    return null;
  }

  /// Resolves the effective Life Role for [task] (direct task binding first,
  /// then ancestor parent task bindings when [taskById] is provided, then list,
  /// project, or workspace binding).
  ({UserRole role, RoleTargetType source})? effectiveRoleForTask(
    TaskSummary task, {
    Map<String, TaskSummary>? taskById,
  }) {
    final UserRoleBinding? direct =
        directRoleBinding(RoleTargetType.task, task.id);
    if (direct != null) {
      final UserRole? r = roleById(direct.userRoleId);
      if (r != null) {
        return (role: r, source: RoleTargetType.task);
      }
    }

    if (taskById != null) {
      String? cursor = task.parentTaskId;
      final Set<String> seen = <String>{task.id};
      int hops = 0;
      while (cursor != null && cursor.isNotEmpty && hops < 8) {
        if (!seen.add(cursor)) break;
        final UserRoleBinding? parentBinding =
            directRoleBinding(RoleTargetType.task, cursor);
        if (parentBinding != null) {
          final UserRole? r = roleById(parentBinding.userRoleId);
          if (r != null) {
            return (role: r, source: RoleTargetType.task);
          }
        }
        cursor = taskById[cursor]?.parentTaskId;
        hops += 1;
      }
    }

    final List<(RoleTargetType, String?)> chain = <(RoleTargetType, String?)>[
      (RoleTargetType.list, task.listId),
      (RoleTargetType.project, task.projectId),
      (RoleTargetType.workspace, task.workspaceId),
    ];
    for (final (RoleTargetType kind, String? id) in chain) {
      if (id == null || id.isEmpty) continue;
      final UserRoleBinding? b = directRoleBinding(kind, id);
      if (b != null) {
        final UserRole? r = roleById(b.userRoleId);
        if (r != null) {
          return (role: r, source: kind);
        }
      }
    }
    return null;
  }

  /// Resolves all distinct strategic Goals linked directly to [task] or
  /// inherited from its list or project.
  List<GoalSummary> effectiveGoalsForTask(TaskSummary task) {
    final Map<String, GoalSummary> matched = <String, GoalSummary>{};
    for (final GoalSummary g in goalsLinkedTo(GoalTargetType.task, task.id)) {
      matched[g.id] = g;
    }
    if (task.listId != null && task.listId!.isNotEmpty) {
      for (final GoalSummary g
          in goalsLinkedTo(GoalTargetType.list, task.listId!)) {
        matched[g.id] = g;
      }
    }
    if (task.projectId != null && task.projectId!.isNotEmpty) {
      for (final GoalSummary g
          in goalsLinkedTo(GoalTargetType.project, task.projectId!)) {
        matched[g.id] = g;
      }
    }
    return List<GoalSummary>.unmodifiable(matched.values);
  }

  List<UserRole> get roles => _roles;
  List<UserRoleBinding> get bindings => _bindings;
  List<RolePlanningBucket> get roleBuckets => _roleBuckets;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  Future<void> loadAll({
    String? workspaceId,
    TaskHorizon? horizon,
    String? horizonKey,
  }) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        _repository.listGoals(
          workspaceId: workspaceId,
          horizon: horizon,
          horizonKey: horizonKey,
        ),
        _repository.listRoles(),
        _repository.listRoleBindings(),
        _repository.getPlanningByRole(
          horizon: horizon,
          horizonKey: horizonKey,
        ),
      ]);
      _goals = List<GoalSummary>.unmodifiable(results[0] as List<GoalSummary>);
      _roles = List<UserRole>.unmodifiable(results[1] as List<UserRole>);
      _bindings = List<UserRoleBinding>.unmodifiable(
        results[2] as List<UserRoleBinding>,
      );
      _roleBuckets = List<RolePlanningBucket>.unmodifiable(
        results[3] as List<RolePlanningBucket>,
      );
      await _hydrateGoalLinks(_goals);
    } on ApiException catch (error) {
      _errorMessage = error.text;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<GoalDetail> createGoal(CreateGoalRequest request) async {
    final GoalDetail created = await _repository.createGoal(request);
    _goals = List<GoalSummary>.unmodifiable(<GoalSummary>[
      ..._goals,
      created.summary,
    ]);
    notifyListeners();
    return created;
  }

  Future<GoalDetail> updateGoal(String goalId, UpdateGoalRequest request) async {
    final GoalDetail updated = await _repository.updateGoal(goalId, request);
    final List<GoalSummary> next = _goals
        .map((GoalSummary item) => item.id == goalId ? updated.summary : item)
        .toList();
    _goals = List<GoalSummary>.unmodifiable(next);
    notifyListeners();
    return updated;
  }

  Future<void> deleteGoal(String goalId) async {
    await _repository.deleteGoal(goalId);
    _goals = List<GoalSummary>.unmodifiable(
      _goals.where((GoalSummary item) => item.id != goalId),
    );
    notifyListeners();
  }

  Future<void> _hydrateGoalLinks(List<GoalSummary> goals) async {
    if (goals.isEmpty) {
      _goalLinksByGoal.clear();
      return;
    }
    await Future.wait<void>(
      goals.map((GoalSummary g) async {
        try {
          final List<GoalLink> links = await _repository.listGoalLinks(g.id);
          _goalLinksByGoal[g.id] = List<GoalLink>.unmodifiable(links);
        } catch (_) {
          _goalLinksByGoal.putIfAbsent(g.id, () => const <GoalLink>[]);
        }
      }),
    );
  }

  Future<GoalLink> linkGoalTarget({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async {
    final GoalLink link = await _repository.addGoalLink(
      goalId: goalId,
      targetType: targetType,
      targetId: targetId,
    );
    final List<GoalLink> existing = List<GoalLink>.from(
      _goalLinksByGoal[goalId] ?? const <GoalLink>[],
    );
    existing.removeWhere(
      (GoalLink l) => l.targetType == targetType && l.targetId == targetId,
    );
    existing.add(link);
    _goalLinksByGoal[goalId] = List<GoalLink>.unmodifiable(existing);
    notifyListeners();
    return link;
  }

  Future<void> unlinkGoalTarget({
    required String goalId,
    required GoalTargetType targetType,
    required String targetId,
  }) async {
    await _repository.removeGoalLink(
      goalId: goalId,
      targetType: targetType,
      targetId: targetId,
    );
    final List<GoalLink> existing = List<GoalLink>.from(
      _goalLinksByGoal[goalId] ?? const <GoalLink>[],
    );
    existing.removeWhere(
      (GoalLink l) => l.targetType == targetType && l.targetId == targetId,
    );
    _goalLinksByGoal[goalId] = List<GoalLink>.unmodifiable(existing);
    notifyListeners();
  }

  Future<UserRole> createRole({required String name, String? description}) async {
    final UserRole created = await _repository.createRole(
      name: name,
      description: description,
    );
    _roles = List<UserRole>.unmodifiable(<UserRole>[..._roles, created]);
    notifyListeners();
    return created;
  }

  Future<void> deleteRole(String roleId) async {
    await _repository.deleteRole(roleId);
    _roles = List<UserRole>.unmodifiable(
      _roles.where((UserRole role) => role.id != roleId),
    );
    _bindings = List<UserRoleBinding>.unmodifiable(
      _bindings.where((UserRoleBinding b) => b.userRoleId != roleId),
    );
    notifyListeners();
  }

  Future<UserRoleBinding> bindRole({
    required RoleTargetType targetType,
    required String targetId,
    required String userRoleId,
  }) async {
    final UserRoleBinding binding = await _repository.setRoleBinding(
      targetType: targetType,
      targetId: targetId,
      userRoleId: userRoleId,
    );
    final List<UserRoleBinding> filtered = _bindings
        .where(
          (UserRoleBinding b) =>
              !(b.targetType == targetType && b.targetId == targetId),
        )
        .toList();
    filtered.add(binding);
    _bindings = List<UserRoleBinding>.unmodifiable(filtered);
    notifyListeners();
    return binding;
  }

  Future<void> unbindRole({
    required RoleTargetType targetType,
    required String targetId,
  }) async {
    await _repository.removeRoleBinding(
      targetType: targetType,
      targetId: targetId,
    );
    _bindings = List<UserRoleBinding>.unmodifiable(
      _bindings.where(
        (UserRoleBinding b) =>
            !(b.targetType == targetType && b.targetId == targetId),
      ),
    );
    notifyListeners();
  }
}

/// Manages synchronized AI task proposal drafts (review, accept/apply, reject).
class DraftsController extends ChangeNotifier {
  DraftsController({required DraftsRepository repository})
      : _repository = repository;

  final DraftsRepository _repository;

  List<AiDraftSummary> _drafts = const <AiDraftSummary>[];
  AiDraftDetail? _selectedDraft;
  bool _loading = false;
  String? _errorMessage;

  List<AiDraftSummary> get drafts => _drafts;
  List<AiDraftSummary> get pendingDrafts => List<AiDraftSummary>.unmodifiable(
        _drafts.where((AiDraftSummary d) => d.status == DraftStatus.pendingReview),
      );
  AiDraftDetail? get selectedDraft => _selectedDraft;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  Future<void> loadDrafts({DraftStatus? status}) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _drafts = List<AiDraftSummary>.unmodifiable(
        await _repository.listDrafts(status: status),
      );
    } on ApiException catch (error) {
      _errorMessage = error.text;
    } catch (_) {
      _errorMessage = 'Could not refresh AI drafts.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<AiDraftDetail> openDraft(String draftId) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final AiDraftDetail detail = await _repository.getDraft(draftId);
      _selectedDraft = detail;
      return detail;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<AiDraftDetail> updateDraft(
    String draftId,
    UpdateDraftRequest request,
  ) async {
    final AiDraftDetail updated = await _repository.updateDraft(
      draftId,
      request,
    );
    _replaceDraftSummary(updated.summary);
    if (_selectedDraft?.summary.id == draftId) {
      _selectedDraft = updated;
    }
    notifyListeners();
    return updated;
  }

  Future<ApplyDraftResult> acceptDraft(
    String draftId, {
    String? workspaceId,
    String? listId,
    List<int>? selectedIndices,
  }) async {
    final ApplyDraftResult result = await _repository.applyDraft(
      draftId,
      ApplyDraftRequest(
        workspaceId: workspaceId,
        listId: listId,
        selectedIndices: selectedIndices,
      ),
    );
    _replaceDraftSummary(result.draft);
    if (_selectedDraft?.summary.id == draftId) {
      _selectedDraft = null;
    }
    notifyListeners();
    return result;
  }

  Future<AiDraftSummary> rejectDraft(String draftId) async {
    final AiDraftSummary discarded = await _repository.discardDraft(draftId);
    _replaceDraftSummary(discarded);
    if (_selectedDraft?.summary.id == draftId) {
      _selectedDraft = null;
    }
    notifyListeners();
    return discarded;
  }

  void _replaceDraftSummary(AiDraftSummary updated) {
    final int idx =
        _drafts.indexWhere((AiDraftSummary item) => item.id == updated.id);
    if (idx < 0) {
      return;
    }
    final List<AiDraftSummary> copy = List<AiDraftSummary>.from(_drafts);
    copy[idx] = updated;
    _drafts = List<AiDraftSummary>.unmodifiable(copy);
  }
}
