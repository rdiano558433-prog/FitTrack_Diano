import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class Attendance {
  final String id;
  final String userId;
  final String memberId;
  final String memberName;
  final String? membershipPlan;
  final String date;
  final DateTime? checkInAt;
  final String recordedByName;

  Attendance({
    required this.id,
    required this.userId,
    required this.memberId,
    required this.memberName,
    this.membershipPlan,
    required this.date,
    this.checkInAt,
    required this.recordedByName,
  });

  factory Attendance.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Attendance(
      id: doc.id,
      userId: d['userId'] ?? '',
      memberId: d['memberId'] ?? '',
      memberName: d['memberName'] ?? '',
      membershipPlan: d['membershipPlan'],
      date: d['date'] ?? '',
      checkInAt: tsToDate(d['checkInAt']),
      recordedByName: d['recordedByName'] ?? '',
    );
  }
}
