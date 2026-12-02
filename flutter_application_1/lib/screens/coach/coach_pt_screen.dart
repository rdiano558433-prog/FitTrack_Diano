import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'coach_schedules_screen.dart';

class CoachPtScreen extends StatelessWidget {
  const CoachPtScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: const Text('Personal Training'), bottom: const TabBar(tabs: [Tab(text: 'Upcoming'), Tab(text: 'Past'), Tab(text: 'Cancelled')])),
        body: StreamView(
          stream: Db.ptBookings.where('coachId', isEqualTo: uid).orderBy('startAt', descending: true).limit(200).snapshots(),
          builder: (context, snap) {
            final all = snap.docs.map((d) => Booking.fromDoc(d, pt: true)).toList();
            final up = all.where((b) => b.isUpcoming).toList()..sort((a, b) => a.startAt!.compareTo(b.startAt!));
            final past = all.where((b) => !b.isUpcoming && ['confirmed', 'completed', 'no_show'].contains(b.status)).toList();
            final cancelled = all.where((b) => ['cancelled', 'expired'].contains(b.status)).toList();
            Widget list(List<Booking> l) => l.isEmpty
                ? const EmptyState(icon: Icons.event_note, title: 'Nothing here')
                : ListView(padding: const EdgeInsets.all(12), children: l.map((b) => PtTile(booking: b)).toList());
            return TabBarView(children: [list(up), list(past), list(cancelled)]);
          },
        ),
      ),
    );
  }
}

class PtTile extends StatelessWidget {
  final Booking booking;
  const PtTile({super.key, required this.booking});
  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Card(
      child: ListTile(
        leading: const CircleAvatar(backgroundColor: AppColors.orange, child: Icon(Icons.sports_gymnastics, color: Colors.white, size: 20)),
        title: Text(b.memberName, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${fmtDate(b.startAt)} • ${fmtHhmm(b.startTime)}–${fmtHhmm(b.endTime)}\n${b.trainingType ?? ''}${(b.notes ?? '').isNotEmpty ? ' • ${b.notes}' : ''}'),
        isThreeLine: true,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          StatusChip(b.status),
          if (['confirmed', 'completed', 'no_show'].contains(b.status)) SessionStatusMenu(booking: b),
        ]),
      ),
    );
  }
}
