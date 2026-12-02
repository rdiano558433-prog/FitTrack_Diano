import 'package:intl/intl.dart';

final _peso = NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2);
final _date = DateFormat('MMM d, yyyy');
final _dateTime = DateFormat('MMM d, yyyy • h:mm a');
final _time = DateFormat('h:mm a');
final _key = DateFormat('yyyy-MM-dd');

String peso(num? v) => _peso.format(v ?? 0);
String fmtDate(DateTime? d) => d == null ? '—' : _date.format(d);
String fmtDateTime(DateTime? d) => d == null ? '—' : _dateTime.format(d);
String fmtTime(DateTime? d) => d == null ? '—' : _time.format(d);
String dateKey(DateTime d) => _key.format(d);
DateTime parseKey(String k) => _key.parse(k);

/// "08:00" -> "8:00 AM"
String fmtHhmm(String hhmm) {
  final parts = hhmm.split(':');
  final dt = DateTime(2000, 1, 1, int.parse(parts[0]), int.parse(parts[1]));
  return _time.format(dt);
}

String hourLabel(int h) => fmtHhmm('${h.toString().padLeft(2, '0')}:00');

String titleCase(String s) => s
    .replaceAll('_', ' ')
    .split(' ')
    .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
    .join(' ');

int daysRemaining(DateTime? end) {
  if (end == null) return 0;
  final diff = end.difference(DateTime.now());
  if (diff.isNegative) return 0;
  return (diff.inHours / 24).ceil();
}
