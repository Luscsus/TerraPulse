import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/local/hive_storage.dart';
import '../notifications/local_notifier.dart';
import '../notifications/notification_service.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/plant_repository.dart';
import '../../data/repositories/telemetry_repository.dart';
import '../network/cloud_auth_service.dart';
import '../network/open_plantbook_client.dart';
import '../network/sensor_provisioning_client.dart';
import '../network/terrapulse_api_client.dart';

/// Application-wide service and repository container.
///
/// Created once at startup via [AppDependencies.live] and provided to the
/// widget tree through [AppScope]. Tests can construct custom instances with
/// mocked or in-memory repositories.
class AppDependencies {
  const AppDependencies({
    required this.apiClient,
    required this.openPlantbookClient,
    required this.authRepository,
    required this.plantRepository,
    required this.telemetryRepository,
    required this.sensorProvisioningClient,
    required this.notificationService,
  });

  /// Builds live dependencies backed by opened [HiveStorage] boxes and HTTP
  /// clients configured from `--dart-define` / [ApiConstants]. [cloudAuth] is
  /// `null` when Firebase is unavailable.
  factory AppDependencies.live({CloudAuthService? cloudAuth}) {
    final apiClient = TerraPulseApiClient();
    final openPlantbookClient = OpenPlantbookClient();
    final authRepository = AuthRepository(
      profileBox: HiveStorage.localUserProfileBox,
      cloudAuth: cloudAuth,
    );
    final plantRepository = PlantRepository(
      plantBox: HiveStorage.plantProfileBox,
      stateBox: HiveStorage.cachedPlantStateBox,
      openPlantbookClient: openPlantbookClient,
    );

    return AppDependencies(
      apiClient: apiClient,
      openPlantbookClient: openPlantbookClient,
      authRepository: authRepository,
      plantRepository: plantRepository,
      telemetryRepository: TelemetryRepository(
        apiClient: apiClient,
        stateBox: HiveStorage.cachedPlantStateBox,
      ),
      sensorProvisioningClient: SensorProvisioningClient(),
      notificationService: NotificationService(
        preferences: HiveStorage.notificationPreferencesBox,
        authRepository: authRepository,
        plantRepository: plantRepository,
        stateBox: HiveStorage.cachedPlantStateBox,
        notifier: FlutterLocalNotifier(),
      ),
    );
  }

  final TerraPulseApiClient apiClient;
  final OpenPlantbookClient openPlantbookClient;
  final AuthRepository authRepository;
  final PlantRepository plantRepository;
  final TelemetryRepository telemetryRepository;
  final SensorProvisioningClient sensorProvisioningClient;
  final NotificationService notificationService;

  void dispose() {
    apiClient.close();
    openPlantbookClient.close();
    sensorProvisioningClient.close();
    unawaited(notificationService.dispose());
  }
}

/// Exposes optional [AppDependencies] down the widget tree.
class AppScope extends InheritedWidget {
  const AppScope({required this.dependencies, required super.child, super.key});

  final AppDependencies? dependencies;

  static AppDependencies? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppScope>()?.dependencies;
  }

  static AppDependencies of(BuildContext context) {
    final deps = maybeOf(context);
    assert(deps != null, 'No AppDependencies found in AppScope.');
    return deps!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      dependencies != oldWidget.dependencies;
}
