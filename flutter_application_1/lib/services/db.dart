import 'package:cloud_firestore/cloud_firestore.dart';

/// Central references to every FitTrack Firestore collection.
class Db {
  static final FirebaseFirestore fs = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get users => fs.collection('users');
  static CollectionReference<Map<String, dynamic>> get memberships => fs.collection('memberships');
  static CollectionReference<Map<String, dynamic>> get plans => fs.collection('membership_plans');
  static CollectionReference<Map<String, dynamic>> get coaches => fs.collection('coaches');
  static CollectionReference<Map<String, dynamic>> get services => fs.collection('gym_services');
  static CollectionReference<Map<String, dynamic>> get schedules => fs.collection('schedules');
  static CollectionReference<Map<String, dynamic>> get bookings => fs.collection('bookings');
  static CollectionReference<Map<String, dynamic>> get ptBookings => fs.collection('personal_training_bookings');
  static CollectionReference<Map<String, dynamic>> get ptSlots => fs.collection('pt_slots');
  static CollectionReference<Map<String, dynamic>> get payments => fs.collection('payments');
  static CollectionReference<Map<String, dynamic>> get attendance => fs.collection('attendance');
  static CollectionReference<Map<String, dynamic>> get workoutLogs => fs.collection('workout_logs');
  static CollectionReference<Map<String, dynamic>> get promotions => fs.collection('promotions');
  static CollectionReference<Map<String, dynamic>> get notifications => fs.collection('notifications');

  static FieldValue get now => FieldValue.serverTimestamp();
}
