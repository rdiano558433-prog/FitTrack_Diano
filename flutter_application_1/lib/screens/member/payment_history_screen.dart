import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'payment_status_screen.dart';
import 'receipt_screen.dart';

class PaymentHistoryScreen extends StatelessWidget {
  const PaymentHistoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment History')),
      body: StreamView(
        stream: Db.payments.where('userId', isEqualTo: uid).snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map(Payment.fromDoc).toList()
            ..sort(
              (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
                a.createdAt ?? DateTime(0),
              ),
            );
          if (list.isEmpty)
            return const EmptyState(
              icon: Icons.receipt_long,
              title: 'No payments yet',
            );
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final p = list[i];
              return Card(
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => p.status == 'pending'
                          ? PaymentStatusScreen(
                              paymentId: p.id,
                              checkoutUrl: p.checkoutUrl,
                            )
                          : ReceiptScreen(paymentId: p.id),
                    ),
                  ),
                  title: Text(
                    p.description,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.typeLabel} • ${p.methodLabel}\n${fmtDateTime(p.paidAt ?? p.createdAt)}\nTxn: ${p.id}',
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        peso(p.amount),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      StatusChip(p.status),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
