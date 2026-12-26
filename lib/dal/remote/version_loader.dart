/// Remote and fallback loader for Rule 29 `version.json` metadata.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/version_info.dart';
import '../local/version_asset_loader.dart';

/// Loads [AppVersionInfo] from live web `/version.json` with fallback to the
/// bundled local release asset so offline native builds keep working.
class VersionLoader {
  VersionLoader({
    http.Client? client,
    VersionAssetLoader? assetLoader,
    this.webVersionUri,
  })  : _client = client,
        _assetLoader = assetLoader ?? AssetBundleVersionLoader();

  final http.Client? _client;
  final VersionAssetLoader _assetLoader;
  final Uri? webVersionUri;

  /// Loads `version.json` from the live web deployment when [preferRemote] is
  /// true, falling back cleanly to [_assetLoader] on error or native builds.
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

    return _assetLoader.loadBundled();
  }
}
