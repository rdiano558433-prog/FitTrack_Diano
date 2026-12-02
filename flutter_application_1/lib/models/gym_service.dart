import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class GymService {
  final String id;
  final String name;
  final String description;
  final String? imageUrl;
  final double defaultPrice;
  final int defaultCapacity;
  final int durationMinutes;
  final bool active;

  GymService({
    required this.id,
    required this.name,
    required this.description,
    this.imageUrl,
    required this.defaultPrice,
    required this.defaultCapacity,
    required this.durationMinutes,
    required this.active,
  });

  factory GymService.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return GymService(
      id: doc.id,
      name: d['name'] ?? '',
      description: d['description'] ?? '',
      imageUrl: d['imageUrl'],
      defaultPrice: toDouble(d['defaultPrice']),
      defaultCapacity: toInt(d['defaultCapacity']),
      durationMinutes: toInt(d['durationMinutes']),
      active: d['active'] ?? true,
    );
  }
}
