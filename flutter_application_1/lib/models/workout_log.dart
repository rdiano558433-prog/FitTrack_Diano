import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

class WorkoutLog {
  final String? id;
  final String userId;
  final String workoutName;
  final DateTime date;
  final String exercises;
  final int durationMinutes;
  final String notes;
  final double? weightKg;
  final double? bodyFatPct;
  final double? waistCm;

  WorkoutLog({
    this.id,
    required this.userId,
    required this.workoutName,
    required this.date,
    required this.exercises,
    required this.durationMinutes,
    required this.notes,
    this.weightKg,
    this.bodyFatPct,
    this.waistCm,
  });

  factory WorkoutLog.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    double? opt(dynamic v) => v == null ? null : (v as num).toDouble();
    return WorkoutLog(
      id: doc.id,
      userId: d['userId'] ?? '',
      workoutName: d['workoutName'] ?? '',
      date: tsToDate(d['date']) ?? DateTime.now(),
      exercises: d['exercises'] ?? '',
      durationMinutes: toInt(d['durationMinutes']),
      notes: d['notes'] ?? '',
      weightKg: opt(d['weightKg']),
      bodyFatPct: opt(d['bodyFatPct']),
      waistCm: opt(d['waistCm']),
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'workoutName': workoutName,
        'date': Timestamp.fromDate(date),
        'exercises': exercises,
        'durationMinutes': durationMinutes,
        'notes': notes,
        'weightKg': weightKg,
        'bodyFatPct': bodyFatPct,
        'waistCm': waistCm,
      };
}
