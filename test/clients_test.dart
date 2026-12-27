import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasks/app.dart';
import 'package:tasks/core/settings.dart';
import 'package:tasks/dal/local/secure_session_storage.dart';
import 'package:tasks/dal/remote/auth_gateway_client.dart';
import 'package:tasks/dal/remote/http_transport.dart';
import 'package:tasks/dal/remote/legal_consent_client.dart';
import 'package:tasks/dal/remote/release_downloads_client.dart';
import 'package:tasks/dal/remote/tasks_api_client.dart';
import 'package:tasks/domain/models/auth_models.dart';
import 'package:tasks/domain/models/draft_models.dart';
import 'package:tasks/domain/models/planning_models.dart';
import 'package:tasks/domain/models/schedule_models.dart';
import 'package:tasks/domain/models/task_models.dart';
import 'package:tasks/domain/models/workspace_models.dart';

http.Response _okEnvelope(String code, Object? data, {int status = 200}) {
  return http.Response(
    jsonEncode(<String, dynamic>{
      'message': <String, dynamic>{'code': code, 'text': 'OK'},
      'data': data,
    }),
    status,
    headers: const <String, String>{'content-type': 'application/json'},
  );
}

Map<String, dynamic> _sampleTaskJson({
  String id = 't-1',
  String title = 'Test Task',
}) =>
    <String, dynamic>{
      'id': id,
      'workspace_id': 'ws-1',
      'title': title,
      'owner_app_id': 'tasks',
      'created_via_app_id': 'tasks',
      'actor_type': 'human',
      'actor_id': 'user-uuid-1',
      'task_kind': 'todo',
      'status': 'todo',
      'priority': 0,
      'is_important': false,
      'position': 0,
      'visibility': 'private',
      'revision': 1,
      'has_body': false,
      'created_at': '2026-12-27T00:00:00Z',
      'updated_at': '2026-12-27T00:00:00Z',
    };

