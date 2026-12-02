import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class ReceiptScreen extends StatelessWidget {
  final String paymentId;
  final Payment? demoPayment;
  const ReceiptScreen({super.key, required this.paymentId, this.demoPayment});

  String _text(Payment p) => [
    p.mode == 'temporary'
        ? 'FitTrack Temporary Demo Receipt — No charge'
        : 'FitTrack Official Receipt',
    'Receipt No: ${p.receiptNo ?? '—'}',
    'Transaction ID: ${p.id}',
    'Member: ${p.memberName}',
    'Item: ${p.description}',
    'Subtotal: ${peso(p.subtotal)}',
    'Discount: ${peso(p.discount)}',
    '${p.mode == 'temporary' ? 'Demo total' : 'Total Paid'}: ${peso(p.amount)}',
    'Method: ${p.methodLabel}',
    'Date: ${fmtDateTime(p.paidAt ?? p.createdAt)}',
    'Status: ${p.mode == 'temporary' ? 'DEMO ONLY — NOT PAID' : p.status.toUpperCase()}',
    if (p.mode == 'temporary') 'No payment was collected or saved to Firebase.',
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Receipt')),
      body: demoPayment != null
          ? _receiptContent(demoPayment!)
          : StreamView(
              stream: Db.payments.doc(paymentId).snapshots(),
              builder: (context, doc) => _receiptContent(Payment.fromDoc(doc)),
            ),
    );
  }

  Widget _receiptContent(Payment p) {
    final isDemo = p.mode == 'temporary';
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
                Text(
                  isDemo
                      ? 'Temporary demo receipt — no charge'
                      : 'Official Receipt',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                StatusChip(isDemo ? 'demo' : p.status),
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
                InfoRow(
                  'Mode',
                  isDemo
                      ? 'Local-only demo (no payment saved)'
                      : p.mode == 'live'
                      ? 'Live'
                      : 'PayMongo Test',
                ),
                const Divider(height: 28),
                InfoRow('Subtotal', peso(p.subtotal)),
                InfoRow(
                  'Discount${p.promoCode != null ? ' (${p.promoCode})' : ''}',
                  '−${peso(p.discount)}',
                ),
                InfoRow(
                  isDemo ? 'Demo total (not paid)' : 'Total',
                  peso(p.amount),
                  bold: true,
                ),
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
