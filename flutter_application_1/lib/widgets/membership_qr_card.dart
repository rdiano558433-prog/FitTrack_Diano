import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/app_user.dart';
import 'common.dart';

/// Digital membership card. The QR encodes `FITTRACK:<uid>:<memberId>`
/// which the staff scanner verifies against the live Firestore record.
class MembershipQrCard extends StatelessWidget {
  final AppUser user;
  const MembershipQrCard({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final active = user.hasActiveMembership;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.navy, AppColors.navyLight], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.fitness_center, color: AppColors.orange),
          const SizedBox(width: 8),
          const Text('FitTrack', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
          const Spacer(),
          StatusChip(user.effectiveStatus == 'none' ? 'inactive' : user.effectiveStatus),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Stack(alignment: Alignment.center, children: [
            QrImageView(data: user.qrPayload, size: 200, eyeStyle: const QrEyeStyle(color: AppColors.navy, eyeShape: QrEyeShape.square)),
            if (!active)
              Container(
                width: 200,
                height: 200,
                color: Colors.white.withValues(alpha: 0.85),
                alignment: Alignment.center,
                child: const Text('NOT VALID\nfor check-in', textAlign: TextAlign.center, style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w900, fontSize: 18)),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(user.fullName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Member ID: ${user.memberId ?? '—'}', style: const TextStyle(color: Colors.white70)),
        const Divider(color: Colors.white24, height: 24),
        _row('Plan', user.membershipPlanName ?? 'No active plan'),
        _row('Membership No.', user.membershipCode ?? '—'),
        _row('Expires', fmtDate(user.membershipEnd)),
      ]),
    );
  }

  Widget _row(String l, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(l, style: const TextStyle(color: Colors.white60)),
          const Spacer(),
          Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
      );
}
