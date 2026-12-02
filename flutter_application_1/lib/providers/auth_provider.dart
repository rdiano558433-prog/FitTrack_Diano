import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/db.dart';
import '../services/notification_service.dart';

enum AuthStatus { loading, signedOut, signedIn, missingProfile }

/// Holds the signed-in Firebase user and their live `users/{uid}` profile,
/// which carries the role used for role-based navigation.
class AuthProvider extends ChangeNotifier {
  AuthStatus status = AuthStatus.loading;
  AppUser? user;
  StreamSubscription<User?>? _authSub;
  StreamSubscription? _profileSub;
  void Function(String title, String body)? onPush;

  AuthProvider() {
    _authSub = AuthService.authChanges().listen(_onAuth);
  }

  void _onAuth(User? fbUser) {
    _profileSub?.cancel();
    if (fbUser == null) {
      user = null;
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    status = AuthStatus.loading;
    notifyListeners();
    bool pushInit = false;
    _profileSub = Db.users.doc(fbUser.uid).snapshots().listen((snap) {
      if (!snap.exists) {
        status = AuthStatus.missingProfile;
        user = null;
      } else {
        user = AppUser.fromDoc(snap);
        status = AuthStatus.signedIn;
        if (!user!.active) {
          AuthService.signOut();
          return;
        }
        if (!pushInit) {
          pushInit = true;
          NotificationService.init(fbUser.uid, (m) {
            final n = m.notification;
            if (n != null) onPush?.call(n.title ?? '', n.body ?? '');
          });
        }
      }
      notifyListeners();
    }, onError: (_) {
      status = AuthStatus.missingProfile;
      notifyListeners();
    });
  }

  Future<void> signOut() async {
    if (user != null) await NotificationService.removeToken(user!.uid);
    await AuthService.signOut();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
