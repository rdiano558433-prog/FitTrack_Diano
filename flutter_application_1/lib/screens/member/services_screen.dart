import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/coach.dart';
import '../../models/gym_service.dart';
import '../../models/schedule.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import 'booking_result.dart';
import 'trainer_detail_screen.dart';

class ServicesScreen extends StatelessWidget {
  final int initialTab;
  const ServicesScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gym Services'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Fitness Sessions'),
              Tab(text: 'Personal Trainers'),
            ],
          ),
        ),
        body: const TabBarView(children: [_SessionsTab(), _TrainersTab()]),
      ),
    );
  }
}

class _SessionsTab extends StatefulWidget {
  const _SessionsTab();
  @override
  State<_SessionsTab> createState() => _SessionsTabState();
}

class _SessionsTabState extends State<_SessionsTab> {
  DateTime _day = DateTime.now();
  String? _serviceId;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StreamBuilder(
          stream: Db.services.where('active', isEqualTo: true).snapshots(),
          builder: (_, s) {
            if (s.hasError) {
              return SizedBox(height: 132, child: ErrorView(s.error!));
            }
            if (!s.hasData) {
              return const SizedBox(height: 132, child: LoadingView());
            }
            final services = s.data!.docs.map(GymService.fromDoc).toList();
            return SizedBox(
              height: 132,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                children: [
                  _serviceTile(null, 'All Services', null),
                  ...services.map((g) => _serviceTile(g.id, g.name, g)),
                ],
              ),
            );
          },
        ),
        DaySelector(selected: _day, onChanged: (d) => setState(() => _day = d)),
        Expanded(
          child: StreamView(
            stream: Db.schedules
                .where('date', isEqualTo: dateKey(_day))
                .snapshots(),
            builder: (context, snap) {
              final list =
                  snap.docs
                      .map(Schedule.fromDoc)
                      .where(
                        (s) =>
                            s.status != 'cancelled' &&
                            (_serviceId == null || s.serviceId == _serviceId),
                      )
                      .toList()
                    ..sort((a, b) => a.startTime.compareTo(b.startTime));
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.event_busy,
                  title: 'No sessions scheduled',
                  message: 'Try another date or service.',
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: list.length,
                itemBuilder: (_, i) => _ScheduleCard(schedule: list[i]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _serviceTile(String? id, String name, GymService? g) {
    final sel = _serviceId == id;
    return GestureDetector(
      onTap: () {
        setState(() => _serviceId = id);
        if (g != null) _showService(g);
      },
      child: Container(
        width: 130,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: sel ? AppColors.orange : Colors.transparent,
            width: 3,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(
              g?.imageUrl,
              radius: BorderRadius.circular(11),
              placeholder: g == null ? Icons.apps : Icons.fitness_center,
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showService(GymService g) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NetImage(
              g.imageUrl,
              height: 160,
              width: double.infinity,
              radius: BorderRadius.circular(14),
            ),
            const SizedBox(height: 12),
            Text(
              g.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(g.description),
            const SizedBox(height: 8),
            Text(
              '${g.durationMinutes} min • up to ${g.defaultCapacity} members • ${g.defaultPrice > 0 ? peso(g.defaultPrice) : 'Included in membership'}',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final Schedule schedule;
  const _ScheduleCard({required this.schedule});

  Future<void> _book(BuildContext context, {bool waitlist = false}) async {
    final user = context.read<AuthProvider>().user!;
    if (!user.hasActiveMembership) {
      showSnack(
        context,
        'An active membership is required to book gym sessions.',
        error: true,
      );
      return;
    }
    final s = schedule;
    final ok = await confirmDialog(
      context,
      waitlist ? 'Join waitlist?' : 'Confirm booking',
      '${s.serviceName}\n${fmtDate(s.startAt)} • ${fmtHhmm(s.startTime)}–${fmtHhmm(s.endTime)}\nCoach: ${s.coachName}\n${s.price > 0 ? 'Fee: ${peso(s.price)} (pay to confirm)' : 'Included in membership'}',
      confirm: waitlist ? 'Join Waitlist' : 'Book',
    );
    if (!ok || !context.mounted) return;
    try {
      final r = await runWithProgress(
        context,
        () => Api.bookSession(s.id, joinWaitlist: waitlist),
      );
      if (r != null && context.mounted) {
        await showBookingResult(
          context,
          bookingId: r['bookingId'],
          status: r['status'],
          price: (r['price'] as num).toDouble(),
          pt: false,
          title: s.serviceName,
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    final past = s.isPast;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.serviceName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusChip(
                  past
                      ? 'completed'
                      : s.isFull
                      ? 'full'
                      : 'open',
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${fmtHhmm(s.startTime)} – ${fmtHhmm(s.endTime)} • ${s.durationMinutes} min',
              style: const TextStyle(color: AppColors.muted),
            ),
            Text(
              'Coach: ${s.coachName.isEmpty ? 'TBA' : s.coachName}',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.people_alt_outlined,
                  size: 18,
                  color: s.isFull ? AppColors.danger : AppColors.success,
                ),
                const SizedBox(width: 4),
                Text(
                  '${s.availableSlots} of ${s.capacity} slots left',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Text(
                  s.price > 0 ? peso(s.price) : 'Free',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: past
                  ? const OutlinedButton(
                      onPressed: null,
                      child: Text('Session started'),
                    )
                  : s.isFull
                  ? OutlinedButton.icon(
                      icon: const Icon(Icons.hourglass_top),
                      label: Text('Join Waitlist (${s.waitlistCount})'),
                      onPressed: () => _book(context, waitlist: true),
                    )
                  : ElevatedButton(
                      onPressed: () => _book(context),
                      child: const Text('BOOK SESSION'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainersTab extends StatelessWidget {
  const _TrainersTab();
  @override
  Widget build(BuildContext context) {
    return StreamView(
      stream: Db.coaches.where('active', isEqualTo: true).snapshots(),
      builder: (context, snap) {
        final coaches = snap.docs.map(Coach.fromDoc).toList();
        if (coaches.isEmpty)
          return const EmptyState(
            icon: Icons.sports_gymnastics,
            title: 'No trainers yet',
            message:
                'Personal trainers will appear here once added by the gym.',
          );
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: coaches.length,
          itemBuilder: (_, i) {
            final c = coaches[i];
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TrainerDetailScreen(coachId: c.id),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      NetImage(
                        c.photoUrl,
                        width: 84,
                        height: 84,
                        radius: BorderRadius.circular(12),
                        placeholder: Icons.person,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.fullName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              c.specialization,
                              style: const TextStyle(
                                color: AppColors.orange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${c.experienceYears} yrs experience',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${peso(c.sessionPrice)} / session',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
