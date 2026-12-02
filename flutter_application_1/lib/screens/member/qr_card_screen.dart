import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/membership_qr_card.dart';

class QrCardScreen extends StatelessWidget {
  const QrCardScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Membership QR')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        MembershipQrCard(user: user),
        const SizedBox(height: 12),
        const Text('Show this QR code at the front desk to check in. Staff will verify your membership in real time.', textAlign: TextAlign.center),
      ]),
    );
  }
}
