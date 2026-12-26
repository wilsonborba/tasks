/// Platform bridge for URL launching, path URL strategy, and browser history.
library;

import 'platform_bridge_io.dart'
    if (dart.library.js_interop) 'platform_bridge_web.dart' as impl;

/// Abstraction over platform browser navigation and external URI launching.
abstract interface class PlatformBridge {
  /// Configures clean path-based URLs on web (no-op on native platforms).
  void configureUrlStrategy();

  /// Returns the current browser path + query string on web, or `'/'` on native.
  String currentRoutePath();

  /// Updates the browser address bar without reloading (no-op on native).
  void replaceBrowserPath(String path);

  /// Navigates the current browser tab on web or launches external browser on native.
  Future<bool> navigateExternal(Uri uri, {bool newTab = true});
}

/// Default runtime [PlatformBridge] delegating to web or native OS adapters.
class DefaultPlatformBridge implements PlatformBridge {
  const DefaultPlatformBridge();

  @override
  void configureUrlStrategy() => impl.configureUrlStrategy();

  @override
  String currentRoutePath() => impl.currentRoutePath();

  @override
  void replaceBrowserPath(String path) => impl.replaceBrowserPath(path);

  @override
  Future<bool> navigateExternal(Uri uri, {bool newTab = true}) =>
      impl.navigateExternal(uri, newTab: newTab);
}
