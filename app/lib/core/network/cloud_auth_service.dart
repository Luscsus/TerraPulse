import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../constants/firebase_constants.dart';

/// Signed-in Firebase account.
class CloudUser {
  const CloudUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

/// Error from the cloud account service with a message for the user.
class CloudAuthException implements Exception {
  const CloudAuthException(this.message, {this.code});

  final String message;

  /// Firebase error code, e.g. `wrong-password` or `requires-recent-login`.
  final String? code;

  bool get requiresRecentLogin => code == 'requires-recent-login';

  @override
  String toString() => 'CloudAuthException($code): $message';
}

/// Optional cloud account (sign in, sync, log out, delete account).
///
/// Implemented by [FirebaseCloudAuthService]; tests use in-memory fakes.
abstract interface class CloudAuthService {
  CloudUser? get currentUser;

  Future<CloudUser> signIn({required String email, required String password});

  Future<CloudUser> register({required String email, required String password});

  Future<void> signOut();

  /// Deletes the signed-in Firebase account.
  Future<void> deleteAccount();
}

/// [CloudAuthService] backed by Firebase Authentication (email/password).
class FirebaseCloudAuthService implements CloudAuthService {
  FirebaseCloudAuthService(this._auth);

  final FirebaseAuth _auth;

  /// Initializes Firebase with [FirebaseConstants]. Returns `null` when
  /// Firebase cannot start (e.g. no Google Play services), so the app keeps
  /// working with the local Hive profile only.
  static Future<FirebaseCloudAuthService?> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: FirebaseConstants.apiKey,
            appId: FirebaseConstants.appId,
            messagingSenderId: FirebaseConstants.messagingSenderId,
            projectId: FirebaseConstants.projectId,
            storageBucket: FirebaseConstants.storageBucket,
          ),
        );
      }
      return FirebaseCloudAuthService(FirebaseAuth.instance);
    } on Exception {
      return null;
    }
  }

  @override
  CloudUser? get currentUser => _toCloudUser(_auth.currentUser);

  @override
  Future<CloudUser> signIn({required String email, required String password}) =>
      _run(() async {
        final credential = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        return _toCloudUser(credential.user)!;
      });

  @override
  Future<CloudUser> register({
    required String email,
    required String password,
  }) => _run(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toCloudUser(credential.user)!;
  });

  @override
  Future<void> signOut() => _run(_auth.signOut);

  @override
  Future<void> deleteAccount() => _run(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const CloudAuthException('You are not signed in.');
    }
    await user.delete();
  });

  static CloudUser? _toCloudUser(User? user) =>
      user == null ? null : CloudUser(uid: user.uid, email: user.email);

  static Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw CloudAuthException(_messageFor(e), code: e.code);
    }
  }

  static String _messageFor(FirebaseAuthException e) => switch (e.code) {
    'invalid-email' => 'That email address is not valid.',
    'user-disabled' => 'This account has been disabled.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Wrong email or password.',
    'email-already-in-use' => 'An account with this email already exists.',
    'weak-password' => 'Use a password with at least 6 characters.',
    'network-request-failed' => 'No internet connection.',
    'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
    'requires-recent-login' =>
      'For security, sign in again before deleting your account.',
    _ => e.message ?? 'Firebase sign-in failed.',
  };
}
