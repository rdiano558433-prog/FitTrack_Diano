import 'package:cloud_functions/cloud_functions.dart';
import '../core/config.dart';

/// Thin wrapper around callable Cloud Functions. All money, booking-slot and
/// check-in logic runs server-side so it cannot be tampered with.
class Api {
  static final FirebaseFunctions _fn = FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion);

  static Future<Map<String, dynamic>> call(String name, [Map<String, dynamic>? data]) async {
    try {
      final res = await _fn.httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 60))).call(data ?? {});
      return Map<String, dynamic>.from(res.data as Map);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') {
        throw ApiException(
          e.code,
          'The "$name" Firebase function is not deployed in '
          '${AppConfig.functionsRegion}. Deploy the project functions and try again.',
        );
      }
      throw ApiException(e.code, e.message ?? 'Request failed');
    }
  }

  static Future<Map<String, dynamic>> createCheckout({required String type, required String referenceId, required String method, String? promoCode}) =>
      call('createCheckout', {'type': type, 'referenceId': referenceId, 'method': method, 'promoCode': promoCode});
  static Future<Map<String, dynamic>> validatePromo(String code, double subtotal, String type) =>
      call('validatePromo', {'code': code, 'subtotal': subtotal, 'type': type});
  static Future<Map<String, dynamic>> verifyPayment(String paymentId) => call('verifyPayment', {'paymentId': paymentId});
  static Future<Map<String, dynamic>> cancelPayment(String paymentId) => call('cancelPayment', {'paymentId': paymentId});
  static Future<Map<String, dynamic>> bookSession(String scheduleId, {bool joinWaitlist = false}) =>
      call('bookSession', {'scheduleId': scheduleId, 'joinWaitlist': joinWaitlist});
  static Future<Map<String, dynamic>> bookTrainer({required String coachId, required String date, required int hour, required String trainingType, String? notes}) =>
      call('bookTrainer', {'coachId': coachId, 'date': date, 'hour': hour, 'trainingType': trainingType, 'notes': notes});
  static Future<Map<String, dynamic>> cancelBooking(String bookingId, String kind, {String? reason}) =>
      call('cancelBooking', {'bookingId': bookingId, 'kind': kind, 'reason': reason});
  static Future<Map<String, dynamic>> updateSessionStatus(String bookingId, String kind, String status) =>
      call('updateSessionStatus', {'bookingId': bookingId, 'kind': kind, 'status': status});
  static Future<Map<String, dynamic>> cancelSchedule(String scheduleId) => call('cancelSchedule', {'scheduleId': scheduleId});
  static Future<Map<String, dynamic>> checkIn(String qrData) => call('checkIn', {'qrData': qrData});
  static Future<Map<String, dynamic>> createStaffAccount(Map<String, dynamic> data) => call('createStaffAccount', data);
  static Future<Map<String, dynamic>> setUserActive(String uid, bool active) => call('setUserActive', {'uid': uid, 'active': active});
  static Future<Map<String, dynamic>> broadcast(String title, String body) => call('broadcastNotification', {'title': title, 'body': body});
}

class ApiException implements Exception {
  final String code;
  final String message;
  ApiException(this.code, this.message);
  @override
  String toString() => message;
}
