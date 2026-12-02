import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import 'checkout_screen.dart';

/// Shown after a booking call. Paid bookings go straight to checkout.
Future<void> showBookingResult(BuildContext context,
    {required String bookingId, required String status, required double price, required bool pt, required String title}) async {
  if (status == 'pending_payment') {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CheckoutScreen.booking(bookingId: bookingId, pt: pt, title: title, amount: price)),
    );
    return;
  }
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      icon: Icon(status == 'waitlisted' ? Icons.hourglass_top : Icons.check_circle, color: status == 'waitlisted' ? AppColors.warning : AppColors.success, size: 56),
      title: Text(status == 'waitlisted' ? 'Added to Waitlist' : 'Booking Confirmed'),
      content: Text(status == 'waitlisted'
          ? 'You are on the waitlist for $title. We will notify you when a slot opens.'
          : 'Your booking for $title is confirmed.${price > 0 ? ' Paid ${peso(price)}.' : ''} See it in My Bookings.'),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
    ),
  );
}
