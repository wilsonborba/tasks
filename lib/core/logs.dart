/// Structured application logger with secret redaction.
library;

import 'package:flutter/foundation.dart';

/// Log severity levels aligned with Asodya backend and frontend standards.
enum AppLogLevel { debug, info, warning, error }

typedef AppLogSink = void Function(String line);

/// Application logger that gates debug messages behind [development] and
/// redacts sensitive tokens before output.
class AppLogger {
  AppLogger({
    this.development = false,
    this.appSlug = 'tasks',
    AppLogSink? sink,
  }) : _sink = sink ?? _defaultSink;

  final bool development;
  final String appSlug;
  final AppLogSink _sink;

  static final List<RegExp> _secretPatterns = <RegExp>[
    RegExp(
      r'(sid|csrf|auth_exchange_token|agent_token|invite_token|signing_secret|secret|token|password)\s*[=:]\s*[^\s;,&"]+',
      caseSensitive: false,
    ),
    RegExp(
      r'"(session_id|csrf_token|auth_exchange_token|agent_token|invite_token|signing_secret|secret)"\s*:\s*"[^"]*"',
      caseSensitive: false,
    ),
    RegExp(r'Bearer\s+[A-Za-z0-9._~+/-]+=*', caseSensitive: false),
  ];

  /// Replaces tokens, cookies, and secret fields with `[redacted]`.
  static String sanitize(String raw) {
    String output = raw;
    for (final RegExp pattern in _secretPatterns) {
      output = output.replaceAll(pattern, '[redacted]');
    }
    return output;
  }

  void debug(String module, String message) {
    if (!development) {
      return;
    }
    _emit(AppLogLevel.debug, module, message);
  }

  void info(String module, String message) {
    _emit(AppLogLevel.info, module, message);
  }

  void warning(String module, String message) {
    _emit(AppLogLevel.warning, module, message);
  }

  void error(String module, String message) {
    _emit(AppLogLevel.error, module, message);
  }

  void _emit(AppLogLevel level, String module, String message) {
    final String timestamp = DateTime.now().toUtc().toIso8601String();
    final String clean = sanitize(message);
    _sink('$timestamp [${level.name.toUpperCase()}] $appSlug.$module: $clean');
  }

  static void _defaultSink(String line) {
    debugPrint(line);
  }
}
