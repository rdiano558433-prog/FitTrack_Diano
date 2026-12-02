import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/membership_plan.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'checkout_screen.dart';

class MembershipPlansScreen extends StatelessWidget {
  const MembershipPlansScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Membership Plans')),
      body: StreamView(
        stream: Db.plans.where('active', isEqualTo: true).snapshots(),
        builder: (context, snap) {
          final plans = snap.docs.map(MembershipPlan.fromDoc).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          if (plans.isEmpty) return const EmptyState(icon: Icons.card_membership, title: 'No plans available');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: plans.length,
            itemBuilder: (_, i) {
              final p = plans[i];
              final featured = p.id == 'monthly';
              return Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: featured ? AppColors.orange : Colors.transparent, width: 2)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(p.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.navy))),
                      if (featured) const StatusChip('popular'),
                    ]),
                    const SizedBox(height: 4),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: peso(p.price), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.orange)),
                      TextSpan(text: '  / ${p.durationLabel}', style: const TextStyle(color: AppColors.muted)),
                    ])),
                    const SizedBox(height: 6),
                    Text(p.description),
                    const SizedBox(height: 8),
                    ...p.benefits.map((b) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [const Icon(Icons.check, size: 18, color: AppColors.success), const SizedBox(width: 6), Expanded(child: Text(b))]),
                        )),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen.plan(plan: p))),
                        child: const Text('SELECT PLAN'),
                      ),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
