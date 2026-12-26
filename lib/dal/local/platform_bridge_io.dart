/// Native OS platform bridge (Linux, macOS, Android, iOS, Windows).
library;

import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _launcherChannel =
    MethodChannel('com.asodya.tasks/url_launcher');

void configureUrlStrategy() {}

String currentRoutePath() => '/';

void replaceBrowserPath(String path) {}

Future<bool> navigateExternal(Uri uri, {bool newTab = true}) async {
  final String raw = uri.toString();
  if (raw.isEmpty) {
    return false;
  }
  try {
    if (Platform.isLinux) {
      await Process.start('xdg-open', <String>[raw]);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', <String>[raw]);
      return true;
    }
    if (Platform.isWindows) {
      await Process.start('cmd', <String>['/c', 'start', '', raw]);
      return true;
    }
    final bool? opened = await _launcherChannel.invokeMethod<bool>(
      'openUrl',
      <String, String>{'url': raw},
    );
    return opened ?? false;
  } catch (_) {
    return false;
  }
}
