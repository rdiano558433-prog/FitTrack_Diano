import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatters.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/payment.dart';
import '../../models/membership_plan.dart';
import '../../providers/auth_provider.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import 'payment_status_screen.dart';

/// Checkout for memberships and paid bookings.
class CheckoutScreen extends StatefulWidget {
  final String type; // membership | service_booking | personal_training
  final String referenceId;
  final String title;
  final double amount;
  final MembershipPlan? plan;

  CheckoutScreen.plan({super.key, required MembershipPlan this.plan})
    : type = 'membership',
      referenceId = plan.id,
      title = plan.name,
      amount = plan.price;

  const CheckoutScreen.booking({
    super.key,
    required String bookingId,
    required bool pt,
    required this.title,
    required this.amount,
  }) : type = pt ? 'personal_training' : 'service_booking',
       referenceId = bookingId,
       plan = null;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _promo = TextEditingController();
  String _method = AppConfig.temporaryPayments ? 'temporary_demo' : 'gcash';
  double _discount = 0;
  String? _appliedCode;
  bool _busy = false;

  static const gatewayMethods = {
    'gcash': ('GCash', Icons.account_balance_wallet),
    'paymaya': ('Maya', Icons.account_balance_wallet_outlined),
    'card': ('Credit / Debit Card', Icons.credit_card),
    'bank': ('Online Banking (BPI / UBP)', Icons.account_balance),
    'qrph': ('QR Ph', Icons.qr_code),
  };

  static const temporaryMethod = {
    'temporary_demo': ('Temporary demo (no charge)', Icons.science_outlined),
  };

  @override
  void dispose() {
    _promo.dispose();
    super.dispose();
  }

  Future<void> _applyPromo() async {
    final code = _promo.text.trim().toUpperCase();
    if (code.isEmpty) return;
    final r = await runWithProgress(
      context,
      () => Api.validatePromo(code, widget.amount, widget.type),
    );
    if (r != null && mounted) {
      setState(() {
        _discount = (r['discount'] as num).toDouble();
        _appliedCode = r['code'];
      });
      showSnack(
        context,
        'Promo $code applied: −${peso(_discount)}',
        success: true,
      );
    }
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      if (AppConfig.temporaryPayments) {
        final user = context.read<AuthProvider>().user!;
        final now = DateTime.now();
        final paymentId = 'demo-${now.microsecondsSinceEpoch}';
        final payment = Payment(
          id: paymentId,
          userId: user.uid,
          memberName: user.fullName,
          type: widget.type,
          referenceId: widget.referenceId,
          description: widget.title,
          subtotal: widget.amount,
          discount: _discount,
          amount: (widget.amount - _discount)
              .clamp(0, double.infinity)
              .toDouble(),
          promoCode: _appliedCode,
          method: 'temporary_demo',
          status: 'demo',
          mode: 'temporary',
          receiptNo: 'DEMO-${now.millisecondsSinceEpoch}',
          paidAt: now,
          createdAt: now,
        );
        if (!mounted) return;
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PaymentStatusScreen(paymentId: paymentId, demoPayment: payment),
          ),
        );
      } else {
        final r = await Api.createCheckout(
          type: widget.type,
          referenceId: widget.referenceId,
          method: _method,
          promoCode: _appliedCode,
        );
        final url = Uri.parse(r['checkoutUrl']);
        final opened = await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
        if (!opened) {
          throw Exception('Could not open the PayMongo checkout page.');
        }
        if (!mounted) return;
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentStatusScreen(
              paymentId: r['paymentId'],
              checkoutUrl: r['checkoutUrl'],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final total = (widget.amount - _discount).clamp(0, double.infinity);
    final paymentMethods = AppConfig.temporaryPayments
        ? temporaryMethod
        : gatewayMethods;
    DateTime? start, end;
    if (widget.plan != null) {
      final now = DateTime.now();
      final base =
          user.hasActiveMembership &&
              user.membershipEnd != null &&
              user.membershipEnd!.isAfter(now)
          ? user.membershipEnd!
          : now;
      start = base;
      end = base.add(Duration(days: widget.plan!.durationDays));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Member',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InfoRow('Name', user.fullName),
                  InfoRow('Email', user.email),
                  InfoRow('Mobile', user.phone),
                  InfoRow('Member ID', user.memberId ?? '—'),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.plan != null ? 'Membership plan' : 'Booking',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InfoRow('Item', widget.title, bold: true),
                  if (widget.plan != null) ...[
                    InfoRow('Duration', widget.plan!.durationLabel),
                    InfoRow('Start date', fmtDate(start)),
                    InfoRow('End date', fmtDate(end)),
                  ],
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promo,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: 'Promo code',
                        suffixIcon: _appliedCode != null
                            ? const Icon(
                                Icons.check_circle,
                                color: AppColors.success,
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _applyPromo,
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader('Payment method'),
          Card(
            child: RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v!),
              child: Column(
                children: paymentMethods.entries
                    .map(
                      (e) => RadioListTile<String>(
                        value: e.key,
                        title: Text(e.value.$1),
                        secondary: Icon(e.value.$2, color: AppColors.navy),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow('Subtotal', peso(widget.amount)),
                  InfoRow(
                    'Discount',
                    _discount > 0 ? '−${peso(_discount)}' : peso(0),
                  ),
                  const Divider(),
                  InfoRow('Total', peso(total), bold: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppConfig.temporaryPayments
                ? 'Temporary demo only. No money will be collected, and this will not save or activate a payment, membership, or booking in Firebase.'
                : 'You will be redirected to PayMongo secure checkout (test mode). Your membership or booking activates only after PayMongo confirms the payment.',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.lock),
            onPressed: _busy ? null : _pay,
            label: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    AppConfig.temporaryPayments
                        ? 'SIMULATE (NO CHARGE)'
                        : 'PAY ${peso(total)}',
                  ),
          ),
        ],
      ),
    );
  }
}
