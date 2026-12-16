/// Firebase project `terrapulse-feri` (Android app
/// `com.terrapulse.terrapulse_app`), used for optional Firebase Auth with
/// Google Sign-In.
///
/// These are public client identifiers, not secrets: Firebase ships them in
/// every APK and protects the project with Auth and server-side rules. Each
/// value can be overridden with `--dart-define`, e.g. to point a build at a
/// different Firebase project.
abstract final class FirebaseConstants {
  static const String apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyD98yCEWaCP2jQizZMA78lqcD1ik6aF0dw',
  );

  static const String appId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '1:932071258008:android:c7bca16d5a77546f7cdded',
  );

  static const String messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '932071258008',
  );

  static const String projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'terrapulse-feri',
  );

  /// Web OAuth client of the project, required by Google Sign-In on Android
  /// as `serverClientId` so Firebase can verify the Google ID token (#36).
  static const String googleWebClientId = String.fromEnvironment(
    'FIREBASE_GOOGLE_WEB_CLIENT_ID',
    defaultValue: '932071258008-v7ucametuq4obsfre4uqa1hhod44mofb.apps.googleusercontent.com',
  );

  static const String storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'terrapulse-feri.firebasestorage.app',
  );
}