void main() {
  const AppSettings settings = AppSettings();

  group('AuthGatewayClient and shared /user/avatar/v1/ URL', () {
    test('checkSession builds /user/avatar/v1/{uuid} and never /apps/profile/', () async {
      final MockClient mock = MockClient((http.Request req) async {
        expect(req.url.toString(), 'https://api.asodya.com/user/info/v1/');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'User information retrieved successfully.',
            'data': <String, dynamic>{
              'uuid_id': 'abc-123',
              'email': 'wilson@asodya.com',
              'first_name': 'Wilson',
              'last_name': 'Borba',
              'access_level': 1,
              'is_active': true,
            },
          }),
          200,
        );
      });

      final GatewayHttpTransport transport = GatewayHttpTransport(client: mock);
      final AuthGatewayClient auth = AuthGatewayClient(
        settings: settings,
        transport: transport,
      );

      final AuthSessionUser? user = await auth.checkSession();
      expect(user, isNotNull);
      expect(user!.userUuidId, 'abc-123');
      expect(
        user.avatarUrl,
        'https://api.asodya.com/user/avatar/v1/abc-123',
      );
      expect(user.avatarUrl!.contains('/apps/profile/'), isFalse);
      expect(user.isAdmin, isTrue);
    });

    test('prepareNativeHandoff and finishNativeHandoff store session securely', () async {
      final InMemorySecureSessionStorage secureStorage =
          InMemorySecureSessionStorage();
      final MockClient mock = MockClient((http.Request req) async {
        if (req.url.path == '/apps/api/v1/exchange') {
          final Map<String, dynamic> body =
              jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['app_id'], 'tasks');
          expect(body['handoff_id'], isNotEmpty);
          expect(body['secret'], isNotEmpty);
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Logged in.',
              'data': <String, dynamic>{
                'session_id': 'sid-native-1',
                'csrf_token': 'csrf-native-1',
                'location': <String, dynamic>{
                  'city': 'Bangkok',
                  'country': 'Thailand',
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/user/sync/v1/log-out') {
          expect(req.headers['x-csrf-token'], 'csrf-native-1');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Logged out successfully.',
              'data': null,
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      NativeSession? activeSession;
      final GatewayHttpTransport transport = GatewayHttpTransport(
        client: mock,
        nativeSessionReader: () => activeSession,
      );
      final AuthGatewayClient auth = AuthGatewayClient(
        settings: settings,
        transport: transport,
        secureStorage: secureStorage,
        clock: () => DateTime.utc(2026, 12, 27, 10),
      );

      final PendingNativeHandoff handoff = auth.prepareNativeHandoff(
        handoffIdOverride: Uint8List.fromList(List<int>.filled(32, 7)),
        secretOverride: Uint8List.fromList(List<int>.filled(32, 9)),
        now: DateTime.utc(2026, 12, 27, 10),
      );
      expect(handoff.matchCode.length, 4);

      final Uri nativeSignIn = auth.buildNativeSignInUri(
        handoff,
        platform: 'linux',
      );
      expect(nativeSignIn.origin, 'https://auth.asodya.com');
      expect(nativeSignIn.path, '/login');
      expect(nativeSignIn.queryParameters.keys, <String>['app_context']);
      final String nativeEncrypted = nativeSignIn.queryParameters['app_context']!;
      final Map<String, dynamic> nativePayload = jsonDecode(
        encrypt.Encrypter(
          encrypt.Fernet(encrypt.Key.fromBase64(settings.authAppContextKey)),
        ).decrypt64(nativeEncrypted),
      ) as Map<String, dynamic>;
      expect(nativePayload['name'], 'Tasks');
      expect(nativePayload['url_app'], 'https://tasks.asodya.com');
      expect(
        nativePayload['logo_image_url'],
        'https://tasks.asodya.com/icons/Icon-192.png',
      );
      expect(nativePayload['primary_color'], '#0B0C10');
      expect(nativePayload['secondary_color'], '#8C52FF');
      expect(nativePayload['tertiary_color'], '#22D3EE');
      expect(nativePayload['quartary_color'], isNull);
      expect(nativePayload['handoff_id'], handoff.handoffId);
      expect(nativePayload['challenge'], handoff.challengeBase64Url);
      expect(nativePayload['platform'], 'linux');
      expect(
        () => auth.buildNativeSignInUri(handoff, platform: 'unsupported'),
        throwsArgumentError,
      );

      final NativeHandoffResult res = await auth.finishNativeHandoff(
        handoff,
        now: DateTime.utc(2026, 12, 27, 10, 5),
      );
      expect(res.status, NativeHandoffStatus.success);
      expect(res.message, 'Signed in from Bangkok, Thailand');
      activeSession = await auth.readStoredNativeSession();
      expect(activeSession?.sessionId, 'sid-native-1');

      await auth.logout();
      expect(await auth.readStoredNativeSession(), isNull);
    });

    test('exchangeWebToken sends app_id tasks and handles failures', () async {
      final MockClient mock = MockClient((http.Request req) async {
        expect(req.url.path, '/apps/api/v1/exchange');
        final Map<String, dynamic> body =
            jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['app_id'], 'tasks');
        if (body['auth_exchange_token'] == 'valid-tok') {
          return http.Response('{"message":"Success","data":null}', 200);
        }
        return http.Response('{"message":"Token has expired","data":null}', 400);
      });
      final AuthGatewayClient auth = AuthGatewayClient(
        settings: settings,
        transport: GatewayHttpTransport(client: mock),
      );

      expect(await auth.exchangeWebToken('valid-tok'), isTrue);
      expect(await auth.exchangeWebToken('expired-tok'), isFalse);
    });

    test('buildWebSignInUri encrypts Tasks app_context matching auth_apps Fernet contract', () {
      final AuthGatewayClient auth = AuthGatewayClient(
        settings: settings,
        transport: GatewayHttpTransport(
          client: MockClient((_) async => http.Response('', 200)),
        ),
        clock: () => DateTime.utc(2026, 12, 27, 4, 15, 0),
      );

      final Uri webSignIn = auth.buildWebSignInUri(
        returnOrigin: Uri.parse('https://tasks.asodya.com/overview?tab=today'),
      );
      expect(webSignIn.origin, 'https://auth.asodya.com');
      expect(webSignIn.path, '/login');
      expect(webSignIn.queryParameters.keys, <String>['app_context']);

      final String encrypted = webSignIn.queryParameters['app_context']!;
      final String decrypted = encrypt.Encrypter(
        encrypt.Fernet(encrypt.Key.fromBase64(settings.authAppContextKey)),
      ).decrypt64(encrypted);
      final Map<String, dynamic> payload =
          jsonDecode(decrypted) as Map<String, dynamic>;

      expect(payload['name'], 'Tasks');
      expect(payload['url_app'], 'https://tasks.asodya.com');
      expect(
        payload['logo_image_url'],
        'https://tasks.asodya.com/icons/Icon-192.png',
      );
      expect(payload['two_fa_auth'], isFalse);
      expect(payload['primary_color'], '#0B0C10');
      expect(payload['secondary_color'], '#8C52FF');
      expect(payload['tertiary_color'], '#22D3EE');
      expect(payload['quartary_color'], isNull);
      expect(payload['created_at'], '2026-12-27T04:15:00.000Z');
      expect(payload.containsKey('handoff_id'), isFalse);

      final Uri webSignUp = auth.buildWebSignInUri(signUp: true);
      expect(webSignUp.path, '/signup');
      expect(webSignUp.queryParameters['app_context'], isNotEmpty);
    });
  });

  group('LegalConsentClient', () {
    test('calls /apps/domain/v1/legal/status and /accept with CSRF', () async {
      final MockClient mock = MockClient((http.Request req) async {
        if (req.method == 'GET' &&
            req.url.path == '/apps/domain/v1/legal/status') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Legal acceptance status retrieved',
              'data': <String, dynamic>{
                'terms_of_service': <String, dynamic>{
                  'accepted': false,
                  'version': null,
                  'accepted_at': null,
                  'current_version': '2026-09-14',
                },
              },
            }),
            200,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/apps/domain/v1/legal/accept') {
          expect(req.headers['x-csrf-token'], 'csrf-cookie-1');
          final Map<String, dynamic> body =
              jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['document_type'], 'terms_of_service');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Accepted',
              'data': <String, dynamic>{
                'accepted': true,
                'version': '2026-09-14',
                'accepted_at': '2026-12-27T04:00:00Z',
                'current_version': '2026-09-14',
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final LegalConsentClient client = LegalConsentClient(
        settings: settings,
        transport: GatewayHttpTransport(
          client: mock,
          csrfReader: () => 'csrf-cookie-1',
        ),
      );

      final LegalConsentState status = await client.getStatus();
      expect(status.allAccepted, isFalse);
      final LegalConsentState updated = await client.acceptAllPending(status);
      expect(updated.allAccepted, isTrue);
    });
  });

  group('ReleaseDownloadsClient', () {
    test('resolves proxy metadata and falls back to GitHub Releases', () async {
      const String validSha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final MockClient mock = MockClient((http.Request req) async {
        if (req.url.path == '/apps/tasks/v1/downloads/linux-x64') {
          return _okEnvelope('desktop_release_checked', <String, dynamic>{
            'available': true,
            'platform': 'linux-x64',
            'download_path': '/downloads/linux-x64/tar.gz',
            'version': '0.1.0',
            'filename': 'tasks-0.1.0-linux-x64.tar.gz',
            'size_bytes': 1234567,
            'sha256': validSha,
          });
        }
        if (req.url.host == 'api.github.com') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'tag_name': 'v0.1.0',
                'draft': false,
                'prerelease': false,
                'published_at': '2026-12-27T00:00:00Z',
                'assets': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': 'tasks-0.1.0-macos.dmg',
                    'size': 2000000,
                    'browser_download_url':
                        'https://github.com/wilsonborba/tasks/releases/download/v0.1.0/tasks-0.1.0-macos.dmg',
                    'digest': 'sha256:$validSha',
                  },
                  <String, dynamic>{
                    'name': 'tasks-0.1.0-android.apk',
                    'size': 3000000,
                    'browser_download_url':
                        'https://github.com/wilsonborba/tasks/releases/download/v0.1.0/tasks-0.1.0-android.apk',
                    'digest': 'sha256:$validSha',
                  },
                  <String, dynamic>{
                    'name': 'tasks-0.1.0-ios.ipa',
                    'size': 4000000,
                    'browser_download_url':
                        'https://github.com/wilsonborba/tasks/releases/download/v0.1.0/tasks-0.1.0-ios.ipa',
                    'digest': 'sha256:$validSha',
                  },
                ],
              },
            ]),
            200,
          );
        }
        return _okEnvelope('not_found', null, status: 404);
      });

      final ReleaseDownloadsClient client = ReleaseDownloadsClient(
        settings: settings,
        transport: GatewayHttpTransport(client: mock),
      );
      final PlatformDownloadCatalog catalog = await client.loadCatalog();
      expect(catalog.hasAnyAvailable, isTrue);
      expect(
        catalog[DownloadPlatform.linux]?.asset?.installCommand,
        'curl -fsSL https://tasks.asodya.com/install.sh | bash',
      );
      expect(catalog[DownloadPlatform.macos]?.asset?.filename,
          'tasks-0.1.0-macos.dmg');
      expect(catalog[DownloadPlatform.android]?.asset?.filename,
          'tasks-0.1.0-android.apk');
      expect(
          catalog[DownloadPlatform.ios]?.asset?.filename, 'tasks-0.1.0-ios.ipa');
      for (final DownloadPlatform platform in DownloadPlatform.values) {
        final Uri? dl = catalog[platform]?.asset?.downloadUrl;
        expect(dl, isNotNull);
        expect(dl!.host, 'api.asodya.com');
        expect(dl.path, startsWith('/apps/tasks/v1/downloads/'));
      }
    });

    test('resolves macOS development.zip fallback from /downloads/macos when installer is unavailable', () async {
      const String validSha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final MockClient mock = MockClient((http.Request req) async {
        if (req.url.path == '/apps/tasks/v1/downloads/macos/installer') {
          return _okEnvelope('download_metadata_retrieved', <String, dynamic>{
            'available': false,
            'download_path': '/downloads/macos/installer.dmg',
          });
        }
        if (req.url.path == '/apps/tasks/v1/downloads/macos') {
          return _okEnvelope('download_metadata_retrieved', <String, dynamic>{
            'available': true,
            'download_path': '/downloads/macos/development.zip',
            'version': '1.1.0',
            'filename': 'tasks-1.1.0-macos-universal-development.zip',
            'size_bytes': 4096,
            'sha256': validSha,
          });
        }
        return _okEnvelope('download_metadata_retrieved', <String, dynamic>{
          'available': false,
        });
      });

      final ReleaseDownloadsClient client = ReleaseDownloadsClient(
        settings: settings,
        transport: GatewayHttpTransport(client: mock),
      );
      final PlatformDownloadCatalog catalog =
          await client.loadCatalog(fallbackToGitHubReleases: false);
      expect(catalog[DownloadPlatform.macos]?.isAvailable, isTrue);
      expect(
        catalog[DownloadPlatform.macos]?.asset?.downloadUrl.toString(),
        'https://api.asodya.com/apps/tasks/v1/downloads/macos/development.zip',
      );
    });

    test('checkDesktopUpdate queries canonical /downloads/linux-x64 and /downloads/macos endpoints', () async {
      const String validSha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final List<String> paths = <String>[];
      final MockClient mock = MockClient((http.Request req) async {
        paths.add(req.url.path);
        if (req.url.path == '/apps/tasks/v1/downloads/linux-x64') {
          return _okEnvelope('download_metadata_retrieved', <String, dynamic>{
            'available': true,
            'download_path': '/downloads/linux-x64/tar.gz',
            'version': '1.6.0',
            'filename': 'tasks-linux-x64-1.6.0.tar.gz',
            'size_bytes': 123456,
            'sha256': validSha,
          });
        }
        if (req.url.path == '/apps/tasks/v1/downloads/macos') {
          return _okEnvelope('download_metadata_retrieved', <String, dynamic>{
            'available': true,
            'download_path': '/downloads/macos/installer.dmg',
            'version': '1.6.0',
            'filename': 'tasks-macos-universal.dmg',
            'size_bytes': 234567,
            'sha256': validSha,
          });
        }
        return _okEnvelope('not_found', null, status: 404);
      });

      final ReleaseDownloadsClient client = ReleaseDownloadsClient(
        settings: settings,
        transport: GatewayHttpTransport(client: mock),
      );

      final PlatformReleaseLookup linux =
          await client.checkDesktopUpdate(DownloadPlatform.linux);
      expect(linux.isAvailable, isTrue);
      expect(linux.asset?.version, '1.6.0');
      expect(
        linux.asset?.downloadUrl.toString(),
        'https://api.asodya.com/apps/tasks/v1/downloads/linux-x64/tar.gz',
      );

      final PlatformReleaseLookup macos =
          await client.checkDesktopUpdate(DownloadPlatform.macos);
      expect(macos.isAvailable, isTrue);
      expect(macos.asset?.filename, 'tasks-macos-universal.dmg');
      expect(
        macos.asset?.downloadUrl.toString(),
        'https://api.asodya.com/apps/tasks/v1/downloads/macos/installer.dmg',
      );
      expect(
        paths,
        <String>[
          '/apps/tasks/v1/downloads/linux-x64',
          '/apps/tasks/v1/downloads/macos',
        ],
      );
    });
  });

  group('TasksApiClient full endpoint contract', () {
    test('routes workspaces, tasks, schedules, goals, roles, public share, and drafts accurately', () async {
      final List<String> recorded = <String>[];
      final MockClient mock = MockClient((http.Request req) async {
        recorded.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');

        if (req.method != 'GET' && req.url.path != '/apps/tasks/v1/public/tasks/pub-1') {
          expect(req.headers['x-csrf-token'], 'csrf-123');
        }

        switch ('${req.method} ${req.url.path}') {
          case 'POST /apps/tasks/v1/workspaces':
            return _okEnvelope(
              'workspace_created',
              <String, dynamic>{
                'workspace': <String, dynamic>{
                  'id': 'ws-app',
                  'slug': 'certifications',
                  'name': 'Certifications',
                  'kind': 'app',
                  'owner_app_id': 'certifications',
                  'allow_tasks_app_writes': true,
                  'allow_public_task_sharing': false,
                  'visibility': 'private',
                  'created_at': '2026-12-27T00:00:00Z',
                  'updated_at': '2026-12-27T00:00:00Z',
                },
              },
              status: 201,
            );
          case 'GET /apps/tasks/v1/tasks':
            return _okEnvelope('tasks_listed', <String, dynamic>{
              'items': <Map<String, dynamic>>[_sampleTaskJson()],
              'next_cursor': null,
              'has_more': false,
            });
          case 'PUT /apps/tasks/v1/tasks/t-1/schedule':
            return _okEnvelope('schedule_updated', <String, dynamic>{
              'task': _sampleTaskJson(),
              'schedule': jsonDecode(req.body),
              'next_due_at': '2027-01-20T09:00:00+07:00',
            });
          case 'GET /apps/tasks/v1/public/tasks/pub-1':
            expect(req.headers.containsKey('cookie'), isFalse);
            return _okEnvelope('public_task_retrieved', <String, dynamic>{
              'public_task': <String, dynamic>{
                'public_share_id': 'pub-1',
                'title': 'Public milestone',
                'status': 'todo',
                'updated_at': '2026-12-27T00:00:00Z',
              },
            });
          case 'PATCH /apps/tasks/v1/tasks/t-1/visibility':
            return _okEnvelope('task_visibility_updated', <String, dynamic>{
              'task_id': 't-1',
              'visibility': 'public',
              'public_share_id': 'pub-1',
              'public_include_description': false,
              'public_include_subtasks': false,
            });
          case 'POST /apps/tasks/v1/goals':
            return _okEnvelope(
              'goal_created',
              <String, dynamic>{
                'goal': <String, dynamic>{
                  'id': 'g-1',
                  'owner_user_uuid_id': 'user-uuid-1',
                  'title': 'Finish v3',
                  'visibility': 'private',
                  'has_body': false,
                  'progress': <String, dynamic>{
                    'progress_percent': 0,
                    'linked_tasks_total': 0,
                    'linked_tasks_completed': 0,
                    'child_goals_count': 0,
                  },
                  'created_at': '2026-12-27T00:00:00Z',
                  'updated_at': '2026-12-27T00:00:00Z',
                  'milestones': <Object>[],
                },
              },
              status: 201,
            );
          case 'POST /apps/tasks/v1/roles':
            return _okEnvelope(
              'role_created',
              <String, dynamic>{
                'role': <String, dynamic>{
                  'id': 'role-1',
                  'user_uuid_id': 'user-uuid-1',
                  'name': 'Engineer',
                  'created_at': '2026-12-27T00:00:00Z',
                },
              },
              status: 201,
            );
          case 'POST /apps/tasks/v1/drafts/d-1/apply':
            return _okEnvelope('draft_applied', <String, dynamic>{
              'draft': <String, dynamic>{
                'id': 'd-1',
                'owner_app_id': 'annotations',
                'user_uuid_id': 'user-uuid-1',
                'status': 'applied',
                'schema_name': 'ai_draft_payload',
                'schema_version': 2,
                'expires_at': '2027-01-03T00:00:00Z',
                'created_at': '2026-12-27T00:00:00Z',
                'updated_at': '2026-12-27T00:00:00Z',
              },
              'created_tasks': <Map<String, dynamic>>[
                <String, dynamic>{..._sampleTaskJson(), 'checklist': <Object>[]},
              ],
              'external_links': <Object>[],
            });
          default:
            return _okEnvelope('not_found', null, status: 404);
        }
      });

      final TasksApiClient api = TasksApiClient(
        settings: settings,
        transport: GatewayHttpTransport(
          client: mock,
          csrfReader: () => 'csrf-123',
        ),
      );

      final Workspace appBinding = await api.createAppWorkspaceBinding(
        name: 'Certifications',
        ownerAppId: 'certifications',
      );
      expect(appBinding.ownerAppId, 'certifications');

      final TaskPage page = await api.listUnifiedTasks(
        const TaskListQuery(horizon: TaskHorizon.week, horizonKey: '2026-W52'),
      );
      expect(page.items, hasLength(1));

      final TaskScheduleState schedule = await api.setSchedule(
        't-1',
        const ScheduleSpec(
          mode: ScheduleMode.customDates,
          customDates: <String>['2027-01-20', '2027-03-04'],
        ),
      );
      expect(schedule.nextDueAt, '2027-01-20T09:00:00+07:00');

      final TaskVisibilityState vis = await api.updateTaskVisibility(
        't-1',
        const UpdateTaskVisibilityRequest(
          visibility: 'public',
          confirmPublic: true,
        ),
      );
      expect(vis.publicShareId, 'pub-1');

      final PublicTaskView pub = await api.getPublicTask('pub-1');
      expect(pub.title, 'Public milestone');

      final GoalDetail goal = await api.createGoal(
        const CreateGoalRequest(title: 'Finish v3'),
      );
      expect(goal.summary.id, 'g-1');

      final UserRole role = await api.createRole(name: 'Engineer');
      expect(role.name, 'Engineer');

      final ApplyDraftResult applied = await api.applyDraft('d-1');
      expect(applied.draft.status, DraftStatus.applied);
      expect(applied.createdTasks, hasLength(1));

      expect(
        recorded,
        contains('GET /apps/tasks/v1/tasks?horizon=week&horizon_key=2026-W52'),
      );
    });

    test(
        'TasksAppContainer wires native handoff session into transport and hydrates cold starts',
        () async {
      final InMemorySecureSessionStorage sharedStorage =
          InMemorySecureSessionStorage();
      TestWidgetsFlutterBinding.ensureInitialized();
      final List<String> seenCookies = <String>[];
      final MockClient mock = MockClient((http.Request req) async {
        if (req.url.path == '/apps/api/v1/exchange') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Signed in from Bangkok, Thailand',
              'data': <String, dynamic>{
                'session_id': 'sid-container-1',
                'csrf_token': 'csrf-container-1',
                'location': <String, dynamic>{
                  'city': 'Bangkok',
                  'country': 'Thailand',
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/user/info/v1/') {
          final String cookie = req.headers['cookie'] ?? '';
          seenCookies.add(cookie);
          if (cookie == 'sid=sid-container-1; csrf=csrf-container-1') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'OK',
                'data': <String, dynamic>{
                  'user_uuid_id': '2117f5d5-04ce-4d75-ab51-6f313b81bdda',
                  'email': 'owner@example.com',
                  'access_level': 1,
                },
              }),
              200,
            );
          }
          return http.Response('{"message":"Unauthorized","data":null}', 401);
        }
        if (req.url.path == '/apps/domain/v1/legal/status') {
          return _okEnvelope('ok', <String, dynamic>{'documents': <String, dynamic>{}});
        }
        return http.Response('{}', 404);
      });

      final TasksAppContainer container = TasksAppContainer.create(
        settings: settings,
        secureStorage: sharedStorage,
        httpClient: mock,
      );
      container.authController.startNativeHandoff();
      final NativeHandoffResult res =
          await container.authController.finishNativeHandoff();
      expect(res.status, NativeHandoffStatus.success);
      expect(container.authController.isSignedIn, isTrue);
      expect(container.authController.user?.email, 'owner@example.com');
      expect(seenCookies.last, 'sid=sid-container-1; csrf=csrf-container-1');

      // Cold-start container with the same OS secure storage hydrates session.
      final TasksAppContainer coldStart = TasksAppContainer.create(
        settings: settings,
        secureStorage: sharedStorage,
        httpClient: mock,
      );
      await coldStart.authController.checkSession();
      expect(coldStart.authController.isSignedIn, isTrue);
      expect(coldStart.authController.user?.email, 'owner@example.com');
    });
  });
}
