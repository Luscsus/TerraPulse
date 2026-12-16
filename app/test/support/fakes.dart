import 'package:terrapulse_app/core/network/cloud_auth_service.dart';
import 'package:terrapulse_app/core/notifications/local_notifier.dart';
import 'package:terrapulse_app/data/local/plant_profile_box.dart';

/// In-memory [CloudAuthService] standing in for Google Sign-In.
class FakeCloudAuthService implements CloudAuthService {
  FakeCloudAuthService({
    this.email = 'matija@example.com',
    this.displayName = 'Matija Gusel',
  });

  final String email;
  final String? displayName;
  CloudUser? _user;

  /// Next sign-in behaves as if the user closed the account picker.
  bool cancelNextSignIn = false;

  /// Next sign-in fails with a configuration error.
  bool failNextSignIn = false;

  bool requireRecentLogin = false;
  int deleted = 0;

  @override
  CloudUser? get currentUser => _user;

  @override
  Future<CloudUser?> signInWithGoogle() async {
    if (cancelNextSignIn) {
      cancelNextSignIn = false;
      return null;
    }
    if (failNextSignIn) {
      failNextSignIn = false;
      throw const CloudAuthException(
        'Google Sign-In is not set up for this build of the app.',
        code: 'google-clientConfigurationError',
      );
    }
    return _user = CloudUser(
      uid: 'uid_123',
      email: email,
      displayName: displayName,
    );
  }

  @override
  Future<void> signOut() async => _user = null;

  @override
  Future<void> deleteAccount() async {
    if (requireRecentLogin) {
      throw const CloudAuthException(
        'Confirm your Google account to delete it.',
        code: 'requires-recent-login',
      );
    }
    deleted++;
    _user = null;
  }
}

/// Records notifications instead of showing them.
class RecordingNotifier implements LocalNotifier {
  bool permissionGranted = true;
  final List<String> shown = [];
  final Set<int> daily = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async => shown.add(title);

  @override
  Future<void> showDaily({
    required int id,
    required String title,
    required String body,
  }) async => daily.add(id);

  @override
  Future<void> cancel(int id) async => daily.remove(id);
}

PlantProfile testPlant({
  String id = 'usr_1a2b3c4d_s01',
  String name = 'Living Room Monstera',
  double minSoilMoist = 40,
}) => PlantProfile(
  plantEntityId: id,
  customName: name,
  placementZone: 'Living Room',
  speciesPid: 'monstera deliciosa',
  imageUrl: '',
  avatarStyleId: 0,
  minSoilMoist: minSoilMoist,
  maxSoilMoist: 60,
  minTemp: 12,
  maxTemp: 32,
  minEnvHumid: 30,
  maxEnvHumid: 80,
  minLightLux: 1500,
  maxLightLux: 30000,
  minDli: 9,
  maxDli: 25.92,
);
