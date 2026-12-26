/// Web HTTP client factory using credentialed requests for `.asodya.com` SSO.
library;

import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

http.Client createPlatformHttpClient() =>
    BrowserClient()..withCredentials = true;

String? readBrowserCookie(String name) {
  final String rawCookies = web.document.cookie;
  if (rawCookies.isEmpty) {
    return null;
  }
  for (final String entry in rawCookies.split(';')) {
    final String trimmed = entry.trim();
    final int eq = trimmed.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    final String key = trimmed.substring(0, eq).trim();
    if (key == name) {
      final String value = trimmed.substring(eq + 1);
      return Uri.decodeComponent(value);
    }
  }
  return null;
}

String? currentBrowserOrigin() {
  final String origin = web.window.location.origin;
  return origin.isEmpty ? null : origin;
}
