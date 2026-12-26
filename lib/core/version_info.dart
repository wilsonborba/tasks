/// Rule 29 version.json metadata model, loader, and single-line ICT formatter.
library;

import 'dart:convert';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'settings.dart';

/// Machine-readable frontend release version metadata loaded from `version.json`.
///
/// Preserves Flutter's string fields (`version`, `build_number`) and separates
/// [version] and [deployedAt] while exposing the Rule 29 single-line display
/// string via [formattedLabel].
@immutable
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
    final String normalizedVersion = normalizeAsodyaVersion(rawVersion);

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
  String get formattedLabel => formatAsodyaVersionLabel(
        version: version,
        deployedAt: deployedAt,
      );

  /// Machine-readable ISO 8601 deployment timestamp rendered with `+07:00` ICT.
  String get deployedAtIctIso {
    final DateTime ict = deployedAt.toUtc().add(const Duration(hours: 7));
    final String year = ict.year.toString().padLeft(4, '0');
    final String month = ict.month.toString().padLeft(2, '0');
    final String day = ict.day.toString().padLeft(2, '0');
    final String hour = ict.hour.toString().padLeft(2, '0');
    final String minute = ict.minute.toString().padLeft(2, '0');
    final String second = ict.second.toString().padLeft(2, '0');
    return '$year-$month-$day' 'T$hour:$minute:$second+07:00';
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

/// Loads [AppVersionInfo] from web `/version.json` or the bundled native asset.
class VersionLoader {
  VersionLoader({
    http.Client? client,
    AssetBundle? bundle,
    this.assetPath = AppSettings.versionAssetPath,
    this.webVersionUri,
  })  : _client = client,
        _bundle = bundle ?? rootBundle;

  final http.Client? _client;
  final AssetBundle _bundle;
  final String assetPath;
  final Uri? webVersionUri;

  /// Loads `version.json` from the live web deployment when [preferRemote] is
  /// true, falling back cleanly to the bundled asset so offline native builds
  /// always display the embedded version and ICT timestamp.
  Future<AppVersionInfo> load({bool preferRemote = kIsWeb}) async {
    if (preferRemote && _client != null) {
      final Uri uri = webVersionUri ?? Uri.parse('/version.json');
      try {
        final http.Response response = await _client.get(
          uri,
          headers: const <String, String>{'Accept': 'application/json'},
        );
        if (response.statusCode == 200) {
          return AppVersionInfo.parse(utf8.decode(response.bodyBytes));
        }
      } catch (_) {
        // Fall back to the bundled release version asset.
      }
    }

    final String raw = await _bundle.loadString(assetPath);
    return AppVersionInfo.parse(raw);
  }
}
