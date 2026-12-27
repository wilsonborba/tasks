/// Entrypoint for the Tasks multi-platform Flutter application.
library;

import 'package:flutter/widgets.dart';

import 'app.dart';
import 'dal/local/platform_bridge.dart';

void main() {
  final Uri initialUri = Uri.base;
  WidgetsFlutterBinding.ensureInitialized();
  const DefaultPlatformBridge().configureUrlStrategy();
  final String path = initialUri.path.isEmpty ? '/' : initialUri.path;
  final String initialRoute =
      initialUri.hasQuery ? '$path?${initialUri.query}' : path;
  final TasksAppContainer container = TasksAppContainer.create();
  runApp(TasksApp(container: container, initialRoute: initialRoute));
}
