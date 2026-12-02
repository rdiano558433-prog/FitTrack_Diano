import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class Coach {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String specialization;
  final String bio;
  final int experienceYears;
  final double sessionPrice;
  final String? photoUrl;
  final List<String> serviceIds;

  /// weekday (0=Sun..6=Sat as string) -> list of start hours (24h)
  final Map<String, List<int>> availability;
  final bool active;

  Coach({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.specialization,
    required this.bio,
    required this.experienceYears,
    required this.sessionPrice,
    this.photoUrl,
    required this.serviceIds,
    required this.availability,
    required this.active,
  });

  List<int> hoursFor(DateTime day) {
    final key = (day.weekday % 7).toString();
    final list = [...(availability[key] ?? <int>[])]..sort();
    return list;
  }

  factory Coach.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    final raw = (d['availability'] as Map<String, dynamic>?) ?? {};
    return Coach(
      id: doc.id,
      fullName: d['fullName'] ?? '',
      email: d['email'] ?? '',
      phone: d['phone'] ?? '',
      specialization: d['specialization'] ?? '',
      bio: d['bio'] ?? '',
      experienceYears: toInt(d['experienceYears']),
      sessionPrice: toDouble(d['sessionPrice']),
      photoUrl: d['photoUrl'],
      serviceIds: toStringList(d['serviceIds']),
      availability: raw.map((k, v) => MapEntry(k, List<int>.from((v as List).map((e) => (e as num).toInt())))),
      active: d['active'] ?? true,
    );
  }
}
