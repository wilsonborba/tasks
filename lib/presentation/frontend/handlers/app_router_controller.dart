/// Presentation route parser, browser history controller, and external URI
/// coordinator for Tasks across Web and Native platforms.
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';

import '../../../core/settings.dart';
import '../../../dal/local/platform_bridge.dart';
import '../../../domain/models/auth_models.dart';

/// Supported top-level routes on `tasks.asodya.com`.
enum TasksRouteKind {
  home,
  overview,
  downloads,
  about,
  contact,
  sync,
  publicTask,
  workspace,
}

/// Parsed immutable route snapshot.
@immutable
class TasksRoute {
  const TasksRoute({
    required this.kind,
    required this.rawPath,
    this.subTab,
    this.platformFilter,
    this.syncToken,
    this.publicShareToken,
    this.focusedTaskId,
    this.focusedDraftId,
    this.opensDrafts = false,
    this.signedOutUsesLanding = false,
  });

  factory TasksRoute.parse(String raw) {
    final String normalized = raw.trim().isEmpty ? '/' : raw.trim();
    final Uri uri = Uri.tryParse(normalized) ?? Uri(path: '/');
    final List<String> segments = uri.pathSegments
        .where((String s) => s.trim().isNotEmpty)
        .map((String s) => s.trim())
        .toList();

    if (segments.isEmpty) {
      return const TasksRoute(kind: TasksRouteKind.home, rawPath: '/');
    }

    final String first = segments.first.toLowerCase();
    switch (first) {
      case 'overview':
        final String tab = segments.length > 1
            ? segments[1].toLowerCase()
            : 'features';
        return TasksRoute(
          kind: TasksRouteKind.overview,
          rawPath: '/overview${segments.length > 1 ? '/$tab' : ''}',
          subTab: tab,
        );
      case 'downloads':
        DownloadPlatform? platform;
        if (segments.length > 1) {
          platform = _parseDownloadPlatform(segments[1]);
        }
        return TasksRoute(
          kind: TasksRouteKind.downloads,
          rawPath: platform == null
              ? '/downloads'
              : '/downloads/${platform.name}',
          platformFilter: platform,
        );
      case 'about':
        return const TasksRoute(
          kind: TasksRouteKind.about,
          rawPath: '/about',
        );
      case 'contact':
        return const TasksRoute(
          kind: TasksRouteKind.contact,
          rawPath: '/contact',
        );
      case 'sync':
        final String? token = uri.queryParameters['auth_exchange_token']?.trim();
        return TasksRoute(
          kind: TasksRouteKind.sync,
          rawPath: '/sync',
          syncToken: token != null && token.isNotEmpty ? token : null,
        );
      case 'public':
        if (segments.length >= 3 && segments[1].toLowerCase() == 'tasks') {
          final String shareToken = Uri.decodeComponent(segments[2]).trim();
          return TasksRoute(
            kind: TasksRouteKind.publicTask,
            rawPath: '/public/tasks/$shareToken',
            publicShareToken: shareToken,
          );
        }
        return const TasksRoute(kind: TasksRouteKind.home, rawPath: '/');
      case 'tasks':
        final String? taskId = segments.length >= 2
            ? _nonEmpty(Uri.decodeComponent(segments[1]).trim())
            : _firstNonEmptyParam(uri, const <String>['task', 'task_id']);
        return TasksRoute(
          kind: TasksRouteKind.workspace,
          rawPath: taskId == null
              ? '/tasks'
              : '/tasks/${Uri.encodeComponent(taskId)}',
          focusedTaskId: taskId,
          signedOutUsesLanding: true,
        );
      case 'v1':
        if (segments.length >= 3 && segments[1].toLowerCase() == 'tasks') {
          final String? taskId =
              _nonEmpty(Uri.decodeComponent(segments[2]).trim());
          return TasksRoute(
            kind: TasksRouteKind.workspace,
            rawPath: taskId == null
                ? '/tasks'
                : '/tasks/${Uri.encodeComponent(taskId)}',
            focusedTaskId: taskId,
            signedOutUsesLanding: true,
          );
        }
        return const TasksRoute(kind: TasksRouteKind.home, rawPath: '/');
      case 'drafts':
        final String? draftId = segments.length >= 2
            ? _nonEmpty(Uri.decodeComponent(segments[1]).trim())
            : _firstNonEmptyParam(uri, const <String>['draft', 'draft_id']);
        return TasksRoute(
          kind: TasksRouteKind.workspace,
          rawPath: draftId == null
              ? '/drafts'
              : '/drafts/${Uri.encodeComponent(draftId)}',
          focusedDraftId: draftId,
          opensDrafts: true,
          signedOutUsesLanding: true,
        );
      case 'workspace':
      case 'app':
        final String? pathTaskId =
            segments.length >= 3 && segments[1].toLowerCase() == 'tasks'
                ? _nonEmpty(Uri.decodeComponent(segments[2]).trim())
                : null;
        final String? queryTaskId =
            _firstNonEmptyParam(uri, const <String>['task', 'task_id']);
        final String? resolvedTaskId = pathTaskId ?? queryTaskId;

        final String? pathDraftId =
            segments.length >= 3 && segments[1].toLowerCase() == 'drafts'
                ? _nonEmpty(Uri.decodeComponent(segments[2]).trim())
                : null;
        final String? queryDraftId =
            _firstNonEmptyParam(uri, const <String>['draft', 'draft_id']);
        final String? resolvedDraftId = pathDraftId ?? queryDraftId;
        final bool wantsDrafts =
            resolvedDraftId != null ||
            (segments.length >= 2 && segments[1].toLowerCase() == 'drafts');

        String rawPath = '/workspace';
        if (resolvedTaskId != null) {
          rawPath = '/workspace?task=${Uri.encodeQueryComponent(resolvedTaskId)}';
        } else if (resolvedDraftId != null) {
          rawPath =
              '/workspace?draft=${Uri.encodeQueryComponent(resolvedDraftId)}';
        }
        return TasksRoute(
          kind: TasksRouteKind.workspace,
          rawPath: rawPath,
          focusedTaskId: resolvedTaskId,
          focusedDraftId: resolvedDraftId,
          opensDrafts: wantsDrafts,
        );
      default:
        return const TasksRoute(kind: TasksRouteKind.home, rawPath: '/');
    }
  }

