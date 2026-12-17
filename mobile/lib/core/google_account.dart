import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'cloud.dart';
import 'drive_backup.dart';

/// Optional Google account. One sign-in identifies the owner for cloud copy, backup and restore.
/// Nothing requires it: the app works fully without signing in.
class GoogleAccount {
  GoogleAccount._();

  /// True when this build has Firebase running, so a Google account can be used.
  static bool get available => cloudReady;

  static User? get currentUser => available ? FirebaseAuth.instance.currentUser : null;

  static Stream<User?> get changes =>
      available ? FirebaseAuth.instance.authStateChanges() : const Stream<User?>.empty();

  /// Opens Google's sign-in. Returns the signed-in user, or null when the owner cancelled.
  /// Throws only for real failures, so the screen can show a message.
  static Future<User?> signIn() async {
    if (!available) throw StateError('Cloud is not set up in this build.');
    if (kIsWeb) {
      final result = await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
      return result.user;
    }
    try {
      await DriveBackup.ensureInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await FirebaseAuth.instance.signInWithCredential(credential);
      return result.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  static Future<void> signOut() async {
    if (!available) return;
    await FirebaseAuth.instance.signOut();
    if (!kIsWeb) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // The Firebase sign-out already happened; a failed Google sign-out is not an error for the owner.
      }
    }
  }
}
