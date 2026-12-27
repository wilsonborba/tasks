import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasks/core/api_envelope.dart';
import 'package:tasks/core/logs.dart';
import 'package:tasks/core/preferences.dart';
import 'package:tasks/core/settings.dart';
import 'package:tasks/core/version_info.dart';
import 'package:tasks/dal/local/preferences_adapter.dart';
import 'package:tasks/dal/local/version_asset_loader.dart';
import 'package:tasks/dal/remote/version_loader.dart';
import 'package:tasks/presentation/frontend/handlers/app_router_controller.dart';
import 'package:tasks/presentation/frontend/handlers/preferences_controller.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this.assets);

  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    final String? content = assets[key];
    if (content == null) {
      throw FlutterError('Asset not found: $key');
    }
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));
    return ByteData.sublistView(bytes);
  }
}

void main() {
  group('AppSettings', () {
    const AppSettings settings = AppSettings();

    test('uses canonical Asodya production endpoints and single app name', () {
      expect(settings.apiBaseUrl, 'https://api.asodya.com');
      expect(settings.tasksAppUrl, 'https://tasks.asodya.com');
      expect(settings.supportsUrl, 'https://supports.asodya.com');
      expect(settings.profileUrl, 'https://profile.asodya.com');
      expect(settings.asodyaHubUrl, 'https://asodya.com');
      expect(settings.appSlug, 'tasks');
      expect(settings.appName, 'Tasks');
      expect(settings.appName.contains('Asodya'), isFalse);
    });

    test('builds /apps/tasks/v1, /user/avatar/v1/{uuid}, and direct support contactUri', () {
      expect(
        settings.tasksApiUri('/workspaces').toString(),
        'https://api.asodya.com/apps/tasks/v1/workspaces',
      );
      expect(
        settings.legalApiUri('/status').toString(),
        'https://api.asodya.com/apps/domain/v1/legal/status',
      );
      final Uri avatar = settings.avatarUri('user-uuid-123');
      expect(
        avatar.toString(),
        'https://api.asodya.com/user/avatar/v1/user-uuid-123',
      );
      expect(avatar.path.contains('/apps/profile/'), isFalse);
      expect(
        settings.supportPortalUri().toString(),
        'https://supports.asodya.com?app=tasks',
      );
      expect(
        settings.contactUri.toString(),
        'https://supports.asodya.com?app=tasks',
      );
      expect(
        () => settings.avatarUri('   '),
        throwsArgumentError,
      );
    });
  });

  group('AppLogger', () {
    test('redacts sensitive tokens and gates debug output on development', () {
      final List<String> lines = <String>[];
      final AppLogger prod = AppLogger(development: false, sink: lines.add);
      prod.debug('http', 'should not print');
      prod.info(
        'auth',
        'cookie sid=abc123; csrf=xyz789 Authorization: Bearer tok.en.123',
      );
      expect(lines, hasLength(1));
      expect(lines.first, contains('tasks.auth:'));
      expect(lines.first, isNot(contains('abc123')));
      expect(lines.first, isNot(contains('xyz789')));
      expect(lines.first, isNot(contains('tok.en.123')));
      expect(lines.first, contains('[redacted]'));

      final AppLogger dev = AppLogger(development: true, sink: lines.add);
      dev.debug('http', 'agent_token=secret_value_99');
      expect(lines, hasLength(2));
      expect(lines.last, contains('[DEBUG]'));
      expect(lines.last, isNot(contains('secret_value_99')));
    });
  });

  group('Rule 28 Option 2 API Envelope', () {
    test('decodes Option 2 success payload', () {
      const String body =
          '{"message":{"code":"workspaces_listed","text":"Workspaces retrieved."},"data":{"workspaces":[{"id":"ws-1"}]}}';
      final ApiEnvelope<Map<String, dynamic>> env =
          decodeApiEnvelope<Map<String, dynamic>>(
        statusCode: 200,
        body: body,
        dataParser: requireJsonMap,
      );
      expect(env.statusCode, 200);
      expect(env.message.code, 'workspaces_listed');
      expect(env.message.text, 'Workspaces retrieved.');
      expect(env.data['workspaces'], isA<List<dynamic>>());
    });

    test('surfaces HTTP 409 revision_conflict with structured details', () {
      const String body =
          '{"message":{"code":"revision_conflict","text":"Task changed after you opened it.","details":{"submitted_revision":4,"current_revision":5}},"data":null}';
      expect(
        () => decodeApiEnvelope<Object?>(
          statusCode: 409,
          body: body,
          dataParser: (Object? raw) => raw,
        ),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 409)
              .having((ApiException e) => e.isRevisionConflict, 'conflict', true)
              .having((ApiException e) => e.submittedRevision, 'submitted', 4)
              .having((ApiException e) => e.currentRevision, 'current', 5),
        ),
      );
    });

    test('handles gateway compatibility string message and malformed JSON', () {
      const String compat =
          '{"message":"User information retrieved successfully.","data":{"email":"a@b.com"}}';
      final ApiEnvelope<Map<String, dynamic>> env =
          decodeApiEnvelope<Map<String, dynamic>>(
        statusCode: 200,
        body: compat,
        dataParser: requireJsonMap,
      );
      expect(env.message.text, 'User information retrieved successfully.');
      expect(env.data['email'], 'a@b.com');

      expect(
        () => decodeApiEnvelope<Object?>(
          statusCode: 500,
          body: 'not-json',
          dataParser: (Object? raw) => raw,
        ),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.code, 'code', 'invalid_json'),
        ),
      );
    });

    test('PatchValue distinguishes absent, value, and explicit null clear', () {
      final Map<String, dynamic> map = <String, dynamic>{};
      const PatchValue<String>.absent().applyTo(map, 'a');
      const PatchValue<String>.value('hello').applyTo(map, 'b');
      const PatchValue<String>.clear().applyTo(map, 'c');

      expect(map.containsKey('a'), isFalse);
      expect(map['b'], 'hello');
      expect(map.containsKey('c'), isTrue);
      expect(map['c'], isNull);
    });
  });

  group('Rule 29 AppVersionInfo and VersionLoader', () {
    test('formats single-line ICT label and rejects forbidden prefixes', () {
      final AppVersionInfo info = AppVersionInfo.parse(
        '{"app_name":"tasks","version":"0.3.0","build_number":"12","package_name":"tasks","deployed_at":"2026-12-15T11:40:28Z"}',
      );
      expect(info.version, '0.3.0');
      expect(info.buildNumber, '12');
      expect(info.formattedLabel, 'v0.3.0 \u00B7 2026-12-15 18:40:28 ICT');
      expect(info.deployedAtIctIso, '2026-12-15T18:40:28+07:00');
      expect(info.formattedLabel.contains('\n'), isFalse);

      for (final String bad in <String>[
        '',
        'Release 0.3.0',
        'Version 0.3.0',
        'Deployed 0.3.0',
        'Build 12',
        '0.3.0\nnext',
      ]) {
        expect(() => normalizeRule29Version(bad), throwsArgumentError);
      }
    });

    test('compares semantic versions accurately for desktop update checks', () {
      expect(compareSemanticVersions('1.5.1', '1.5.1'), 0);
      expect(compareSemanticVersions('v1.6.0', '1.5.1+9'), greaterThan(0));
      expect(compareSemanticVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareSemanticVersions('1.5.0', '1.5.1'), lessThan(0));
      expect(
        isRemoteVersionNewer(currentVersion: '1.5.1', latestVersion: '1.6.0'),
        isTrue,
      );
      expect(
        isRemoteVersionNewer(currentVersion: '1.5.1', latestVersion: '1.5.1'),
        isFalse,
      );
      expect(
        isRemoteVersionNewer(currentVersion: '1.5.1', latestVersion: '1.4.9'),
        isFalse,
      );
    });

    test('loads remote version.json and falls back to bundled asset', () async {
      final _FakeAssetBundle bundle = _FakeAssetBundle(<String, String>{
        AppSettings.versionAssetPath:
            '{"app_name":"tasks","version":"0.1.0","build_number":"1","package_name":"tasks","deployed_at":"2026-12-27T03:54:59+07:00"}',
      });
      final AssetBundleVersionLoader assetLoader =
          AssetBundleVersionLoader(bundle: bundle);

      final MockClient okClient = MockClient(
        (http.Request _) async => http.Response(
          '{"app_name":"tasks","version":"0.2.5","build_number":"5","package_name":"tasks","deployed_at":"2026-12-27T10:00:00+07:00"}',
          200,
        ),
      );
      final VersionLoader remoteLoader = VersionLoader(
        client: okClient,
        assetLoader: assetLoader,
        webVersionUri: Uri.parse('https://tasks.asodya.com/version.json'),
      );
      final AppVersionInfo remote = await remoteLoader.load(preferRemote: true);
      expect(remote.formattedLabel, 'v0.2.5 \u00B7 2026-12-27 10:00:00 ICT');

      final MockClient failingClient = MockClient(
        (http.Request _) async => http.Response('unavailable', 503),
      );
      final VersionLoader fallbackLoader = VersionLoader(
        client: failingClient,
        assetLoader: assetLoader,
        webVersionUri: Uri.parse('https://tasks.asodya.com/version.json'),
      );
      final AppVersionInfo fallback = await fallbackLoader.load(
        preferRemote: true,
      );
      expect(fallback.formattedLabel, 'v0.1.0 \u00B7 2026-12-27 03:54:59 ICT');
    });

    test('repository web/version.json and bundled asset match Rule 29', () {
      final File webFile = File('web/version.json');
      final File assetFile = File(AppSettings.versionAssetPath);
      expect(webFile.existsSync(), isTrue);
      expect(assetFile.existsSync(), isTrue);

      final AppVersionInfo webVersion =
          AppVersionInfo.parse(webFile.readAsStringSync());
      final AppVersionInfo assetVersion =
          AppVersionInfo.parse(assetFile.readAsStringSync());
      expect(webVersion, assetVersion);
      expect(
        RegExp(r'^v\d+\.\d+\.\d+ \u00B7 \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} ICT$')
            .hasMatch(webVersion.formattedLabel),
        isTrue,
      );
    });
  });

  group('PreferencesController and AppPreferences', () {
    test('persists and restores theme mode, locale, and minimal3dMode', () async {
      expect(AppPreferences.normalizeLocaleCode('th_TH'), 'th');
      expect(AppPreferences.normalizeLocaleCode('pt-BR'), 'pt');
      expect(AppPreferences.normalizeLocaleCode('zz'), 'en');

      final InMemoryPreferencesStore store = InMemoryPreferencesStore();
      final PreferencesController first = PreferencesController(store: store);
      await first.load();
      expect(first.themeMode, ThemeMode.system);
      expect(first.locale, const Locale('en'));
      expect(first.minimal3dMode, isFalse);

      await first.setThemeMode(ThemeMode.dark);
      await first.setLocale(const Locale('th'));
      await first.setMinimal3dMode(true);

      final PreferencesController restored = PreferencesController(store: store);
      await restored.load();
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.locale, const Locale('th'));
      expect(restored.minimal3dMode, isTrue);

      await restored.toggleLightDark(Brightness.dark);
      expect(restored.themeMode, ThemeMode.light);
    });
  });

  group('TasksRoute deep-link and sync parsing', () {
    test('parses /tasks/<id>, /v1/tasks/<id>, /workspace?task=<id>, /drafts/<id>, and /sync tokens', () {
      final TasksRoute taskDeep = TasksRoute.parse('/tasks/t-123');
      expect(taskDeep.kind, TasksRouteKind.workspace);
      expect(taskDeep.focusedTaskId, 't-123');
      expect(taskDeep.signedOutUsesLanding, isTrue);

      final TasksRoute v1TaskDeep = TasksRoute.parse('/v1/tasks/t-456');
      expect(v1TaskDeep.kind, TasksRouteKind.workspace);
      expect(v1TaskDeep.focusedTaskId, 't-456');

      final TasksRoute wsQuery = TasksRoute.parse('/workspace?task=t-789');
      expect(wsQuery.kind, TasksRouteKind.workspace);
      expect(wsQuery.focusedTaskId, 't-789');
      expect(wsQuery.signedOutUsesLanding, isFalse);

      final TasksRoute draftDeep = TasksRoute.parse('/drafts/d-321');
      expect(draftDeep.kind, TasksRouteKind.workspace);
      expect(draftDeep.focusedDraftId, 'd-321');
      expect(draftDeep.opensDrafts, isTrue);
      expect(draftDeep.signedOutUsesLanding, isTrue);

      final TasksRoute syncRoute =
          TasksRoute.parse('/sync?auth_exchange_token=tok_abc');
      expect(syncRoute.kind, TasksRouteKind.sync);
      expect(syncRoute.syncToken, 'tok_abc');
    });
  });
}
