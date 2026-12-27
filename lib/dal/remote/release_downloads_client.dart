/// Multi-platform direct distribution metadata client following the
/// `annotations` release distribution pattern (AS3.MIG.02).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_envelope.dart';
import '../../core/settings.dart';
import '../../domain/models/auth_models.dart';
import 'http_transport.dart';

/// Resolves verified multi-platform release metadata for Linux (`.tar.gz` or
/// `.zip` + install script), macOS (`.dmg`), Android (`.apk`), and iOS (`.ipa`).
///
/// Supports both `api_for_apps` download proxy metadata routes
/// (`/apps/tasks/v1/downloads/*`) and direct GitHub Releases metadata queries
/// against `wilsonborba/tasks` without hardcoding versions, sizes, or hashes.
class ReleaseDownloadsClient {
  const ReleaseDownloadsClient({
    required this.settings,
    required this.transport,
  });

  final AppSettings settings;
  final GatewayHttpTransport transport;

  static const Map<DownloadPlatform, _PlatformProxySpec> _proxySpecs =
      <DownloadPlatform, _PlatformProxySpec>{
    DownloadPlatform.linux: _PlatformProxySpec(
      metadataPath: '/downloads/linux-x64',
      downloadPath: '/downloads/linux-x64/tar.gz',
      extensions: <String>['.tar.gz', '.zip'],
      channel: AppDistributionChannel.direct,
    ),
    DownloadPlatform.macos: _PlatformProxySpec(
      metadataPath: '/downloads/macos/installer',
      downloadPath: '/downloads/macos/installer.dmg',
      extensions: <String>['.dmg'],
      channel: AppDistributionChannel.development,
    ),
    DownloadPlatform.android: _PlatformProxySpec(
      metadataPath: '/downloads/android',
      downloadPath: '/downloads/android/apk',
      extensions: <String>['.apk'],
      channel: AppDistributionChannel.direct,
    ),
    DownloadPlatform.ios: _PlatformProxySpec(
      metadataPath: '/downloads/ios',
      downloadPath: '/downloads/ios/manual.ipa',
      extensions: <String>['.ipa'],
      channel: AppDistributionChannel.manualInstallation,
    ),
  };

  /// Loads release metadata across all 4 native platforms from `api_for_apps`
  /// proxy endpoints, optionally falling back to public GitHub Releases API
  /// metadata when proxy routes are not yet provisioned.
  Future<PlatformDownloadCatalog> loadCatalog({
    bool fallbackToGitHubReleases = true,
  }) async {
    final List<PlatformReleaseLookup> proxyResults = await Future.wait(
      DownloadPlatform.values.map(_loadFromGatewayProxy),
    );
    final Map<DownloadPlatform, PlatformReleaseLookup> map =
        <DownloadPlatform, PlatformReleaseLookup>{
      for (final PlatformReleaseLookup item in proxyResults)
        item.platform: item,
    };

    final bool anyMissing = map.values.any(
      (PlatformReleaseLookup item) => !item.isAvailable,
    );
    if (fallbackToGitHubReleases && anyMissing) {
      final Map<DownloadPlatform, PlatformReleaseLookup> github =
          await loadFromGitHubReleases();
      for (final DownloadPlatform platform in DownloadPlatform.values) {
        if (!map[platform]!.isAvailable && github[platform]!.isAvailable) {
          map[platform] = github[platform]!;
        }
      }
    }

    return PlatformDownloadCatalog(
      entries: Map<DownloadPlatform, PlatformReleaseLookup>.unmodifiable(map),
      releasesPageUri: settings.githubReleasesPageUri,
    );
  }

  /// Checks desktop update metadata via `GET /apps/tasks/v1/downloads/{linux-x64|macos}`.
  Future<PlatformReleaseLookup> checkDesktopUpdate(
    DownloadPlatform platform,
  ) async {
    if (platform == DownloadPlatform.linux) {
      return _fetchGatewayEndpoint(
        platform: DownloadPlatform.linux,
        metadataPath: '/downloads/linux-x64',
        expectedDownloadPaths: const <String>['/downloads/linux-x64/tar.gz'],
        extensions: const <String>['.tar.gz', '.zip'],
        channel: AppDistributionChannel.direct,
      );
    }
    if (platform == DownloadPlatform.macos) {
      final PlatformReleaseLookup canonical = await _fetchGatewayEndpoint(
        platform: DownloadPlatform.macos,
        metadataPath: '/downloads/macos',
        expectedDownloadPaths: const <String>[
          '/downloads/macos/installer.dmg',
          '/downloads/macos/development.zip',
        ],
        extensions: const <String>['.dmg', '.zip'],
        channel: AppDistributionChannel.development,
      );
      if (canonical.isAvailable) {
        return canonical;
      }
      return _fetchGatewayEndpoint(
        platform: DownloadPlatform.macos,
        metadataPath: '/downloads/macos/installer',
        expectedDownloadPaths: const <String>[
          '/downloads/macos/installer.dmg',
          '/downloads/macos/development.zip',
        ],
        extensions: const <String>['.dmg', '.zip'],
        channel: AppDistributionChannel.development,
      );
    }
    return PlatformReleaseLookup(
      platform: platform,
      status: ReleaseLookupStatus.unavailable,
    );
  }

