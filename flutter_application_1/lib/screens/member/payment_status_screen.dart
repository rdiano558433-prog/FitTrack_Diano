import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import 'receipt_screen.dart';

/// Shows local demo status or waits for the server to confirm a real payment.
class PaymentStatusScreen extends StatefulWidget {
  final String paymentId;
  final String? checkoutUrl;
  final Payment? demoPayment;
  const PaymentStatusScreen({
    super.key,
    required this.paymentId,
    this.checkoutUrl,
    this.demoPayment,
  });

  @override
  State<PaymentStatusScreen> createState() => _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends State<PaymentStatusScreen>
    with WidgetsBindingObserver {
  bool _verifying = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (widget.demoPayment == null) {
      WidgetsBinding.instance.addObserver(this);
      _poll = Timer.periodic(
        const Duration(seconds: 8),
        (_) => _verify(silent: true),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _verify(silent: true);
  }

  Future<void> _verify({bool silent = false}) async {
    if (widget.demoPayment != null || _verifying) return;
    _verifying = true;
    try {
      await Api.verifyPayment(widget.paymentId);
    } catch (e) {
      if (!silent && mounted) showSnack(context, e.toString(), error: true);
    } finally {
      _verifying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment Status')),
      body: widget.demoPayment != null
          ? _paymentView(widget.demoPayment!)
          : StreamView(
              stream: Db.payments.doc(widget.paymentId).snapshots(),
              builder: (context, doc) {
                final p = Payment.fromDoc(doc);
                if (p.status != 'pending') _poll?.cancel();
                return _paymentView(p);
              },
            ),
    );
  }

  Widget _paymentView(Payment p) {
    if (widget.demoPayment != null) {
      return _result(
        Icons.science_outlined,
        AppColors.warning,
        'Demo payment successful',
        'This is a local demo only. No money was collected or payment saved to Firebase. Any booking you already submitted remains pending; this does not activate a booking or membership.',
        [
          ElevatedButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => ReceiptScreen(paymentId: p.id, demoPayment: p),
              ),
            ),
            child: const Text('VIEW DEMO RECEIPT'),
          ),
          TextButton(
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
            child: const Text('Back to home'),
          ),
        ],
      );
    }

    switch (p.status) {
      case 'paid':
        return _result(
          Icons.check_circle,
          AppColors.success,
          'Payment Successful',
          p.type == 'membership'
              ? 'Your membership is now active. Your membership QR code is ready.'
              : 'Your booking is confirmed.',
          [
            ElevatedButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => ReceiptScreen(paymentId: p.id),
                ),
              ),
              child: const Text('VIEW RECEIPT'),
            ),
            TextButton(
              onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
              child: const Text('Back to home'),
            ),
          ],
        );
      case 'failed':
      case 'cancelled':
      case 'expired':
        return _result(
          Icons.cancel,
          AppColors.danger,
          'Payment ${p.status == 'failed' ? 'Failed' : 'Cancelled'}',
          'No membership or booking was activated. You can try again anytime.',
          [
            ElevatedButton(
              onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
              child: const Text('BACK TO HOME'),
            ),
          ],
        );
      default:
        return _result(
          Icons.hourglass_top,
          AppColors.warning,
          'Waiting for payment confirmation',
          'Complete the payment on the PayMongo page. This screen updates automatically once PayMongo confirms it.',
          [
            if (widget.checkoutUrl != null)
              ElevatedButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: const Text('OPEN PAYMONGO CHECKOUT'),
                onPressed: () => launchUrl(
                  Uri.parse(widget.checkoutUrl!),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            OutlinedButton(
              onPressed: () => _verify(),
              child: const Text('I HAVE PAID — CHECK STATUS'),
            ),
            TextButton(
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  'Cancel payment?',
                  'This cancels the pending checkout. Nothing will be activated.',
                  danger: true,
                  confirm: 'Cancel payment',
                );
                if (ok && mounted) {
                  await runWithProgress(context, () => Api.cancelPayment(p.id));
                }
              },
              child: const Text(
                'Cancel payment',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ],
          spinner: true,
        );
    }
  }

  Widget _result(
    IconData icon,
    Color color,
    String title,
    String msg,
    List<Widget> actions, {
    bool spinner = false,
  }) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, color: color, size: 96),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          msg,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
        if (spinner)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        const SizedBox(height: 24),
        ...actions.map(
          (a) => Padding(padding: const EdgeInsets.only(bottom: 8), child: a),
        ),
      ],
    ),
  );
}
