import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Currently logged-in user
  User? get currentUser => _auth.currentUser;

  // Monitor login and logout status
  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  // Create new account
  Future<User> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final UserCredential credential =
        await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user!;

    await user.updateDisplayName(fullName.trim());

    return user;
  }

  // Login
  Future<User> login({
    required String email,
    required String password,
  }) async {
    final UserCredential credential =
        await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    return credential.user!;
  }

  // Send verification email
  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in first.');
    }

    if (!user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Check email verification
  Future<bool> checkEmailVerification() async {
    await _auth.currentUser?.reload();

    return _auth.currentUser?.emailVerified ?? false;
  }

  // Forgot password
  Future<void> resetPassword({
    required String email,
  }) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // Logout
  Future<void> logout() async {
    await _auth.signOut();
  }
}