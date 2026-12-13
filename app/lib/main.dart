import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';
import 'core/network/cloud_auth_service.dart';
import 'data/local/hive_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveStorage.init();

  final cloudAuth = await FirebaseCloudAuthService.initialize();
  final dependencies = AppDependencies.live(cloudAuth: cloudAuth);
  await dependencies.authRepository.ensureLocalProfile();
  await dependencies.notificationService.start();

  runApp(TerraPulseApp(dependencies: dependencies));
}
