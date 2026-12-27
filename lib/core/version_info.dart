/// Pure Dart Rule 29 version.json metadata model and single-line ICT formatter.
library;

import 'dart:convert';

import 'settings.dart';

const String _middleDot = '\u00B7';
const Duration _ictOffset = Duration(hours: 7);

final RegExp _forbiddenPrefixPattern = RegExp(
  r'^(release|version|deploy|deployed|updated|build)\b',
  caseSensitive: false,
);

/// Normalizes [version] for Rule 29 single-line display.
///
/// Strips one optional leading `v`/`V` and rejects empty values, line breaks,
/// and forbidden prefix labels (`Release`, `Version`, `Deploy`, `Deployed`,
/// `Updated`, `Build`).
String normalizeRule29Version(String version) {
  final String trimmed = version.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(version, 'version', 'Version must not be empty.');
  }
  if (trimmed.contains('\n') || trimmed.contains('\r')) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not contain line breaks.',
    );
  }
  if (_forbiddenPrefixPattern.hasMatch(trimmed)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  final String normalized = (trimmed.startsWith('v') || trimmed.startsWith('V'))
      ? trimmed.substring(1).trim()
      : trimmed;
  if (normalized.isEmpty) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must contain a version number after the v prefix.',
    );
  }
  if (_forbiddenPrefixPattern.hasMatch(normalized)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  return normalized;
}

/// Formats [deployedAt] strictly in ICT (`Asia/Bangkok`, `UTC+07:00`) as
/// `YYYY-MM-DD HH:mm:ss ICT`.
String formatRule29IctTimestamp(DateTime deployedAt) {
  final DateTime ict = deployedAt.toUtc().add(_ictOffset);
  final String year = ict.year.toString().padLeft(4, '0');
  final String month = ict.month.toString().padLeft(2, '0');
  final String day = ict.day.toString().padLeft(2, '0');
  final String hour = ict.hour.toString().padLeft(2, '0');
  final String minute = ict.minute.toString().padLeft(2, '0');
  final String second = ict.second.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute:$second ICT';
}

/// Formats canonical single-line version text matching Rule 29:
/// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
String formatRule29VersionLabel({
  required String version,
  required DateTime deployedAt,
}) {
  final String normalized = normalizeRule29Version(version);
  return 'v$normalized $_middleDot ${formatRule29IctTimestamp(deployedAt)}';
}

/// Compares two semantic version strings (ignoring leading `v` and build/tag
/// suffixes). Returns `< 0` if [left] < [right], `0` if equal, `> 0` if
/// [left] > [right].
int compareSemanticVersions(String left, String right) {
  List<int> parseParts(String raw) {
    final String stripped = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final String core = stripped.split('+').first.split('-').first;
    final List<String> segments = core.split('.');
    return List<int>.generate(
      3,
      (int idx) => idx < segments.length
          ? (int.tryParse(segments[idx].trim()) ?? 0)
          : 0,
      growable: false,
    );
  }

  final List<int> a = parseParts(left);
  final List<int> b = parseParts(right);
  for (int i = 0; i < 3; i++) {
    if (a[i] != b[i]) {
      return a[i].compareTo(b[i]);
    }
  }
  return 0;
}

/// Returns `true` when [latestVersion] is strictly newer than [currentVersion].
bool isRemoteVersionNewer({
  required String currentVersion,
  required String latestVersion,
}) {
  return compareSemanticVersions(latestVersion, currentVersion) > 0;
}

/// Machine-readable frontend release version metadata loaded from `version.json`.
///
/// Preserves Flutter's string fields (`version`, `build_number`) and separates
/// [version] and [deployedAt] while exposing the Rule 29 single-line display
/// string via [formattedLabel].
class AppVersionInfo {
  const AppVersionInfo({
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.packageName,
    required this.deployedAt,
  });

  factory AppVersionInfo.fromJson(Map<String, dynamic> json) {
    final String rawVersion = '${json['version'] ?? ''}'.trim();
    if (rawVersion.isEmpty) {
      throw const FormatException('version.json is missing version.');
    }
    final String normalizedVersion = normalizeRule29Version(rawVersion);

    final String rawDeployedAt = '${json['deployed_at'] ?? ''}'.trim();
    final DateTime parsedDeployedAt = rawDeployedAt.isNotEmpty
        ? DateTime.parse(rawDeployedAt)
        : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    return AppVersionInfo(
      appName: '${json['app_name'] ?? AppSettings.defaultAppSlug}',
      version: normalizedVersion,
      buildNumber: '${json['build_number'] ?? '1'}',
      packageName: '${json['package_name'] ?? AppSettings.defaultAppSlug}',
      deployedAt: parsedDeployedAt,
    );
  }

  /// Parses raw JSON text from `version.json`.
  factory AppVersionInfo.parse(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('version.json root must be a JSON object.');
    }
    return AppVersionInfo.fromJson(Map<String, dynamic>.from(decoded));
  }

  final String appName;
  final String version;
  final String buildNumber;
  final String packageName;
  final DateTime deployedAt;

  /// Canonical Rule 29 single-line display format:
  /// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
  String get formattedLabel => formatRule29VersionLabel(
        version: version,
        deployedAt: deployedAt,
      );

  /// Machine-readable ISO 8601 deployment timestamp rendered with `+07:00` ICT.
  String get deployedAtIctIso {
    final DateTime ict = deployedAt.toUtc().add(_ictOffset);
    final String year = ict.year.toString().padLeft(4, '0');
    final String month = ict.month.toString().padLeft(2, '0');
    final String day = ict.day.toString().padLeft(2, '0');
    final String hour = ict.hour.toString().padLeft(2, '0');
    final String minute = ict.minute.toString().padLeft(2, '0');
    final String second = ict.second.toString().padLeft(2, '0');
    return '$year-$month-${day}T$hour:$minute:$second+07:00';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'app_name': appName,
        'version': version,
        'build_number': buildNumber,
        'package_name': packageName,
        'deployed_at': deployedAtIctIso,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AppVersionInfo &&
        other.appName == appName &&
        other.version == version &&
        other.buildNumber == buildNumber &&
        other.packageName == packageName &&
        other.deployedAt.isAtSameMomentAs(deployedAt);
  }

  @override
  int get hashCode => Object.hash(
        appName,
        version,
        buildNumber,
        packageName,
        deployedAt.toUtc().millisecondsSinceEpoch,
      );
}
