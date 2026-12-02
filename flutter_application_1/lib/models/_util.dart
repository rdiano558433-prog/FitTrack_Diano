import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? tsToDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

double toDouble(dynamic v) => v == null ? 0 : (v as num).toDouble();
int toInt(dynamic v) => v == null ? 0 : (v as num).toInt();
List<String> toStringList(dynamic v) => v == null ? [] : List<String>.from(v as List);
