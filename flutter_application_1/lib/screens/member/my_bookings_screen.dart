import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import 'checkout_screen.dart';

class MyBookingsScreen extends StatelessWidget {
  const MyBookingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Bookings'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Personal Training'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        body: StreamBuilder(
          stream: Db.bookings.where('userId', isEqualTo: uid).snapshots(),
          builder: (_, s1) => StreamBuilder(
            stream: Db.ptBookings.where('userId', isEqualTo: uid).snapshots(),
            builder: (_, s2) {
              if (s1.hasError) return ErrorView(s1.error!);
              if (s2.hasError) return ErrorView(s2.error!);
              if (!s1.hasData || !s2.hasData) return const LoadingView();
              final sessions = s1.data!.docs
                  .map((d) => Booking.fromDoc(d, pt: false))
                  .toList();
              final pts = s2.data!.docs
                  .map((d) => Booking.fromDoc(d, pt: true))
                  .toList();
              final all = [...sessions, ...pts]
                ..sort(
                  (a, b) => (b.startAt ?? DateTime(0)).compareTo(
                    a.startAt ?? DateTime(0),
                  ),
                );
              final upcoming = all.where((b) => b.isUpcoming).toList()
                ..sort((a, b) => a.startAt!.compareTo(b.startAt!));
              return TabBarView(
                children: [
                  _list(upcoming, 'No upcoming bookings'),
                  _list(pts, 'No personal training bookings'),
                  _list(
                    all
                        .where(
                          (b) =>
                              b.status == 'completed' ||
                              (b.status == 'confirmed' && !b.isUpcoming),
                        )
                        .toList(),
                    'No completed sessions yet',
                  ),
                  _list(
                    all
                        .where(
                          (b) => [
                            'cancelled',
                            'no_show',
                            'expired',
                          ].contains(b.status),
                        )
                        .toList(),
                    'No cancelled bookings',
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _list(List<Booking> list, String empty) {
    if (list.isEmpty) return EmptyState(icon: Icons.event_note, title: empty);
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) => BookingCard(booking: list[i]),
    );
  }
}

class BookingCard extends StatelessWidget {
  final Booking booking;
  const BookingCard({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _details(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.orange.withValues(alpha: 0.12),
                child: Icon(
                  b.isPersonalTraining
                      ? Icons.sports_gymnastics
                      : Icons.fitness_center,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${fmtDate(b.startAt)} • ${fmtHhmm(b.startTime)}–${fmtHhmm(b.endTime)}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (b.coachName.isNotEmpty)
                      Text(
                        'Coach: ${b.coachName}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              StatusChip(b.status),
            ],
          ),
        ),
      ),
    );
  }

  void _details(BuildContext context) {
    final b = booking;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              b.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            InfoRow('Booking ID', b.id),
            InfoRow(
              'Type',
              b.isPersonalTraining ? 'Personal Training' : 'Gym Session',
            ),
            if (b.trainingType != null) InfoRow('Session', b.trainingType!),
            InfoRow('Date', fmtDate(b.startAt)),
            InfoRow('Time', '${fmtHhmm(b.startTime)} – ${fmtHhmm(b.endTime)}'),
            InfoRow('Coach', b.coachName.isEmpty ? '—' : b.coachName),
            InfoRow('Fee', b.price > 0 ? peso(b.price) : 'Included'),
            InfoRow('Status', titleCase(b.status)),
            if (b.status == 'pending_payment' && b.holdExpiresAt != null)
              InfoRow('Pay before', fmtDateTime(b.holdExpiresAt)),
            if (b.refundStatus != null)
              InfoRow('Refund', titleCase(b.refundStatus!)),
            if ((b.notes ?? '').isNotEmpty) InfoRow('Notes', b.notes!),
            const SizedBox(height: 16),
            if (b.status == 'pending_payment')
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CheckoutScreen.booking(
                        bookingId: b.id,
                        pt: b.isPersonalTraining,
                        title: b.title,
                        amount: b.price,
                      ),
                    ),
                  );
                },
                child: const Text('PAY NOW'),
              ),
            if (b.canCancel)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                ),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    'Cancel booking?',
                    'Cancellations are allowed until 2 hours before the session. Paid bookings are marked for refund by the front desk.',
                    confirm: 'Cancel booking',
                    danger: true,
                  );
                  if (!ok || !context.mounted) return;
                  final r = await runWithProgress(
                    context,
                    () => Api.cancelBooking(b.id, b.kind),
                    success: 'Booking cancelled',
                  );
                  if (r != null && sheet.mounted) Navigator.pop(sheet);
                },
                child: const Text('CANCEL BOOKING'),
              ),
          ],
        ),
      ),
    );
  }
}
