import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Initializes the native Firebase app configured by google-services.json.
/// The app can still run in local-only mode when Firebase has not been configured.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      await Firebase.initializeApp();
      _initialized = true;
      return true;
    } on FirebaseException catch (error, stackTrace) {
      debugPrint('Firebase initialization failed: ${error.code}: ${error.message}');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    } catch (error, stackTrace) {
      debugPrint('Firebase is not configured: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }
}
