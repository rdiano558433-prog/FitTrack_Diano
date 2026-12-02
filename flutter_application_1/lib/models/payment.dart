import 'package:cloud_firestore/cloud_firestore.dart';

import '_util.dart';

class Payment {
  final String id;
  final String userId;
  final String memberName;
  final String type;
  final String referenceId;
  final String description;
  final double subtotal;
  final double discount;
  final double amount;
  final String? promoCode;
  final String method;
  final String? paidMethod;
  final String status;
  final String mode;
  final String? receiptNo;
  final String? checkoutUrl;
  final String? membershipId;
  final DateTime? membershipStart;
  final DateTime? membershipEnd;
  final DateTime? paidAt;
  final DateTime? createdAt;

  Payment({
    required this.id,
    required this.userId,
    required this.memberName,
    required this.type,
    required this.referenceId,
    required this.description,
    required this.subtotal,
    required this.discount,
    required this.amount,
    this.promoCode,
    required this.method,
    this.paidMethod,
    required this.status,
    required this.mode,
    this.receiptNo,
    this.checkoutUrl,
    this.membershipId,
    this.membershipStart,
    this.membershipEnd,
    this.paidAt,
    this.createdAt,
  });

  String get methodLabel =>
      const {
        'card': 'Credit / Debit Card',
        'gcash': 'GCash',
        'paymaya': 'Maya',
        'bank': 'Online Banking',
        'dob': 'Online Banking',
        'qrph': 'QR Ph',
        'temporary_demo': 'Temporary demo (no charge)',
      }[paidMethod ?? method] ??
      (paidMethod ?? method);

  String get typeLabel =>
      const {
        'membership': 'Membership',
        'service_booking': 'Gym Session',
        'personal_training': 'Personal Training',
      }[type] ??
      type;

  factory Payment.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Payment(
      id: doc.id,
      userId: d['userId'] ?? '',
      memberName: d['memberName'] ?? '',
      type: d['type'] ?? '',
      referenceId: d['referenceId'] ?? '',
      description: d['description'] ?? '',
      subtotal: toDouble(d['subtotal']),
      discount: toDouble(d['discount']),
      amount: toDouble(d['amount']),
      promoCode: d['promoCode'],
      method: d['method'] ?? '',
      paidMethod: d['paidMethod'],
      status: d['status'] ?? 'pending',
      mode: d['mode'] ?? 'test',
      receiptNo: d['receiptNo'],
      checkoutUrl: d['checkoutUrl'],
      membershipId: d['membershipId'],
      membershipStart: tsToDate(d['membershipStart']),
      membershipEnd: tsToDate(d['membershipEnd']),
      paidAt: tsToDate(d['paidAt']),
      createdAt: tsToDate(d['createdAt']),
    );
  }
}
