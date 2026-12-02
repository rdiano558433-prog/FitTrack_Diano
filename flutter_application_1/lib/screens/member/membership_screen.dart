import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/membership.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/membership_qr_card.dart';
import 'membership_plans_screen.dart';
import 'payment_history_screen.dart';

class MembershipScreen extends StatelessWidget {
  const MembershipScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Membership'),
        actions: [
          IconButton(
            tooltip: 'Payment history',
            icon: const Icon(Icons.receipt_long),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MembershipQrCard(user: user),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.autorenew),
            label: Text(
              user.hasActiveMembership
                  ? 'RENEW / EXTEND MEMBERSHIP'
                  : 'CHOOSE A MEMBERSHIP PLAN',
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MembershipPlansScreen()),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.receipt_long),
            label: const Text('PAYMENT HISTORY & RECEIPTS'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
            ),
          ),
          const SectionHeader('Membership history'),
          StreamBuilder(
            stream: Db.memberships
                .where('userId', isEqualTo: user.uid)
                .snapshots(),
            builder: (_, s) {
              if (s.hasError) return ErrorView(s.error!);
              if (!s.hasData) return const LoadingView();
              final list = s.data!.docs.map(Membership.fromDoc).toList()
                ..sort(
                  (a, b) => (b.startDate ?? DateTime(0)).compareTo(
                    a.startDate ?? DateTime(0),
                  ),
                );
              if (list.isEmpty)
                return const Text(
                  'No memberships purchased yet.',
                  style: TextStyle(color: AppColors.muted),
                );
              return Column(
                children: list
                    .map(
                      (m) => Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.card_membership,
                            color: AppColors.orange,
                          ),
                          title: Text(
                            m.planName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${m.membershipCode}\n${fmtDate(m.startDate)} – ${fmtDate(m.endDate)} • ${peso(m.amount)}',
                          ),
                          isThreeLine: true,
                          trailing: StatusChip(m.effectiveStatus),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
