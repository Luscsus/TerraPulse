import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../constants/firebase_constants.dart';

/// Signed-in Firebase account.
class CloudUser {
  const CloudUser({required this.uid, this.email, this.displayName});

  final String uid;
  final String? email;

  /// Name of the Google account, if it has one.
  final String? displayName;
}

/// Error from the cloud account service with a message for the user.
class CloudAuthException implements Exception {
  const CloudAuthException(this.message, {this.code});

  final String message;

  /// Firebase or Google Sign-In error code, e.g. `requires-recent-login`.
  final String? code;

  bool get requiresRecentLogin => code == 'requires-recent-login';

  @override
  String toString() => 'CloudAuthException($code): $message';
}

/// Optional cloud account (Google sign in, sync, log out, delete account).
///
/// Implemented by [FirebaseCloudAuthService]; tests use in-memory fakes.
abstract interface class CloudAuthService {
  CloudUser? get currentUser;

  /// Shows the Google account picker and signs in to Firebase with the chosen
  /// account. Returns `null` when the user closes the picker.
  Future<CloudUser?> signInWithGoogle();

  Future<void> signOut();

  /// Deletes the signed-in Firebase account, asking the user to confirm their
  /// Google account again when Firebase requires a recent sign-in.
  Future<void> deleteAccount();
}

/// [CloudAuthService] backed by Firebase Authentication with Google Sign-In
/// (Issue #36).
class FirebaseCloudAuthService implements CloudAuthService {
  FirebaseCloudAuthService(this._auth, this._google);

  final FirebaseAuth _auth;
  final GoogleSignIn _google;

  /// Initializes Firebase with [FirebaseConstants] and Google Sign-In with the
  /// project's web client. Returns `null` when Firebase cannot start (e.g. no
  /// Google Play services), so the app keeps working with the local Hive
  /// profile only.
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
      await GoogleSignIn.instance.initialize(
        serverClientId: FirebaseConstants.googleWebClientId,
      );
      return FirebaseCloudAuthService(
        FirebaseAuth.instance,
        GoogleSignIn.instance,
      );
    } on Exception {
      return null;
    }
  }

  @override
  CloudUser? get currentUser => _toCloudUser(_auth.currentUser);

  @override
  Future<CloudUser?> signInWithGoogle() => _run(() async {
    final credential = await _googleCredential();
    if (credential == null) {
      return null;
    }
    final result = await _auth.signInWithCredential(credential);
    return _toCloudUser(result.user);
  });

  @override
  Future<void> signOut() => _run(() async {
    await _google.signOut();
    await _auth.signOut();
  });

  @override
  Future<void> deleteAccount() => _run(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const CloudAuthException('You are not signed in.');
    }
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') {
        rethrow;
      }
      final credential = await _googleCredential();
      if (credential == null) {
        throw const CloudAuthException(
          'Confirm your Google account to delete it.',
          code: 'requires-recent-login',
        );
      }
      await user.reauthenticateWithCredential(credential);
      await user.delete();
    }
    await _google.disconnect();
  });

  /// Runs the Google account picker. `null` when the user closed it.
  Future<AuthCredential?> _googleCredential() async {
    try {
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const CloudAuthException(
          'Google did not return a sign-in token.',
        );
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw CloudAuthException(
        e.code == GoogleSignInExceptionCode.clientConfigurationError
            ? 'Google Sign-In is not set up for this build of the app.'
            : 'Google Sign-In failed. Try again.',
        code: 'google-${e.code.name}',
      );
    }
  }

  static CloudUser? _toCloudUser(User? user) => user == null
      ? null
      : CloudUser(
          uid: user.uid,
          email: user.email,
          displayName: user.displayName,
        );

  static Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw CloudAuthException(_messageFor(e), code: e.code);
    }
  }

  static String _messageFor(FirebaseAuthException e) => switch (e.code) {
    'user-disabled' => 'This account has been disabled.',
    'account-exists-with-different-credential' =>
      'This email is already registered with another sign-in method.',
    'invalid-credential' => 'Google sign-in expired. Try again.',
    'network-request-failed' => 'No internet connection.',
    'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
    'requires-recent-login' =>
      'For security, confirm your Google account before deleting it.',
    _ => e.message ?? 'Firebase sign-in failed.',
  };
}
