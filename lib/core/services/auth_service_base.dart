import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// A minimal interface used throughout the app for anything that needs to
/// interact with authentication.  Both the legacy `FirebaseAuthService` and
/// the new `EnhancedAuthService` implement this, allowing other providers
/// (notably `FirebaseProvider`) to remain agnostic to the concrete
/// implementation.

abstract class AuthServiceBase extends ChangeNotifier {
  /// The currently signed in Firebase user, or `null` if nobody is logged in.
  User? get user;

  /// Whether an operation is in progress.
  bool get isLoading;

  /// Convenience getter - true when [user] is non-null.
  bool get isAuthenticated;

  /// Sign the current user out of all auth providers.
  Future<void> signOut();

  /// Sign in with email/password. Throws on error.
  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  /// Create an account with email/password (optionally set a display name).
  Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  });

  /// Sign in anonymously (guest). Returns the created `UserCredential`.
  Future<UserCredential?> signInAnonymously();

  /// Send a password reset email.
  Future<void> resetPassword(String email);
}
