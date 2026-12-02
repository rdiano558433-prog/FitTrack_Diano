import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

/// Covers both gym-session bookings (`bookings`) and personal-training
/// bookings (`personal_training_bookings`).
class Booking {
  final String id;
  final bool isPersonalTraining;
  final String userId;
  final String memberName;
  final String? memberId;
  final String title;
  final String? scheduleId;
  final String? coachId;
  final String coachName;
  final String date;
  final String startTime;
  final String endTime;
  final DateTime? startAt;
  final DateTime? endAt;
  final double price;
  final String status;
  final String? paymentId;
  final DateTime? holdExpiresAt;
  final String? trainingType;
  final String? notes;
  final String? refundStatus;
  final DateTime? createdAt;

  Booking({
    required this.id,
    required this.isPersonalTraining,
    required this.userId,
    required this.memberName,
    this.memberId,
    required this.title,
    this.scheduleId,
    this.coachId,
    required this.coachName,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.startAt,
    this.endAt,
    required this.price,
    required this.status,
    this.paymentId,
    this.holdExpiresAt,
    this.trainingType,
    this.notes,
    this.refundStatus,
    this.createdAt,
  });

  String get kind => isPersonalTraining ? 'pt' : 'session';
  String get paymentType => isPersonalTraining ? 'personal_training' : 'service_booking';
  bool get isUpcoming => startAt != null && startAt!.isAfter(DateTime.now()) &&
      ['confirmed', 'pending_payment', 'waitlisted'].contains(status);
  bool get canCancel => ['confirmed', 'pending_payment', 'waitlisted'].contains(status) &&
      startAt != null && startAt!.isAfter(DateTime.now());

  factory Booking.fromDoc(DocumentSnapshot doc, {required bool pt}) {
    final d = doc.data() as Map<String, dynamic>;
    return Booking(
      id: doc.id,
      isPersonalTraining: pt,
      userId: d['userId'] ?? '',
      memberName: d['memberName'] ?? '',
      memberId: d['memberId'],
      title: pt ? 'Personal Training • ${d['trainingType'] ?? ''}' : (d['serviceName'] ?? ''),
      scheduleId: d['scheduleId'],
      coachId: d['coachId'],
      coachName: d['coachName'] ?? '',
      date: d['date'] ?? '',
      startTime: d['startTime'] ?? '',
      endTime: d['endTime'] ?? '',
      startAt: tsToDate(d['startAt']),
      endAt: tsToDate(d['endAt']),
      price: toDouble(d['price']),
      status: d['status'] ?? '',
      paymentId: d['paymentId'],
      holdExpiresAt: tsToDate(d['holdExpiresAt']),
      trainingType: d['trainingType'],
      notes: d['notes'],
      refundStatus: d['refundStatus'],
      createdAt: tsToDate(d['createdAt']),
    );
  }
}
