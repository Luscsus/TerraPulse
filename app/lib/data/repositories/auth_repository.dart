import 'dart:math';

import '../../core/network/cloud_auth_service.dart';
import '../local/local_user_profile_box.dart';

/// Owns the user's identity.
///
/// The app works without signing in: on first launch a local profile is
/// created in `LocalUserProfileBox`. Optional Firebase Auth sign-in, sync,
/// log out and account deletion build on top of this profile.
class AuthRepository {
  AuthRepository({
    required this._profileBox,
    this._cloudAuth,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  static const String defaultDisplayName = 'Gardener';

  final LocalUserProfileBox _profileBox;
  final CloudAuthService? _cloudAuth;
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

  /// Whether Firebase Auth is available on this device.
  bool get isCloudAuthAvailable => _cloudAuth != null;

  /// The signed-in Firebase account, if any.
  CloudUser? get cloudUser => _cloudAuth?.currentUser;

  /// Signs in with Firebase (or creates the account when [createAccount]) and
  /// links it to the local profile, which is then marked as synced.
  Future<LocalUserProfile> signInAndSync({
    required String email,
    required String password,
    bool createAccount = false,
  }) async {
    final cloudAuth = _requireCloudAuth();
    final user = createAccount
        ? await cloudAuth.register(email: email, password: password)
        : await cloudAuth.signIn(email: email, password: password);
    return _update((p) {
      final emailName = user.email?.split('@').first ?? '';
      final keepName = p.displayName != defaultDisplayName || emailName.isEmpty;
      return p.copyWith(
        firebaseUid: user.uid,
        isCloudSynced: true,
        displayName: keepName ? p.displayName : emailName,
      );
    });
  }

  /// Signs out of Firebase. The local profile and garden stay on the device.
  Future<LocalUserProfile> signOut() async {
    await _cloudAuth?.signOut();
    return unlinkFirebaseAccount();
  }

  /// Deletes the Firebase account (when signed in) and replaces the local
  /// profile with a fresh one. Plants and telemetry are cleared separately by
  /// the caller.
  Future<LocalUserProfile> deleteAccount() async {
    if (_cloudAuth?.currentUser != null) {
      await _cloudAuth!.deleteAccount();
    }
    await _profileBox.clear();
    return ensureLocalProfile();
  }

  CloudAuthService _requireCloudAuth() {
    final cloudAuth = _cloudAuth;
    if (cloudAuth == null) {
      throw const CloudAuthException(
        'Cloud sync is not available on this device.',
      );
    }
    return cloudAuth;
  }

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
