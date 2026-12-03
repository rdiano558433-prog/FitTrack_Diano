import 'package:firebase_auth/firebase_auth.dart';
import 'db.dart';

/// Handles Firebase Authentication (email & password) and member registration.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Stream<User?> authChanges() => _auth.authStateChanges();
  static User? get currentUser => _auth.currentUser;

  static Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Creates a Firebase Auth account and the matching `users` profile
  /// document with the `member` role.
  static Future<void> registerMember({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    await cred.user!.updateDisplayName(fullName.trim());
    await Db.users.doc(uid).set({
      'uid': uid,
      'fullName': fullName.trim(),
      'email': cred.user!.email,
      'phone': phone.trim(),
      'role': 'member',
      'active': true,
      'photoUrl': null,
      'memberId': 'FT-${uid.substring(0, 8).toUpperCase()}',
      'membershipStatus': 'none',
      'fcmTokens': [],
      'createdAt': Db.now,
      'updatedAt': Db.now,
    });
  }

  static Future<void> sendReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  static Future<void> signOut() => _auth.signOut();

  static String friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Invalid email address.';
        case 'user-disabled':
          return 'This account has been deactivated. Please contact the gym.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password.';
        case 'email-already-in-use':
          return 'An account already exists for this email.';
        case 'weak-password':
          return 'Password must be at least 8 characters.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
      }
      return e.message ?? 'Authentication failed.';
    }
    return e.toString();
  }
}
