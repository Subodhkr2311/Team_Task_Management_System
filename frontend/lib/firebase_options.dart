import 'package:firebase_core/firebase_core.dart';

/// Firebase configuration sourced from compile-time --dart-define values.
///
/// Pass them at build time, e.g.:
///   flutter build web \
///     --dart-define=FIREBASE_API_KEY=... \
///     --dart-define=FIREBASE_AUTH_DOMAIN=... \
///     --dart-define=FIREBASE_PROJECT_ID=... \
///     --dart-define=FIREBASE_APP_ID=... \
///     --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
///     --dart-define=FIREBASE_STORAGE_BUCKET=... \
///     --dart-define=FIREBASE_MEASUREMENT_ID=... \
///     --dart-define=API_BASE_URL=https://your-backend.up.railway.app
class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: String.fromEnvironment('FIREBASE_APP_ID'),
    messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
    authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
    storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
    measurementId: String.fromEnvironment('FIREBASE_MEASUREMENT_ID'),
  );

  static FirebaseOptions get currentPlatform => web;
}
