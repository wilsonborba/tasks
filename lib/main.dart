/// Entrypoint for the Tasks multi-platform Flutter application.
library;

import 'package:flutter/widgets.dart';

import 'app.dart';
import 'dal/local/platform_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const DefaultPlatformBridge().configureUrlStrategy();
  final TasksAppContainer container = TasksAppContainer.create();
  runApp(TasksApp(container: container));
}