  /// Resolves platform release metadata directly from the public GitHub
  /// Releases API (`https://api.github.com/repos/wilsonborba/tasks/releases`).
  Future<Map<DownloadPlatform, PlatformReleaseLookup>>
      loadFromGitHubReleases() async {
    try {
      final http.Response response = await transport.rawClient.get(
        settings.githubReleasesApiUri,
        headers: const <String, String>{
          'Accept': 'application/vnd.github+json',
        },
      ).timeout(transport.requestTimeout);

      if (response.statusCode != 200) {
        return _allWithStatus(ReleaseLookupStatus.error);
      }

      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        return _allWithStatus(ReleaseLookupStatus.error);
      }

      final List<Map<String, dynamic>> releases = decoded
          .whereType<Map>()
          .map((Map item) => Map<String, dynamic>.from(item))
          .where(
            (Map<String, dynamic> r) =>
                r['draft'] != true && r['prerelease'] != true,
          )
          .toList(growable: false);

      final Map<DownloadPlatform, PlatformReleaseLookup> out =
          <DownloadPlatform, PlatformReleaseLookup>{};
      for (final DownloadPlatform platform in DownloadPlatform.values) {
        out[platform] = _matchGitHubAsset(platform, releases);
      }
      return Map<DownloadPlatform, PlatformReleaseLookup>.unmodifiable(out);
    } catch (_) {
      return _allWithStatus(ReleaseLookupStatus.error);
    }
  }

  Future<PlatformReleaseLookup> _loadFromGatewayProxy(
    DownloadPlatform platform,
  ) async {
    final _PlatformProxySpec spec = _proxySpecs[platform]!;
    final PlatformReleaseLookup primary = await _fetchGatewayEndpoint(
      platform: platform,
      metadataPath: spec.metadataPath,
      expectedDownloadPaths: platform == DownloadPlatform.macos
          ? <String>[
              '/downloads/macos/installer.dmg',
              '/downloads/macos/development.zip',
            ]
          : <String>[spec.downloadPath],
      extensions: platform == DownloadPlatform.macos
          ? const <String>['.dmg', '.zip']
          : spec.extensions,
      channel: spec.channel,
    );
    if (primary.isAvailable || platform != DownloadPlatform.macos) {
      return primary;
    }
    return _fetchGatewayEndpoint(
      platform: platform,
      metadataPath: '/downloads/macos',
      expectedDownloadPaths: const <String>[
        '/downloads/macos/installer.dmg',
        '/downloads/macos/development.zip',
      ],
      extensions: const <String>['.dmg', '.zip'],
      channel: AppDistributionChannel.development,
    );
  }

  Future<PlatformReleaseLookup> _fetchGatewayEndpoint({
    required DownloadPlatform platform,
    required String metadataPath,
    required List<String> expectedDownloadPaths,
    required List<String> extensions,
    required AppDistributionChannel channel,
  }) async {
    try {
      final ApiEnvelope<Map<String, dynamic>> envelope =
          await transport.getEnvelope<Map<String, dynamic>>(
        settings.tasksApiUri(metadataPath),
        (Object? raw) => raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{},
        authenticated: false,
      );
      final Map<String, dynamic> data = envelope.data;
      if (data['available'] == false) {
        return PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.unavailable,
        );
      }
      if (data['available'] != true) {
        return PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.error,
        );
      }
      final String downloadPath = '${data['download_path'] ?? ''}'.trim();
      final String? matchedPath = expectedDownloadPaths.cast<String?>().firstWhere(
            (String? candidate) =>
                candidate != null &&
                (downloadPath == candidate ||
                    downloadPath == '${AppSettings.tasksApiPrefix}$candidate'),
            orElse: () => null,
          );
      final String version = '${data['version'] ?? ''}'.trim();
      final String filename = '${data['filename'] ?? ''}'.trim();
      final Object? rawSize = data['size_bytes'];
      final int? sizeBytes = rawSize is int ? rawSize : null;
      final String sha256 = '${data['sha256'] ?? ''}'.trim().toLowerCase();

      if (matchedPath == null ||
          !isValidVersion(version) ||
          !isValidFilename(filename, extensions) ||
          sizeBytes == null ||
          sizeBytes <= 0 ||
          !isValidSha256(sha256)) {
        return PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.error,
        );
      }

      return PlatformReleaseLookup(
        platform: platform,
        status: ReleaseLookupStatus.available,
        asset: ReleaseAssetMetadata(
          platform: platform,
          version: version,
          filename: filename,
          sizeBytes: sizeBytes,
          sha256: sha256,
          downloadUrl: settings.tasksApiUri(matchedPath),
          installCommand: platform == DownloadPlatform.linux
              ? settings.linuxInstallCommand
              : null,
          channel: channel,
        ),
      );
    } on ApiException catch (error) {
      if (error.isNotFound) {
        return PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.unavailable,
        );
      }
      return PlatformReleaseLookup(
        platform: platform,
        status: ReleaseLookupStatus.error,
      );
    } catch (_) {
      return PlatformReleaseLookup(
        platform: platform,
        status: ReleaseLookupStatus.error,
      );
    }
  }

  PlatformReleaseLookup _matchGitHubAsset(
    DownloadPlatform platform,
    List<Map<String, dynamic>> releases,
  ) {
    final _PlatformProxySpec spec = _proxySpecs[platform]!;
    for (final Map<String, dynamic> release in releases) {
      final String rawTag = '${release['tag_name'] ?? ''}'.trim();
      final String version =
          rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
      if (!isValidVersion(version)) {
        continue;
      }
      final Object? rawAssets = release['assets'];
      if (rawAssets is! List) {
        continue;
      }
      for (final Object? entry in rawAssets) {
        if (entry is! Map) {
          continue;
        }
        final Map<String, dynamic> asset = Map<String, dynamic>.from(entry);
        final String name = '${asset['name'] ?? ''}'.trim();
        final String lowerName = name.toLowerCase();
        if (!_matchesPlatformFile(platform, lowerName, spec.extensions)) {
          continue;
        }
        if (!isValidFilename(name, spec.extensions)) {
          continue;
        }
        final int? sizeBytes = asset['size'] is int
            ? asset['size'] as int
            : (asset['size'] is num ? (asset['size'] as num).toInt() : null);
        final Uri? url = Uri.tryParse('${asset['browser_download_url'] ?? ''}');
        if (sizeBytes == null || sizeBytes <= 0 || url == null || !_isTrustedGitHubUrl(url)) {
          continue;
        }
        final String? sha256 = parseGitHubDigest(asset['digest'] as String?);
        final String proxiedPath =
            platform == DownloadPlatform.macos && lowerName.endsWith('.zip')
                ? '/downloads/macos/development.zip'
                : spec.downloadPath;
        return PlatformReleaseLookup(
          platform: platform,
          status: ReleaseLookupStatus.available,
          asset: ReleaseAssetMetadata(
            platform: platform,
            version: version,
            filename: name,
            sizeBytes: sizeBytes,
            downloadUrl: settings.tasksApiUri(proxiedPath),
            sha256: sha256,
            publishedAt: release['published_at'] as String?,
            installCommand: platform == DownloadPlatform.linux
                ? settings.linuxInstallCommand
                : null,
            channel: spec.channel,
          ),
        );
      }
    }
    return PlatformReleaseLookup(
      platform: platform,
      status: ReleaseLookupStatus.unavailable,
    );
  }

  bool _matchesPlatformFile(
    DownloadPlatform platform,
    String lowerName,
    List<String> extensions,
  ) {
    final bool hasExt = extensions.any(lowerName.endsWith);
    if (!hasExt) {
      return false;
    }
    switch (platform) {
      case DownloadPlatform.linux:
        return lowerName.contains('linux');
      case DownloadPlatform.macos:
        return lowerName.contains('macos') || lowerName.endsWith('.dmg');
      case DownloadPlatform.android:
        return lowerName.endsWith('.apk');
      case DownloadPlatform.ios:
        return lowerName.endsWith('.ipa');
    }
  }

  bool _isTrustedGitHubUrl(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == 'github.com' &&
        uri.path.startsWith(
          '/${settings.githubOwner}/${settings.githubRepo}/releases/download/',
        );
  }

  static String? parseGitHubDigest(String? digest) {
    if (digest == null) {
      return null;
    }
    final String trimmed = digest.trim().toLowerCase();
    if (!trimmed.startsWith('sha256:')) {
      return null;
    }
    final String hex = trimmed.substring(7);
    return isValidSha256(hex) ? hex : null;
  }

  static bool isValidVersion(String value) =>
      value.isNotEmpty &&
      value.length <= 80 &&
      RegExp(r'^[A-Za-z0-9.+_-]+$').hasMatch(value);

  static bool isValidFilename(String value, List<String> extensions) =>
      value.isNotEmpty &&
      value.length <= 180 &&
      RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(value) &&
      extensions.any(value.endsWith);

  static bool isValidSha256(String value) =>
      RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

  static Map<DownloadPlatform, PlatformReleaseLookup> _allWithStatus(
    ReleaseLookupStatus status,
  ) {
    return Map<DownloadPlatform, PlatformReleaseLookup>.unmodifiable(
      <DownloadPlatform, PlatformReleaseLookup>{
        for (final DownloadPlatform platform in DownloadPlatform.values)
          platform: PlatformReleaseLookup(platform: platform, status: status),
      },
    );
  }
}

class _PlatformProxySpec {
  const _PlatformProxySpec({
    required this.metadataPath,
    required this.downloadPath,
    required this.extensions,
    required this.channel,
  });

  final String metadataPath;
  final String downloadPath;
  final List<String> extensions;
  final AppDistributionChannel channel;
}
