import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class Promotion {
  final String code;
  final String description;
  final String discountType; // percent | fixed
  final double discountValue;
  final DateTime? expiresAt;
  final int usageLimit; // 0 = unlimited
  final int usedCount;
  final bool active;
  final String appliesTo; // all | membership | service_booking | personal_training

  Promotion({
    required this.code,
    required this.description,
    required this.discountType,
    required this.discountValue,
    this.expiresAt,
    required this.usageLimit,
    required this.usedCount,
    required this.active,
    required this.appliesTo,
  });

  bool get isExpired => expiresAt != null && expiresAt!.isBefore(DateTime.now());

  factory Promotion.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Promotion(
      code: doc.id,
      description: d['description'] ?? '',
      discountType: d['discountType'] ?? 'percent',
      discountValue: toDouble(d['discountValue']),
      expiresAt: tsToDate(d['expiresAt']),
      usageLimit: toInt(d['usageLimit']),
      usedCount: toInt(d['usedCount']),
      active: d['active'] ?? true,
      appliesTo: d['appliesTo'] ?? 'all',
    );
  }
}
