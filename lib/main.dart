/// Entrypoint for the Tasks multi-platform Flutter application.
library;

import 'package:flutter/widgets.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final TasksAppContainer container = TasksAppContainer.create();
  runApp(TasksApp(container: container));
}
