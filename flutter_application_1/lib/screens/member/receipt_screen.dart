import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class ReceiptScreen extends StatelessWidget {
  final String paymentId;
  const ReceiptScreen({super.key, required this.paymentId});

  String _text(Payment p) => [
    'FitTrack Official Receipt',
    'Receipt No: ${p.receiptNo ?? '—'}',
    'Transaction ID: ${p.id}',
    'Member: ${p.memberName}',
    'Item: ${p.description}',
    'Subtotal: ${peso(p.subtotal)}',
    'Discount: ${peso(p.discount)}',
    'Total Paid: ${peso(p.amount)}',
    'Method: ${p.methodLabel}',
    'Date: ${fmtDateTime(p.paidAt ?? p.createdAt)}',
    'Status: ${p.status.toUpperCase()}',
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receipt')),
      body: StreamView(
        stream: Db.payments.doc(paymentId).snapshots(),
        builder: (context, doc) => _receiptContent(Payment.fromDoc(doc)),
      ),
    );
  }

  Widget _receiptContent(Payment p) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(
                  Icons.fitness_center,
                  color: AppColors.orange,
                  size: 40,
                ),
                const Text(
                  'FitTrack',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.navy,
                  ),
                ),
                const Text(
                  'Official Receipt',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                StatusChip(p.status),
                const Divider(height: 28),
                InfoRow('Receipt No.', p.receiptNo ?? '—', bold: true),
                InfoRow('Transaction ID', p.id),
                InfoRow('Member', p.memberName),
                InfoRow('Type', p.typeLabel),
                InfoRow('Item', p.description),
                if (p.membershipStart != null)
                  InfoRow(
                    'Valid',
                    '${fmtDate(p.membershipStart)} – ${fmtDate(p.membershipEnd)}',
                  ),
                InfoRow('Payment method', p.methodLabel),
                InfoRow('Date', fmtDateTime(p.paidAt ?? p.createdAt)),
                InfoRow('Mode', p.mode == 'live' ? 'Live' : 'Test Mode'),
                const Divider(height: 28),
                InfoRow('Subtotal', peso(p.subtotal)),
                InfoRow(
                  'Discount${p.promoCode != null ? ' (${p.promoCode})' : ''}',
                  '−${peso(p.discount)}',
                ),
                InfoRow('Total', peso(p.amount), bold: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.share),
          label: const Text('Share receipt'),
          onPressed: () =>
              SharePlus.instance.share(ShareParams(text: _text(p))),
        ),
      ],
    );
  }
}
