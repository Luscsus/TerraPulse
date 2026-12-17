import 'package:material_ui/material_ui.dart';

import '../../core/network/cloud_auth_service.dart';
import '../../core/notifications/notification_service.dart';
import '../../data/local/local_user_profile_box.dart';
import '../../data/local/notification_preferences_box.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/plant_repository.dart';
import '../../data/repositories/telemetry_repository.dart';
import '../plants/plant_status_presenter.dart';

/// State and actions of the Settings screen (Issue #16): profile statistics,
/// optional Firebase sign-in / sync / log out / delete account, and the
/// notification switches.
class SettingsController extends ChangeNotifier {
  SettingsController({
    required this._authRepository,
    required this._plantRepository,
    required this._telemetryRepository,
    required this._notificationService,
  }) {
    _load();
  }

  final AuthRepository _authRepository;
  final PlantRepository _plantRepository;
  final TelemetryRepository _telemetryRepository;
  final NotificationService _notificationService;

  LocalUserProfile? _profile;
  LocalUserProfile? get profile => _profile;

  int _plantCount = 0;
  int get plantCount => _plantCount;

  /// Average health score of plants with cached telemetry, or `null`.
  int? _vigorAverage;
  int? get vigorAverage => _vigorAverage;

  /// Number of plants currently needing watering or care attention.
  int _alertPlantCount = 0;
  int get alertPlantCount => _alertPlantCount;
  bool get hasPlantAlerts => _alertPlantCount > 0;

  bool get isCloudAuthAvailable => _authRepository.isCloudAuthAvailable;

  /// Signed-in Firebase account (only while it is linked to this profile).
  CloudUser? get cloudUser {
    final user = _authRepository.cloudUser;
    if (user == null || _profile?.firebaseUid != user.uid) {
      return null;
    }
    return user;
  }

  bool get isSignedIn => cloudUser != null;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _error;
  String? get error => _error;

  bool _disposed = false;

  bool isNotificationEnabled(NotificationKind kind) =>
      _notificationService.isEnabled(kind);

  /// Turns a notification kind on or off. Returns `false` when the user
  /// declined the notification permission.
  Future<bool> setNotificationEnabled(
    NotificationKind kind,
    bool enabled,
  ) async {
    final changed = await _notificationService.setEnabled(kind, enabled);
    _load();
    return changed;
  }

  /// Updates the user's local profile nickname (#33).
  Future<bool> updateDisplayName(String displayName) async {
    await _authRepository.updateDisplayName(displayName);
    _load();
    return true;
  }

  /// Signs in with Google and links the account to the local profile.
  /// Returns `false` on errors and when the user closed the account picker.
  Future<bool> signInWithGoogle() async {
    Object? profile;
    final ok = await _run(() async {
      return profile = await _authRepository.signInWithGoogleAndSync();
    });
    return ok && profile != null;
  }

  Future<bool> signOut() => _run(_authRepository.signOut);

  /// Deletes the cloud account and every plant, reading and setting stored on
  /// this device, then starts over with a fresh local profile.
  Future<bool> deleteAccount() => _run(() async {
    final profile = await _authRepository.deleteAccount();
    await _plantRepository.clearGarden();
    await _notificationService.reset();
    return profile;
  });

  void clearError() {
    _error = null;
    _notify();
  }

  Future<bool> _run(Future<Object?> Function() action) async {
    _isBusy = true;
    _error = null;
    _notify();
    try {
      await action();
      return true;
    } on CloudAuthException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      _load();
    }
  }

  void _load() {
    _profile = _authRepository.currentProfile;
    final plants = _plantRepository.getPlants();
    _plantCount = plants.length;
    final cachedStates = _telemetryRepository.getCachedStates();
    final statesById = {for (final s in cachedStates) s.plantEntityId: s};
    _alertPlantCount = plants
        .where((p) => evaluatePlantStatus(p, statesById[p.plantEntityId]).needsAction)
        .length;
    final ids = plants.map((p) => p.plantEntityId).toSet();
    final scores = cachedStates
        .where((s) => ids.contains(s.plantEntityId))
        .map((s) => s.healthScorePercent)
        .toList();
    _vigorAverage = scores.isEmpty
        ? null
        : (scores.reduce((a, b) => a + b) / scores.length).round();
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
