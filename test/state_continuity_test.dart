import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasks/core/preferences.dart';
import 'package:tasks/core/settings.dart';
import 'package:tasks/dal/local/secure_session_storage.dart';
import 'package:tasks/dal/remote/auth_gateway_client.dart';
import 'package:tasks/dal/remote/http_transport.dart';
import 'package:tasks/domain/models/auth_models.dart';
import 'package:tasks/domain/models/workspace_models.dart';
import 'package:tasks/domain/repositories/tasks_repository.dart';
import 'package:tasks/domain/services/tasks_state_controller.dart';
import 'package:tasks/presentation/frontend/handlers/preferences_controller.dart';

class _InMemoryPrefsStore implements LocalPreferencesStore {
  final Map<String, Object> _map = <String, Object>{};

  @override
  Future<bool?> readBool(String key) async => _map[key] as bool?;

  @override
  Future<String?> readString(String key) async => _map[key] as String?;

  @override
  Future<void> remove(String key) async => _map.remove(key);

  @override
  Future<void> writeBool(String key, bool value) async => _map[key] = value;

  @override
  Future<void> writeString(String key, String value) async => _map[key] = value;
}

class _ClientBackedAuthRepo implements AuthRepository {
  _ClientBackedAuthRepo(this.client);

  final AuthGatewayClient client;

  @override
  String buildAvatarUrl(String userUuidId) => client.buildAvatarUrl(userUuidId);

  @override
  Future<AuthSessionUser?> checkSession() => client.checkSession();

  @override
  Future<UserProfile> getUserProfile() => client.getUserProfile();

  @override
  Future<PlatformReleaseLookup> checkDesktopUpdate(DownloadPlatform platform) =>
      throw UnimplementedError();

  @override
  Future<void> clearPendingNativeHandoff() => client.clearPendingNativeHandoff();

  @override
  PendingNativeHandoff prepareNativeHandoff() => client.prepareNativeHandoff();

  @override
  Future<bool> exchangeWebToken(String token) =>
      client.exchangeWebToken(token);

  @override
  Future<NativeHandoffResult> finishNativeHandoff(
    PendingNativeHandoff handoff,
  ) =>
      client.finishNativeHandoff(handoff);

  @override
  Future<LegalDocumentStatus> acceptLegalDocument(String documentType) async =>
      throw UnimplementedError();

  @override
  Future<LegalConsentState> getLegalStatus() async =>
      throw UnimplementedError();

  @override
  Future<PlatformDownloadCatalog> loadDownloadCatalog() async =>
      throw UnimplementedError();

  @override
  Future<void> logout() => client.logout();

  @override
  Future<({PendingNativeHandoff handoff, bool signUp})?>
      readPendingNativeHandoff() => client.readPendingNativeHandoff();

  @override
  Future<void> savePendingNativeHandoff(
    PendingNativeHandoff handoff, {
    bool signUp = false,
  }) =>
      client.persistPendingHandoff(handoff, signUp: signUp);
}