  final TasksRouteKind kind;
  final String rawPath;
  final String? subTab;
  final DownloadPlatform? platformFilter;
  final String? syncToken;
  final String? publicShareToken;
  final String? focusedTaskId;
  final String? focusedDraftId;
  final bool opensDrafts;
  final bool signedOutUsesLanding;

  AsodyaPublicNavDestination get publicNavDestination {
    switch (kind) {
      case TasksRouteKind.overview:
        return AsodyaPublicNavDestination.overview;
      case TasksRouteKind.downloads:
        return AsodyaPublicNavDestination.downloads;
      case TasksRouteKind.about:
        return AsodyaPublicNavDestination.about;
      case TasksRouteKind.contact:
        return AsodyaPublicNavDestination.contact;
      case TasksRouteKind.home:
      case TasksRouteKind.sync:
      case TasksRouteKind.publicTask:
      case TasksRouteKind.workspace:
        return AsodyaPublicNavDestination.home;
    }
  }

  static String? _nonEmpty(String? raw) {
    if (raw == null) {
      return null;
    }
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _firstNonEmptyParam(Uri uri, List<String> keys) {
    for (final String key in keys) {
      final String? value = _nonEmpty(uri.queryParameters[key]);
      if (value != null) {
        return value;
      }
    }
    return null;
  }

  static DownloadPlatform? _parseDownloadPlatform(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'linux':
        return DownloadPlatform.linux;
      case 'macos':
      case 'mac':
        return DownloadPlatform.macos;
      case 'android':
        return DownloadPlatform.android;
      case 'ios':
        return DownloadPlatform.ios;
      default:
        return null;
    }
  }
}

/// Manages active route state, browser URL history sync, and external link
/// dispatch across Web and Native platforms.
class AppRouterController extends ChangeNotifier {
  AppRouterController({
    required this.settings,
    required this.platformBridge,
    required this.isWeb,
    required this.targetPlatform,
    String? initialPath,
    Future<bool> Function(Uri uri)? externalUriHandler,
    void Function(String path)? browserPathReplacer,
  })  : _externalUriHandler = externalUriHandler,
        _browserPathReplacer = browserPathReplacer,
        _route = TasksRoute.parse(
          initialPath ?? (isWeb ? platformBridge.currentRoutePath() : '/'),
        );

  final AppSettings settings;
  final PlatformBridge platformBridge;
  final bool isWeb;
  final TargetPlatform targetPlatform;
  final Future<bool> Function(Uri uri)? _externalUriHandler;
  final void Function(String path)? _browserPathReplacer;

  TasksRoute _route;

  TasksRoute get route => _route;

  /// Canonical platform slug expected by `auth_apps` native handoff.
  String get nativeHandoffPlatformSlug {
    switch (targetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return 'linux';
    }
  }

  /// Navigates to an in-app route path (for example `/overview`, `/downloads`,
  /// `/workspace`, `/tasks/task-123`, `/public/tasks/abc123`) and synchronizes
  /// browser history on web.
  void navigateTo(String path, {bool updateBrowserHistory = true}) {
    final TasksRoute next = TasksRoute.parse(path);
    _route = next;
    if (isWeb && updateBrowserHistory) {
      replaceBrowserUrl(next.rawPath);
    }
    notifyListeners();
  }

  /// Replaces the browser address bar path without triggering a page reload.
  void replaceBrowserUrl(String path) {
    if (_browserPathReplacer != null) {
      _browserPathReplacer(path);
      return;
    }
    platformBridge.replaceBrowserPath(path);
  }

  /// Opens an external URI in a new tab (or same tab when [newTab] is false).
  Future<bool> openExternalUri(Uri uri, {bool newTab = true}) async {
    if (_externalUriHandler != null) {
      return _externalUriHandler(uri);
    }
    return platformBridge.navigateExternal(uri, newTab: newTab);
  }
}
