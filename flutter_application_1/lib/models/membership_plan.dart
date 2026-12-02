import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class MembershipPlan {
  final String id;
  final String name;
  final double price;
  final int durationDays;
  final String description;
  final List<String> benefits;
  final bool active;
  final int sortOrder;

  MembershipPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.durationDays,
    required this.description,
    required this.benefits,
    required this.active,
    required this.sortOrder,
  });

  String get durationLabel {
    if (durationDays == 1) return '1 day';
    if (durationDays % 365 == 0) return '${durationDays ~/ 365} year${durationDays >= 730 ? 's' : ''}';
    if (durationDays % 30 == 0) return '${durationDays ~/ 30} month${durationDays >= 60 ? 's' : ''}';
    return '$durationDays days';
  }

  factory MembershipPlan.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return MembershipPlan(
      id: doc.id,
      name: d['name'] ?? '',
      price: toDouble(d['price']),
      durationDays: toInt(d['durationDays']),
      description: d['description'] ?? '',
      benefits: toStringList(d['benefits']),
      active: d['active'] ?? true,
      sortOrder: toInt(d['sortOrder']),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'price': price,
        'durationDays': durationDays,
        'description': description,
        'benefits': benefits,
        'active': active,
        'sortOrder': sortOrder,
      };
}
