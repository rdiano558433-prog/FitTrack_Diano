import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/attendance.dart';
import '../../models/booking.dart';
import '../../models/membership.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../services/export_service.dart';
import '../../widgets/common.dart';

/// Income, membership, attendance, booking and coach reports over a date range,
/// computed from Firestore and exportable as CSV.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late DateTimeRange _range = _preset('month');
  String _presetKey = 'month';
  Future<_Report>? _future;

  static DateTimeRange _preset(String k) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return switch (k) {
      'today' => DateTimeRange(start: today, end: today),
      'week' => DateTimeRange(
        start: today.subtract(Duration(days: today.weekday - 1)),
        end: today,
      ),
      _ => DateTimeRange(start: DateTime(n.year, n.month, 1), end: today),
    };
  }

  @override
  void initState() {
    super.initState();
    _future = _Report.load(_range);
  }

  Future<void> _load() async {
    final future = _Report.load(_range);
    if (!mounted) return;
    setState(() => _future = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Wrap(
              spacing: 6,
              children: [
                for (final e in const {
                  'today': 'Daily',
                  'week': 'Weekly',
                  'month': 'Monthly',
                }.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _presetKey == e.key,
                    onSelected: (_) {
                      _presetKey = e.key;
                      _range = _preset(e.key);
                      _load();
                    },
                  ),
                ActionChip(
                  avatar: const Icon(Icons.date_range, size: 18),
                  label: Text(
                    _presetKey == 'custom'
                        ? '${fmtDate(_range.start)} – ${fmtDate(_range.end)}'
                        : 'Custom',
                  ),
                  onPressed: () async {
                    final r = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2024),
                      lastDate: DateTime.now(),
                      initialDateRange: _range,
                    );
                    if (r != null) {
                      _presetKey = 'custom';
                      _range = r;
                      _load();
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<_Report>(
              future: _future,
              builder: (context, s) {
                if (s.hasError) return ErrorView(s.error!);
                if (!s.hasData) return const LoadingView();
                final r = s.data!;
                return RefreshIndicator(
                  onRefresh: () async => _load(),
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Text(
                        '${fmtDate(_range.start)} – ${fmtDate(_range.end)}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      _section(
                        'Income',
                        Icons.payments,
                        [
                          InfoRow(
                            'Total collected',
                            peso(r.income),
                            bold: true,
                          ),
                          InfoRow(
                            'Memberships',
                            peso(r.incomeBy('membership')),
                          ),
                          InfoRow(
                            'Gym sessions',
                            peso(r.incomeBy('service_booking')),
                          ),
                          InfoRow(
                            'Personal training',
                            peso(r.incomeBy('personal_training')),
                          ),
                          InfoRow(
                            'Successful transactions',
                            '${r.paid.length}',
                          ),
                          InfoRow(
                            'Failed / cancelled',
                            '${r.payments.where((p) => ['failed', 'cancelled', 'expired'].contains(p.status)).length}',
                          ),
                        ],
                        () => ExportService.shareCsv(
                          'income_report',
                          [
                            'Transaction ID',
                            'Receipt',
                            'Member',
                            'Type',
                            'Item',
                            'Amount',
                            'Method',
                            'Status',
                            'Date',
                          ],
                          r.payments
                              .map(
                                (p) => [
                                  p.id,
                                  p.receiptNo,
                                  p.memberName,
                                  p.typeLabel,
                                  p.description,
                                  p.amount,
                                  p.methodLabel,
                                  p.status,
                                  fmtDateTime(p.paidAt ?? p.createdAt),
                                ],
                              )
                              .toList(),
                        ),
                      ),
                      _section(
                        'Memberships',
                        Icons.card_membership,
                        [
                          InfoRow(
                            'Memberships sold',
                            '${r.memberships.length}',
                            bold: true,
                          ),
                          ...r
                              .countBy(r.memberships.map((m) => m.planName))
                              .entries
                              .map((e) => InfoRow(e.key, '${e.value}')),
                        ],
                        () => ExportService.shareCsv(
                          'membership_report',
                          [
                            'Membership No.',
                            'Member',
                            'Plan',
                            'Start',
                            'End',
                            'Amount',
                            'Status',
                          ],
                          r.memberships
                              .map(
                                (m) => [
                                  m.membershipCode,
                                  m.memberName,
                                  m.planName,
                                  fmtDate(m.startDate),
                                  fmtDate(m.endDate),
                                  m.amount,
                                  m.effectiveStatus,
                                ],
                              )
                              .toList(),
                        ),
                      ),
                      _section(
                        'Attendance',
                        Icons.how_to_reg,
                        [
                          InfoRow(
                            'Total check-ins',
                            '${r.attendance.length}',
                            bold: true,
                          ),
                          InfoRow(
                            'Unique members',
                            '${r.attendance.map((a) => a.userId).toSet().length}',
                          ),
                          InfoRow(
                            'Daily average',
                            (r.attendance.length /
                                    (r.range.duration.inDays + 1))
                                .toStringAsFixed(1),
                          ),
                        ],
                        () => ExportService.shareCsv(
                          'attendance_report',
                          [
                            'Date',
                            'Member',
                            'Member ID',
                            'Plan',
                            'Check-in time',
                            'Recorded by',
                          ],
                          r.attendance
                              .map(
                                (a) => [
                                  a.date,
                                  a.memberName,
                                  a.memberId,
                                  a.membershipPlan,
                                  fmtTime(a.checkInAt),
                                  a.recordedByName,
                                ],
                              )
                              .toList(),
                        ),
                      ),
                      _section(
                        'Bookings',
                        Icons.event_note,
                        [
                          InfoRow(
                            'Gym session bookings',
                            '${r.sessions.length}',
                            bold: true,
                          ),
                          InfoRow(
                            'Personal training bookings',
                            '${r.pts.length}',
                            bold: true,
                          ),
                          ...r
                              .countBy(
                                [
                                  ...r.sessions,
                                  ...r.pts,
                                ].map((b) => titleCase(b.status)),
                              )
                              .entries
                              .map((e) => InfoRow(e.key, '${e.value}')),
                          const Divider(),
                          ...r
                              .countBy(
                                r.sessions
                                    .where((b) => b.status != 'cancelled')
                                    .map((b) => b.title),
                              )
                              .entries
                              .map((e) => InfoRow(e.key, '${e.value}')),
                        ],
                        () => ExportService.shareCsv(
                          'booking_report',
                          [
                            'Booking ID',
                            'Type',
                            'Member',
                            'Service',
                            'Coach',
                            'Date',
                            'Time',
                            'Price',
                            'Status',
                          ],
                          [...r.sessions, ...r.pts]
                              .map(
                                (b) => [
                                  b.id,
                                  b.isPersonalTraining
                                      ? 'Personal training'
                                      : 'Gym session',
                                  b.memberName,
                                  b.title,
                                  b.coachName,
                                  b.date,
                                  b.startTime,
                                  b.price,
                                  b.status,
                                ],
                              )
                              .toList(),
                        ),
                      ),
                      _section(
                        'Coaches',
                        Icons.sports_gymnastics,
                        [
                          if (r.coachStats.isEmpty)
                            const Text(
                              'No coach activity in this period.',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ...r.coachStats.entries.map(
                            (e) => InfoRow(
                              e.key,
                              '${e.value.$1} sessions • ${e.value.$2} PT • ${peso(e.value.$3)}',
                            ),
                          ),
                        ],
                        () => ExportService.shareCsv(
                          'coach_report',
                          [
                            'Coach',
                            'Session bookings',
                            'PT bookings',
                            'PT revenue',
                          ],
                          r.coachStats.entries
                              .map(
                                (e) => [
                                  e.key,
                                  e.value.$1,
                                  e.value.$2,
                                  e.value.$3,
                                ],
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    String title,
    IconData icon,
    List<Widget> rows,
    VoidCallback onExport,
  ) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onExport,
                icon: const Icon(Icons.download, size: 18),
                label: const Text('CSV'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...rows,
        ],
      ),
    ),
  );
}

class _Report {
  final DateTimeRange range;
  final List<Payment> payments;
  final List<Membership> memberships;
  final List<Attendance> attendance;
  final List<Booking> sessions;
  final List<Booking> pts;
  _Report(
    this.range,
    this.payments,
    this.memberships,
    this.attendance,
    this.sessions,
    this.pts,
  );

  List<Payment> get paid => payments.where((p) => p.status == 'paid').toList();
  double get income => paid.fold(0, (s, p) => s + p.amount);
  double incomeBy(String t) =>
      paid.where((p) => p.type == t).fold(0, (s, p) => s + p.amount);
  Map<String, int> countBy(Iterable<String> keys) {
    final m = <String, int>{};
    for (final k in keys) {
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  Map<String, (int, int, double)> get coachStats {
    final m = <String, (int, int, double)>{};
    for (final b in sessions.where(
      (b) => b.status != 'cancelled' && b.coachName.isNotEmpty,
    )) {
      final c = m[b.coachName] ?? (0, 0, 0.0);
      m[b.coachName] = (c.$1 + 1, c.$2, c.$3);
    }
    for (final b in pts.where(
      (b) => ['confirmed', 'completed'].contains(b.status),
    )) {
      final c = m[b.coachName] ?? (0, 0, 0.0);
      m[b.coachName] = (c.$1, c.$2 + 1, c.$3 + b.price);
    }
    return m;
  }

  static Future<_Report> load(DateTimeRange r) async {
    final start = Timestamp.fromDate(r.start);
    final end = Timestamp.fromDate(r.end.add(const Duration(days: 1)));
    final sk = dateKey(r.start), ek = dateKey(r.end);
    final res = await Future.wait([
      Db.payments
          .where('createdAt', isGreaterThanOrEqualTo: start)
          .where('createdAt', isLessThan: end)
          .get(),
      Db.memberships
          .where('createdAt', isGreaterThanOrEqualTo: start)
          .where('createdAt', isLessThan: end)
          .get(),
      Db.attendance
          .where('date', isGreaterThanOrEqualTo: sk)
          .where('date', isLessThanOrEqualTo: ek)
          .get(),
      Db.bookings
          .where('date', isGreaterThanOrEqualTo: sk)
          .where('date', isLessThanOrEqualTo: ek)
          .get(),
      Db.ptBookings
          .where('date', isGreaterThanOrEqualTo: sk)
          .where('date', isLessThanOrEqualTo: ek)
          .get(),
    ]);
    return _Report(
      r,
      res[0].docs.map(Payment.fromDoc).toList(),
      res[1].docs.map(Membership.fromDoc).toList(),
      res[2].docs.map(Attendance.fromDoc).toList(),
      res[3].docs.map((d) => Booking.fromDoc(d, pt: false)).toList(),
      res[4].docs.map((d) => Booking.fromDoc(d, pt: true)).toList(),
    );
  }
}
