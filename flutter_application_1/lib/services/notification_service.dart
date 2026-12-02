import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'db.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Registers the device for FCM push and keeps the token on the user doc.
/// Cloud Functions deliver a push for every document in `notifications`.
class NotificationService {
  static final _fm = FirebaseMessaging.instance;

  static Future<void> init(
    String uid,
    void Function(RemoteMessage) onForeground,
  ) async {
    try {
      await _fm.requestPermission();
      final token = await _fm.getToken();
      if (token != null) {
        await Db.users.doc(uid).update({
          'fcmTokens': FieldValue.arrayUnion([token]),
          'updatedAt': Db.now,
        });
      }
      _fm.onTokenRefresh.listen(
        (t) => Db.users.doc(uid).update({
          'fcmTokens': FieldValue.arrayUnion([t]),
        }),
      );
      FirebaseMessaging.onMessage.listen(onForeground);
    } catch (_) {
      // Push is optional; in-app notifications still work from Firestore.
    }
  }

  static Future<void> removeToken(String uid) async {
    try {
      final token = await _fm.getToken();
      if (token != null)
        await Db.users.doc(uid).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
    } catch (_) {}
  }

  static Stream<int> unreadCount(String uid) => Db.notifications
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.where((d) => d.data()['read'] == false).length);
}
