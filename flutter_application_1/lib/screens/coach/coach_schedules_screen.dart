import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/schedule.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';

class CoachSchedulesScreen extends StatefulWidget {
  const CoachSchedulesScreen({super.key});
  @override
  State<CoachSchedulesScreen> createState() => _CoachSchedulesScreenState();
}

class _CoachSchedulesScreenState extends State<CoachSchedulesScreen> {
  DateTime _day = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Assigned Classes')),
      body: Column(children: [
        DaySelector(selected: _day, onChanged: (d) => setState(() => _day = d)),
        Expanded(
          child: StreamView(
            stream: Db.schedules.where('coachId', isEqualTo: uid).where('date', isEqualTo: dateKey(_day)).snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(Schedule.fromDoc).toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
              if (list.isEmpty) return const EmptyState(icon: Icons.event_busy, title: 'No assigned classes on this date');
              return ListView(padding: const EdgeInsets.all(12), children: list.map((s) => ScheduleTile(schedule: s)).toList());
            },
          ),
        ),
      ]),
    );
  }
}

class ScheduleTile extends StatelessWidget {
  final Schedule schedule;
  const ScheduleTile({super.key, required this.schedule});
  @override
  Widget build(BuildContext context) {
    final s = schedule;
    return Card(
      child: ListTile(
        leading: const CircleAvatar(backgroundColor: AppColors.navy, child: Icon(Icons.fitness_center, color: Colors.white, size: 20)),
        title: Text(s.serviceName, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${fmtHhmm(s.startTime)}–${fmtHhmm(s.endTime)} • ${s.bookedCount}/${s.capacity} booked'),
        trailing: StatusChip(s.status == 'cancelled' ? 'cancelled' : s.isPast ? 'completed' : 'open'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ScheduleMembersScreen(schedule: s))),
      ),
    );
  }
}

class ScheduleMembersScreen extends StatelessWidget {
  final Schedule schedule;
  const ScheduleMembersScreen({super.key, required this.schedule});
  @override
  Widget build(BuildContext context) {
    final s = schedule;
    final viewer = context.read<AuthProvider>().user!;
    final base = Db.bookings.where('scheduleId', isEqualTo: s.id);
    final q = viewer.role.name == 'coach' ? base.where('coachId', isEqualTo: viewer.uid) : base;
    return Scaffold(
      appBar: AppBar(title: Text(s.serviceName)),
      body: StreamView(
        stream: q.snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map((d) => Booking.fromDoc(d, pt: false)).toList()..sort((a, b) => a.status.compareTo(b.status));
          return ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  InfoRow('Date', fmtDate(s.startAt)),
                  InfoRow('Time', '${fmtHhmm(s.startTime)} – ${fmtHhmm(s.endTime)}'),
                  InfoRow('Coach', s.coachName),
                  InfoRow('Booked', '${s.bookedCount} / ${s.capacity}'),
                  InfoRow('Waitlist', '${s.waitlistCount}'),
                ]),
              ),
            ),
            const SectionHeader('Members'),
            if (list.isEmpty) const Text('No bookings yet.', style: TextStyle(color: AppColors.muted)),
            ...list.map((b) => Card(
                  child: ListTile(
                    title: Text(b.memberName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(b.memberId ?? ''),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      StatusChip(b.status),
                      if (['confirmed', 'completed', 'no_show'].contains(b.status)) SessionStatusMenu(booking: b),
                    ]),
                  ),
                )),
          ]);
        },
      ),
    );
  }
}

class SessionStatusMenu extends StatelessWidget {
  final Booking booking;
  const SessionStatusMenu({super.key, required this.booking});
  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Update status',
      onSelected: (st) => runWithProgress(context, () => Api.updateSessionStatus(booking.id, booking.kind, st), success: 'Marked ${titleCase(st)}'),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'completed', child: Text('Mark completed')),
        PopupMenuItem(value: 'no_show', child: Text('Mark no-show')),
        PopupMenuItem(value: 'confirmed', child: Text('Reset to confirmed')),
      ],
    );
  }
}
