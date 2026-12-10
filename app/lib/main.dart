import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';
import 'data/local/hive_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveStorage.init();

  final dependencies = AppDependencies.live();
  await dependencies.authRepository.ensureLocalProfile();

  runApp(TerraPulseApp(dependencies: dependencies));
}
