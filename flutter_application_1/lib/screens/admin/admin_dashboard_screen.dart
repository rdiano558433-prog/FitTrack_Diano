import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../shared/member_detail_screen.dart';
import '../shared/notifications_screen.dart';
import '../staff/checkins_screen.dart';

/// Owner dashboard. Every figure is computed live from Firestore.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = dateKey(now);
    final sixMonthsAgo = DateTime(now.year, now.month - 5, 1);
    final weekAgo = dateKey(now.subtract(const Duration(days: 6)));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: Db.users.where('role', isEqualTo: 'member').snapshots(),
        builder: (context, us) => StreamBuilder<QuerySnapshot>(
          stream: Db.payments.snapshots(),
          builder: (context, ps) => StreamBuilder<QuerySnapshot>(
            stream: Db.attendance
                .where('date', isGreaterThanOrEqualTo: weekAgo)
                .snapshots(),
            builder: (context, as) => StreamBuilder<QuerySnapshot>(
              stream: Db.bookings
                  .where('date', isGreaterThanOrEqualTo: today)
                  .snapshots(),
              builder: (context, bs) => StreamBuilder<QuerySnapshot>(
                stream: Db.ptBookings
                    .where('date', isGreaterThanOrEqualTo: today)
                    .snapshots(),
                builder: (context, pts) {
                  for (final s in [us, ps, as, bs, pts]) {
                    if (s.hasError) return ErrorView(s.error!);
                  }
                  if (!us.hasData ||
                      !ps.hasData ||
                      !as.hasData ||
                      !bs.hasData ||
                      !pts.hasData)
                    return const LoadingView();
                  final members = us.data!.docs.map(AppUser.fromDoc).toList();
                  final payments = ps.data!.docs
                      .map(Payment.fromDoc)
                      .where(
                        (p) =>
                            p.status == 'paid' &&
                            p.paidAt != null &&
                            !p.paidAt!.isBefore(sixMonthsAgo),
                      )
                      .toList();
                  final att = as.data!.docs
                      .map((d) => d['date'] as String)
                      .toList();
                  final upcomingBookings = [...bs.data!.docs, ...pts.data!.docs]
                      .where(
                        (d) => [
                          'confirmed',
                          'pending_payment',
                        ].contains(d['status']),
                      )
                      .length;
                  final active = members
                      .where((m) => m.effectiveStatus == 'active')
                      .toList();
                  final expired = members
                      .where((m) => m.effectiveStatus == 'expired')
                      .length;
                  final expiring =
                      active
                          .where((m) => daysRemaining(m.membershipEnd) <= 7)
                          .toList()
                        ..sort(
                          (a, b) =>
                              a.membershipEnd!.compareTo(b.membershipEnd!),
                        );
                  final monthIncome = payments
                      .where(
                        (p) =>
                            p.paidAt != null &&
                            p.paidAt!.year == now.year &&
                            p.paidAt!.month == now.month,
                      )
                      .fold<double>(0, (s, p) => s + p.amount);
                  final todayCheckins = att.where((d) => d == today).length;

                  final months = List.generate(
                    6,
                    (i) => DateTime(now.year, now.month - 5 + i, 1),
                  );
                  final revenue = months
                      .map(
                        (m) => payments
                            .where(
                              (p) =>
                                  p.paidAt != null &&
                                  p.paidAt!.year == m.year &&
                                  p.paidAt!.month == m.month,
                            )
                            .fold<double>(0, (s, p) => s + p.amount),
                      )
                      .toList();
                  final days = List.generate(
                    7,
                    (i) => now.subtract(Duration(days: 6 - i)),
                  );
                  final attendance = days
                      .map((d) => att.where((x) => x == dateKey(d)).length)
                      .toList();
                  final dist = <String, int>{};
                  for (final m in active) {
                    dist[m.membershipPlanName ?? 'Other'] =
                        (dist[m.membershipPlanName ?? 'Other'] ?? 0) + 1;
                  }
                  final bookingMix = {
                    'Gym sessions': payments
                        .where((p) => p.type == 'service_booking')
                        .length,
                    'Personal training': payments
                        .where((p) => p.type == 'personal_training')
                        .length,
                    'Memberships': payments
                        .where((p) => p.type == 'membership')
                        .length,
                  };

                  return ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: 1.55,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        children: [
                          StatCard(
                            label: 'Registered members',
                            value: '${members.length}',
                            icon: Icons.people,
                            color: AppColors.navy,
                          ),
                          StatCard(
                            label: 'Active members',
                            value: '${active.length}',
                            icon: Icons.verified,
                            color: AppColors.success,
                          ),
                          StatCard(
                            label: 'Expired memberships',
                            value: '$expired',
                            icon: Icons.cancel,
                            color: AppColors.danger,
                          ),
                          StatCard(
                            label: "Today's check-ins",
                            value: '$todayCheckins',
                            icon: Icons.how_to_reg,
                            color: AppColors.orange,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const CheckinsScreen(),
                              ),
                            ),
                          ),
                          StatCard(
                            label: 'Income this month',
                            value: peso(monthIncome),
                            icon: Icons.payments,
                            color: AppColors.success,
                          ),
                          StatCard(
                            label: 'Upcoming bookings',
                            value: '$upcomingBookings',
                            icon: Icons.event,
                            color: AppColors.navyLight,
                          ),
                        ],
                      ),
                      const SectionHeader('Monthly revenue'),
                      _chartCard(
                        BarChart(
                          BarChartData(
                            gridData: const FlGridData(
                              show: true,
                              drawVerticalLine: false,
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(),
                              rightTitles: const AxisTitles(),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 44,
                                  getTitlesWidget: (v, _) => Text(
                                    v >= 1000
                                        ? '${(v / 1000).toStringAsFixed(0)}k'
                                        : v.toStringAsFixed(0),
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (v, _) => Text(
                                    const [
                                      'Jan',
                                      'Feb',
                                      'Mar',
                                      'Apr',
                                      'May',
                                      'Jun',
                                      'Jul',
                                      'Aug',
                                      'Sep',
                                      'Oct',
                                      'Nov',
                                      'Dec',
                                    ][months[v.toInt()].month - 1],
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ),
                            ),
                            barGroups: List.generate(
                              6,
                              (i) => BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: revenue[i],
                                    color: AppColors.orange,
                                    width: 18,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SectionHeader('Attendance (last 7 days)'),
                      _chartCard(
                        LineChart(
                          LineChartData(
                            minY: 0,
                            gridData: const FlGridData(
                              show: true,
                              drawVerticalLine: false,
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(),
                              rightTitles: const AxisTitles(),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 1,
                                  getTitlesWidget: (v, _) => Text(
                                    const [
                                      'Mon',
                                      'Tue',
                                      'Wed',
                                      'Thu',
                                      'Fri',
                                      'Sat',
                                      'Sun',
                                    ][days[v.toInt()].weekday - 1],
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: List.generate(
                                  7,
                                  (i) => FlSpot(
                                    i.toDouble(),
                                    attendance[i].toDouble(),
                                  ),
                                ),
                                isCurved: true,
                                preventCurveOverShooting: true,
                                color: AppColors.navy,
                                barWidth: 3,
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: AppColors.navy.withValues(alpha: 0.1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SectionHeader('Active membership distribution'),
                      _pieCard(dist),
                      const SectionHeader(
                        'Paid transactions by type (6 months)',
                      ),
                      _pieCard(bookingMix),
                      SectionHeader(
                        'Expiring within 7 days (${expiring.length})',
                      ),
                      if (expiring.isEmpty)
                        const Text(
                          'No memberships expiring soon.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ...expiring
                          .take(10)
                          .map(
                            (m) => Card(
                              child: ListTile(
                                leading: Avatar(
                                  url: m.photoUrl,
                                  name: m.fullName,
                                ),
                                title: Text(m.fullName),
                                subtitle: Text(
                                  '${m.membershipPlanName} • expires ${fmtDate(m.membershipEnd)}',
                                ),
                                trailing: Text(
                                  '${daysRemaining(m.membershipEnd)}d',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.warning,
                                  ),
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        MemberDetailScreen(uid: m.uid),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chartCard(Widget chart) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
      child: SizedBox(height: 190, child: chart),
    ),
  );

  Widget _pieCard(Map<String, int> data) {
    const colors = [
      AppColors.orange,
      AppColors.navy,
      AppColors.success,
      AppColors.warning,
      AppColors.navyLight,
      AppColors.danger,
    ];
    final entries = data.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty)
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('No data yet.', style: TextStyle(color: AppColors.muted)),
        ),
      );
    final total = entries.fold<int>(0, (s, e) => s + e.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 130,
              height: 130,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 28,
                  sections: [
                    for (var i = 0; i < entries.length; i++)
                      PieChartSectionData(
                        value: entries[i].value.toDouble(),
                        color: colors[i % colors.length],
                        radius: 36,
                        title: '${(entries[i].value * 100 / total).round()}%',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: colors[i % colors.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              entries[i].key,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            '${entries[i].value}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
