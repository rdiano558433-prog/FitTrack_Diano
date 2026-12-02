import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config.dart';
import 'db.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  static Future<void>? _googleSignInInitialization;

  static Stream<User?> authChanges() => _auth.authStateChanges();
  static User? get currentUser => _auth.currentUser;

  static Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signInWithGoogle() async {
    late final UserCredential credential;
    if (kIsWeb) {
      credential = await _auth.signInWithPopup(GoogleAuthProvider());
    } else {
      _googleSignInInitialization ??= _googleSignIn.initialize(
        serverClientId: AppConfig.googleServerClientId.isEmpty
            ? null
            : AppConfig.googleServerClientId,
      );
      await _googleSignInInitialization;
      final googleUser = await _googleSignIn.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw StateError(
          'Google did not return an ID token. Check the Firebase Google '
          'provider and Android OAuth configuration.',
        );
      }
      credential = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    }

    final user = credential.user;
    if (user == null) throw StateError('Google sign-in returned no user.');
    await _ensureMemberProfile(user);
  }

  static Future<void> sendPhoneVerification({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(FirebaseAuthException error) onVerificationFailed,
    required Future<void> Function(PhoneAuthCredential credential)
    onVerificationCompleted,
    int? forceResendingToken,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  static Future<void> signInWithPhoneCode({
    required String verificationId,
    required String smsCode,
  }) {
    return signInWithPhoneCredential(
      PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      ),
    );
  }

  static Future<void> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) async {
    final credentialResult = await _auth.signInWithCredential(credential);
    final user = credentialResult.user;
    if (user == null) throw StateError('Phone sign-in returned no user.');
    await _ensureMemberProfile(user);
  }

  static Future<void> _ensureMemberProfile(User user) async {
    final userRef = Db.users.doc(user.uid);
    await Db.fs.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      if (snapshot.exists) return;

      final displayName = user.displayName?.trim();
      final email = user.email ?? '';
      final name = displayName != null && displayName.isNotEmpty
          ? displayName
          : email.isNotEmpty
          ? email.split('@').first
          : 'FitTrack Member';
      transaction.set(userRef, {
        'uid': user.uid,
        'fullName': name,
        'email': email,
        'phone': user.phoneNumber ?? '',
        'role': 'member',
        'active': true,
        'photoUrl': user.photoURL,
        'memberId': 'FT-${user.uid.substring(0, 8).toUpperCase()}',
        'membershipStatus': 'none',
        'fcmTokens': [],
        'createdAt': Db.now,
        'updatedAt': Db.now,
      });
    });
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
    if (e is GoogleSignInException) {
      switch (e.code) {
        case GoogleSignInExceptionCode.clientConfigurationError:
          return 'Google sign-in is not configured for this Android app. '
              'Enable Google in Firebase Authentication and add the Web OAuth '
              'client ID to google-services.json or GOOGLE_SERVER_CLIENT_ID.';
        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'Enable the Google provider in Firebase Authentication.';
        default:
          return e.description ?? 'Google sign-in failed.';
      }
    }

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
          return 'Password must be at least 6 characters.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'invalid-phone-number':
          return 'Enter a valid phone number in international format, such as +639XXXXXXXXX.';
        case 'invalid-verification-code':
          return 'The SMS code is incorrect. Check it and try again.';
        case 'session-expired':
          return 'That SMS code has expired. Request a new code.';
      }
      return e.message ?? 'Authentication failed.';
    }
    return e.toString();
  }
}
