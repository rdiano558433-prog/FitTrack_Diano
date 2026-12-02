import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/attendance.dart';
import '../../services/db.dart';
import '../../services/export_service.dart';
import '../../widgets/common.dart';

class CheckinsScreen extends StatefulWidget {
  const CheckinsScreen({super.key});
  @override
  State<CheckinsScreen> createState() => _CheckinsScreenState();
}

class _CheckinsScreenState extends State<CheckinsScreen> {
  DateTime _day = DateTime.now();
  List<Attendance> _current = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime(2024),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _day = d);
            },
          ),
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'Export CSV',
            onPressed: () => ExportService.shareCsv(
              'attendance_${dateKey(_day)}',
              ['Member', 'Member ID', 'Plan', 'Check-in', 'Recorded by'],
              _current
                  .map(
                    (a) => [
                      a.memberName,
                      a.memberId,
                      a.membershipPlan,
                      fmtDateTime(a.checkInAt),
                      a.recordedByName,
                    ],
                  )
                  .toList(),
            ),
          ),
        ],
      ),
      body: StreamView(
        stream: Db.attendance
            .where('date', isEqualTo: dateKey(_day))
            .snapshots(),
        builder: (context, snap) {
          _current = snap.docs.map(Attendance.fromDoc).toList()
            ..sort((a, b) {
              final aTime = a.checkInAt;
              final bTime = b.checkInAt;
              if (aTime == null) return bTime == null ? 0 : 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: StatCard(
                  label: 'Check-ins on ${fmtDate(_day)}',
                  value: '${_current.length}',
                  icon: Icons.how_to_reg,
                  color: AppColors.success,
                ),
              ),
              Expanded(
                child: _current.isEmpty
                    ? const EmptyState(
                        icon: Icons.how_to_reg,
                        title: 'No check-ins recorded',
                      )
                    : ListView.builder(
                        itemCount: _current.length,
                        itemBuilder: (_, i) {
                          final a = _current[i];
                          return ListTile(
                            leading: Avatar(name: a.memberName),
                            title: Text(
                              a.memberName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${a.memberId} • ${a.membershipPlan ?? ''}',
                            ),
                            trailing: Text(
                              fmtTime(a.checkInAt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
