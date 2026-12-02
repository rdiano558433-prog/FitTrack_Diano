import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/notification_service.dart';
import '../../widgets/common.dart';
import '../shared/notifications_screen.dart';
import 'member_shell.dart';
import 'membership_plans_screen.dart';
import 'qr_card_screen.dart';

class MemberHomeScreen extends StatelessWidget {
  const MemberHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final now = DateTime.now();
    final monthStart = dateKey(DateTime(now.year, now.month, 1));
    final status = user.effectiveStatus;
    final days = daysRemaining(user.membershipEnd);
    return Scaffold(
      appBar: AppBar(
        title: const Text('FitTrack'),
        actions: [
          StreamBuilder<int>(
            stream: NotificationService.unreadCount(user.uid),
            builder: (_, s) => IconButton(
              icon: Badge(
                isLabelVisible: (s.data ?? 0) > 0,
                label: Text('${s.data ?? 0}'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Welcome back,', style: const TextStyle(color: AppColors.muted)),
          Text(
            user.fullName,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user.membershipPlanName ?? 'No membership yet',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StatusChip(status == 'none' ? 'inactive' : status),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _metric('Expires', fmtDate(user.membershipEnd)),
                    _metric('Days left', status == 'active' ? '$days' : '0'),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.autorenew),
                    label: Text(
                      status == 'active'
                          ? 'RENEW MEMBERSHIP'
                          : 'GET MEMBERSHIP',
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MembershipPlansScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Quick actions'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _quick(
                context,
                Icons.fitness_center,
                'Book a gym session',
                () => MemberShell.of(context)?.goTo(1, tab: 0),
              ),
              _quick(
                context,
                Icons.sports_gymnastics,
                'Find a trainer',
                () => MemberShell.of(context)?.goTo(1, tab: 1),
              ),
              _quick(
                context,
                Icons.qr_code_2,
                'Membership QR',
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QrCardScreen()),
                ),
              ),
              _quick(
                context,
                Icons.autorenew,
                'Renew membership',
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MembershipPlansScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SectionHeader('This month'),
          StreamBuilder(
            stream: Db.attendance
                .where('userId', isEqualTo: user.uid)
                .snapshots(),
            builder: (_, s) {
              if (s.hasError) {
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.error_outline,
                      color: AppColors.danger,
                    ),
                    title: const Text('Check-ins unavailable'),
                    subtitle: Text('${s.error}'),
                  ),
                );
              }
              final checkInsThisMonth = s.hasData
                  ? s.data!.docs.where((doc) {
                      final date = doc.data()['date'] as String? ?? '';
                      return date.compareTo(monthStart) >= 0;
                    }).length
                  : null;
              return StatCard(
                label: 'Gym check-ins in ${fmtDate(now).split(' ').first}',
                value: checkInsThisMonth?.toString() ?? '…',
                icon: Icons.how_to_reg,
                color: AppColors.success,
              );
            },
          ),
          SectionHeader(
            'Upcoming bookings',
            trailing: TextButton(
              onPressed: () => MemberShell.of(context)?.goTo(2),
              child: const Text('See all'),
            ),
          ),
          _UpcomingList(uid: user.uid),
        ],
      ),
    );
  }

  Widget _metric(String l, String v) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        Text(
          v,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ],
    ),
  );

  Widget _quick(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) => Card(
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.orange, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

class _UpcomingList extends StatelessWidget {
  final String uid;
  const _UpcomingList({required this.uid});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Db.bookings.where('userId', isEqualTo: uid).snapshots(),
      builder: (_, s1) => StreamBuilder(
        stream: Db.ptBookings.where('userId', isEqualTo: uid).snapshots(),
        builder: (_, s2) {
          if (s1.hasError || s2.hasError) {
            return Card(
              child: ListTile(
                leading: const Icon(
                  Icons.error_outline,
                  color: AppColors.danger,
                ),
                title: const Text('Bookings unavailable'),
                subtitle: Text('${s1.error ?? s2.error}'),
              ),
            );
          }
          if (!s1.hasData || !s2.hasData) return const LoadingView();
          final list =
              [
                  ...s1.data!.docs.map((d) => Booking.fromDoc(d, pt: false)),
                  ...s2.data!.docs.map((d) => Booking.fromDoc(d, pt: true)),
                ].where((b) => b.isUpcoming).toList()
                ..sort((a, b) => a.startAt!.compareTo(b.startAt!));
          if (list.isEmpty) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No upcoming bookings. Book a gym session or trainer!',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            );
          }
          return Column(
            children: list
                .take(3)
                .map(
                  (b) => Card(
                    child: ListTile(
                      leading: Icon(
                        b.isPersonalTraining
                            ? Icons.sports_gymnastics
                            : Icons.fitness_center,
                        color: AppColors.orange,
                      ),
                      title: Text(
                        b.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${fmtDate(b.startAt)} • ${fmtHhmm(b.startTime)}${b.coachName.isNotEmpty ? ' • ${b.coachName}' : ''}',
                      ),
                      trailing: StatusChip(b.status),
                    ),
                  ),
                )
                .toList(),
          );
        },
      ),
    );
  }
}