void main() {
  group('AS3.NATIVE.STATE.01 Tasks login handoff and workspace continuity', () {
    test(
      'persists pending handoff across cold AuthStateController restart and preserves on HANDOFF_NOT_FINISHED',
      () async {
        final InMemorySecureSessionStorage vault =
            InMemorySecureSessionStorage();
        final MockClient mock = MockClient((http.Request req) async {
          if (req.url.path.endsWith('/apps/api/v1/exchange')) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'data': <String, dynamic>{'code': 'HANDOFF_NOT_FINISHED'},
              }),
              404,
            );
          }
          return http.Response('{}', 401);
        });
        final GatewayHttpTransport transport = GatewayHttpTransport(client: mock);
        const AppSettings settings = AppSettings();

        final AuthStateController beforeKill = AuthStateController(
          repository: _ClientBackedAuthRepo(
            AuthGatewayClient(
              settings: settings,
              transport: transport,
              secureStorage: vault,
            ),
          ),
        );

        final PendingNativeHandoff started = await beforeKill.startNativeHandoff();
        expect(await vault.readPendingHandoff(), isNotNull);

        // Cold restart after Android OS process kill while browser is open.
        final AuthStateController afterKill = AuthStateController(
          repository: _ClientBackedAuthRepo(
            AuthGatewayClient(
              settings: settings,
              transport: transport,
              secureStorage: vault,
            ),
          ),
        );
        await afterKill.checkSession();
        expect(afterKill.status, AuthSessionStatus.signedOut);
        expect(afterKill.pendingHandoff, isNotNull);
        expect(afterKill.pendingHandoff!.handoffId, started.handoffId);
        expect(afterKill.pendingHandoff!.matchCode, started.matchCode);

        // Re-opening browser must reuse the exact active handoff.
        final PendingNativeHandoff reopened = await afterKill.startNativeHandoff();
        expect(reopened.handoffId, started.handoffId);
        expect(reopened.matchCode, started.matchCode);

        // HANDOFF_NOT_FINISHED must keep the pending handoff persisted.
        final NativeHandoffResult finishRes =
            await afterKill.finishNativeHandoff();
        expect(finishRes.status, NativeHandoffStatus.notFinished);
        expect(afterKill.pendingHandoff?.handoffId, started.handoffId);
        expect(await vault.readPendingHandoff(), isNotNull);

        // Explicit Start Over / cancel clears both RAM and secure vault.
        await afterKill.cancelPendingNativeHandoff();
        expect(afterKill.pendingHandoff, isNull);
        expect(await vault.readPendingHandoff(), isNull);
      },
    );

    test(
      'persists and restores workspace section, filter, open task, and clears on sign-out',
      () async {
        final _InMemoryPrefsStore store = _InMemoryPrefsStore();
        final PreferencesController prefs1 = PreferencesController(store: store);

        await prefs1.saveWorkspaceState(
          sectionId: 'board',
          workspaceFilterId: 'ws-123',
          updateWorkspaceFilter: true,
          selectedTaskId: 'task-456',
          updateSelectedTask: true,
          searchQuery: 'release',
          updateSearchQuery: true,
        );

        final PreferencesController prefs2 = PreferencesController(store: store);
        final restored = await prefs2.readWorkspaceState();
        expect(restored.sectionId, 'board');
        expect(restored.workspaceFilterId, 'ws-123');
        expect(restored.selectedTaskId, 'task-456');
        expect(restored.searchQuery, 'release');

        await prefs2.clearWorkspaceState();
        final cleared = await prefs2.readWorkspaceState();
        expect(cleared.sectionId, isNull);
        expect(cleared.workspaceFilterId, isNull);
        expect(cleared.selectedTaskId, isNull);
        expect(cleared.searchQuery, isNull);
      },
    );

    test(
      'protects personal and integration workspaces and default lists while allowing user-created deletions',
      () {
        const Workspace personal = Workspace(
          id: 'ws-p',
          slug: 'personal-1',
          name: 'Personal',
          kind: WorkspaceKind.personal,
          ownerAppId: 'tasks',
          allowTasksAppWrites: true,
          allowPublicTaskSharing: true,
          visibility: 'private',
          createdAt: '2026-12-29T00:00:00Z',
          updatedAt: '2026-12-29T00:00:00Z',
        );
        const Workspace annotationsWs = Workspace(
          id: 'ws-ann',
          slug: 'annotations-1',
          name: 'Annotations',
          kind: WorkspaceKind.team,
          ownerAppId: 'annotations',
          allowTasksAppWrites: true,
          allowPublicTaskSharing: true,
          visibility: 'private',
          createdAt: '2026-12-29T00:00:00Z',
          updatedAt: '2026-12-29T00:00:00Z',
        );
        const Workspace userWs = Workspace(
          id: 'ws-user',
          slug: 'team-custom',
          name: 'My Project Space',
          kind: WorkspaceKind.team,
          ownerAppId: 'tasks',
          allowTasksAppWrites: true,
          allowPublicTaskSharing: true,
          visibility: 'private',
          createdAt: '2026-12-29T00:00:00Z',
          updatedAt: '2026-12-29T00:00:00Z',
        );

        expect(personal.isIntegrationProtected, isTrue);
        expect(personal.canDelete, isFalse);
        expect(annotationsWs.isIntegrationProtected, isTrue);
        expect(annotationsWs.canDelete, isFalse);
        expect(userWs.isIntegrationProtected, isFalse);
        expect(userWs.canDelete, isTrue);

        const TaskList annDefaultList = TaskList(
          id: 'l-1',
          workspaceId: 'ws-ann',
          name: 'Annotations 523FA636C4',
          visibility: 'private',
          position: 0,
          createdAt: '2026-12-29T00:00:00Z',
          updatedAt: '2026-12-29T00:00:00Z',
        );
        const TaskList migratedList = TaskList(
          id: 'l-2',
          workspaceId: 'ws-ann',
          name: 'Infrastructure',
          visibility: 'private',
          position: 1,
          createdAt: '2026-12-29T00:00:00Z',
          updatedAt: '2026-12-29T00:00:00Z',
        );
        expect(
          annDefaultList.isProtected(
            workspace: annotationsWs,
            allWorkspaceLists: const <TaskList>[annDefaultList, migratedList],
          ),
          isTrue,
        );
        expect(
          migratedList.isProtected(
            workspace: annotationsWs,
            allWorkspaceLists: const <TaskList>[annDefaultList, migratedList],
          ),
          isFalse,
        );
      },
    );
  });
}
