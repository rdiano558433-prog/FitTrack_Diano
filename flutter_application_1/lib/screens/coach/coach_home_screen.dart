import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/schedule.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'coach_pt_screen.dart';
import 'coach_schedules_screen.dart';

class CoachHomeScreen extends StatelessWidget {
  const CoachHomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final u = context.watch<AuthProvider>().user!;
    final today = dateKey(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Coach Dashboard')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Hello, Coach ${u.fullName.split(' ').first}!', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.navy)),
        Text(fmtDate(DateTime.now()), style: const TextStyle(color: AppColors.muted)),
        const SectionHeader("Today's classes"),
        StreamBuilder(
          stream: Db.schedules.where('coachId', isEqualTo: u.uid).where('date', isEqualTo: today).snapshots(),
          builder: (_, s) {
            if (!s.hasData) return const LoadingView();
            final list = s.data!.docs.map(Schedule.fromDoc).where((x) => x.status != 'cancelled').toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
            if (list.isEmpty) return const Text('No classes today.', style: TextStyle(color: AppColors.muted));
            return Column(children: list.map((x) => ScheduleTile(schedule: x)).toList());
          },
        ),
        const SectionHeader('Upcoming personal training'),
        StreamBuilder(
          stream: Db.ptBookings.where('coachId', isEqualTo: u.uid).where('date', isGreaterThanOrEqualTo: today).orderBy('date').limit(30).snapshots(),
          builder: (_, s) {
            if (s.hasError) return ErrorView(s.error!);
            if (!s.hasData) return const LoadingView();
            final list = s.data!.docs.map((d) => Booking.fromDoc(d, pt: true)).where((b) => b.status == 'confirmed' && b.isUpcoming).toList()
              ..sort((a, b) => a.startAt!.compareTo(b.startAt!));
            if (list.isEmpty) return const Text('No upcoming appointments.', style: TextStyle(color: AppColors.muted));
            return Column(children: list.take(5).map((b) => PtTile(booking: b)).toList());
          },
        ),
      ]),
    );
  }
}
