import 'dart:math';

import '../local/local_user_profile_box.dart';

/// Owns the user's identity.
///
/// The app works without signing in: on first launch a local profile is
/// created in `LocalUserProfileBox`. Optional Firebase Auth sign-in, sync,
/// log out and account deletion build on top of this profile.
class AuthRepository {
  AuthRepository({
    required this._profileBox,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  static const String defaultDisplayName = 'Gardener';

  final LocalUserProfileBox _profileBox;
  final DateTime Function() _clock;
  final Random _random;

  /// The stored local profile, or `null` if [ensureLocalProfile] has not run.
  LocalUserProfile? get currentProfile => _profileBox.read();

  /// Returns the existing local profile or creates the default one.
  Future<LocalUserProfile> ensureLocalProfile() async {
    final existing = _profileBox.read();
    if (existing != null) {
      return existing;
    }
    final profile = LocalUserProfile(
      localUserId: _generateLocalUserId(),
      displayName: defaultDisplayName,
      lastStreakEvaluationDate: _clock(),
    );
    await _profileBox.save(profile);
    return profile;
  }

  /// Changes the name shown in Settings.
  Future<LocalUserProfile> updateDisplayName(String displayName) {
    final trimmed = displayName.trim();
    return _update(
      (p) => p.copyWith(
        displayName: trimmed.isEmpty ? defaultDisplayName : trimmed,
      ),
    );
  }

  /// Enables or disables push notifications.
  Future<LocalUserProfile> setNotificationsEnabled(bool enabled) =>
      _update((p) => p.copyWith(notificationsEnabled: enabled));

  /// Stores the garden streak after it has been evaluated for [evaluatedAt].
  Future<LocalUserProfile> updateGardenStreak({
    required int currentStreak,
    required DateTime evaluatedAt,
  }) {
    return _update(
      (p) => p.copyWith(
        currentGardenStreak: currentStreak,
        longestGardenStreak: max(p.longestGardenStreak, currentStreak),
        lastStreakEvaluationDate: evaluatedAt,
      ),
    );
  }

  /// Links the local profile to a Firebase account after sign-in.
  Future<LocalUserProfile> linkFirebaseAccount(String firebaseUid) =>
      _update((p) => p.copyWith(firebaseUid: firebaseUid));

  /// Marks whether the local profile has been backed up to the cloud.
  Future<LocalUserProfile> setCloudSynced(bool synced) =>
      _update((p) => p.copyWith(isCloudSynced: synced));

  /// Removes the Firebase link but keeps the local profile and garden.
  Future<LocalUserProfile> unlinkFirebaseAccount() =>
      _update((p) => p.copyWith(clearFirebaseUid: true, isCloudSynced: false));

  Future<LocalUserProfile> _update(
    LocalUserProfile Function(LocalUserProfile profile) change,
  ) async {
    final updated = change(await ensureLocalProfile());
    await _profileBox.save(updated);
    return updated;
  }

  String _generateLocalUserId() {
    final hex = List<String>.generate(
      8,
      (_) => _random.nextInt(16).toRadixString(16),
    ).join();
    return 'usr_$hex';
  }
}
