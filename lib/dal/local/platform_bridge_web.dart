/// Web browser platform bridge using `package:web` and `flutter_web_plugins`.
library;

import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

void configureUrlStrategy() {
  usePathUrlStrategy();
}

String currentRoutePath() {
  final String pathname = web.window.location.pathname;
  final String search = web.window.location.search;
  final String resolvedPath = pathname.isEmpty ? '/' : pathname;
  return search.isEmpty ? resolvedPath : '$resolvedPath$search';
}

void replaceBrowserPath(String path) {
  final String normalized = path.startsWith('/') ? path : '/$path';
  web.window.history.replaceState(null, '', normalized);
}

Future<bool> navigateExternal(Uri uri, {bool newTab = true}) async {
  final String target = uri.toString();
  if (target.isEmpty) {
    return false;
  }
  if (newTab) {
    web.window.open(target, '_blank', 'noopener,noreferrer');
  } else {
    web.window.location.assign(target);
  }
  return true;
}
