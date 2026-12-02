import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../member/receipt_screen.dart';

class PaymentsAdminScreen extends StatefulWidget {
  const PaymentsAdminScreen({super.key});
  @override
  State<PaymentsAdminScreen> createState() => _PaymentsAdminScreenState();
}

class _PaymentsAdminScreenState extends State<PaymentsAdminScreen> {
  String _status = 'all';
  String _type = 'all';
  static const statuses = {'all': 'All', 'paid': 'Successful', 'pending': 'Pending', 'failed': 'Failed', 'cancelled': 'Cancelled', 'expired': 'Expired'};
  static const types = {'all': 'All types', 'membership': 'Membership', 'service_booking': 'Gym session', 'personal_training': 'Personal training'};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            children: statuses.entries.map((e) => Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(e.value), selected: _status == e.key, onSelected: (_) => setState(() => _status = e.key)))).toList(),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: types.entries.map((e) => Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key)))).toList(),
          ),
        ),
        Expanded(
          child: StreamView(
            stream: Db.payments.orderBy('createdAt', descending: true).limit(300).snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(Payment.fromDoc).where((p) => (_status == 'all' || p.status == _status) && (_type == 'all' || p.type == _type)).toList();
              final total = list.where((p) => p.status == 'paid').fold<double>(0, (s, p) => s + p.amount);
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: StatCard(label: '${list.length} transactions • collected', value: peso(total), icon: Icons.payments, color: AppColors.success),
                ),
                Expanded(
                  child: list.isEmpty
                      ? const EmptyState(icon: Icons.receipt_long, title: 'No payments match')
                      : ListView.builder(
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final p = list[i];
                            return ListTile(
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptScreen(paymentId: p.id))),
                              title: Text('${p.memberName} • ${p.typeLabel}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${p.description}\n${p.methodLabel} • ${fmtDateTime(p.paidAt ?? p.createdAt)}'),
                              isThreeLine: true,
                              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(peso(p.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                                StatusChip(p.status),
                              ]),
                            );
                          },
                        ),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
