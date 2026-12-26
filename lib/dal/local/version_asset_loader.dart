/// Local asset loader for bundled Rule 29 `version.json` metadata.
library;

import 'package:flutter/services.dart';

import '../../core/settings.dart';
import '../../core/version_info.dart';

/// Contract for loading the bundled offline `version.json` document.
abstract interface class VersionAssetLoader {
  Future<AppVersionInfo> loadBundled();
}

/// Reads `version.json` from a Flutter [AssetBundle] for offline native builds.
class AssetBundleVersionLoader implements VersionAssetLoader {
  AssetBundleVersionLoader({
    AssetBundle? bundle,
    this.assetPath = AppSettings.versionAssetPath,
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String assetPath;

  @override
  Future<AppVersionInfo> loadBundled() async {
    final String raw = await _bundle.loadString(assetPath);
    return AppVersionInfo.parse(raw);
  }
}
