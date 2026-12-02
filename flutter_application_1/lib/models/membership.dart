import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class Membership {
  final String id;
  final String membershipCode;
  final String userId;
  final String memberName;
  final String planName;
  final DateTime? startDate;
  final DateTime? endDate;
  final double amount;
  final String status;
  final String? paymentId;

  Membership({
    required this.id,
    required this.membershipCode,
    required this.userId,
    required this.memberName,
    required this.planName,
    this.startDate,
    this.endDate,
    required this.amount,
    required this.status,
    this.paymentId,
  });

  String get effectiveStatus =>
      status == 'active' && endDate != null && endDate!.isBefore(DateTime.now()) ? 'expired' : status;

  factory Membership.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Membership(
      id: doc.id,
      membershipCode: d['membershipCode'] ?? doc.id,
      userId: d['userId'] ?? '',
      memberName: d['memberName'] ?? '',
      planName: d['planName'] ?? '',
      startDate: tsToDate(d['startDate']),
      endDate: tsToDate(d['endDate']),
      amount: toDouble(d['amount']),
      status: d['status'] ?? 'active',
      paymentId: d['paymentId'],
    );
  }
}
