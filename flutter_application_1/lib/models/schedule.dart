import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class Schedule {
  final String id;
  final String serviceId;
  final String serviceName;
  final String? coachId;
  final String coachName;
  final String date;
  final String startTime;
  final String endTime;
  final DateTime? startAt;
  final DateTime? endAt;
  final int durationMinutes;
  final double price;
  final int capacity;
  final int bookedCount;
  final int waitlistCount;
  final String status;

  Schedule({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    this.coachId,
    required this.coachName,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.startAt,
    this.endAt,
    required this.durationMinutes,
    required this.price,
    required this.capacity,
    required this.bookedCount,
    required this.waitlistCount,
    required this.status,
  });

  int get availableSlots => (capacity - bookedCount).clamp(0, capacity);
  bool get isFull => availableSlots <= 0;
  bool get isPast => startAt != null && startAt!.isBefore(DateTime.now());

  factory Schedule.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Schedule(
      id: doc.id,
      serviceId: d['serviceId'] ?? '',
      serviceName: d['serviceName'] ?? '',
      coachId: d['coachId'],
      coachName: d['coachName'] ?? '',
      date: d['date'] ?? '',
      startTime: d['startTime'] ?? '',
      endTime: d['endTime'] ?? '',
      startAt: tsToDate(d['startAt']),
      endAt: tsToDate(d['endAt']),
      durationMinutes: toInt(d['durationMinutes']),
      price: toDouble(d['price']),
      capacity: toInt(d['capacity']),
      bookedCount: toInt(d['bookedCount']),
      waitlistCount: toInt(d['waitlistCount']),
      status: d['status'] ?? 'open',
    );
  }
}
