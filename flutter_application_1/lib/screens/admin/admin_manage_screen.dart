import 'package:material_ui/material_ui.dart';
import '../../core/theme.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import '../shared/profile_screen.dart';
import '../staff/checkins_screen.dart';
import '../staff/scan_screen.dart';
import 'coaches_admin_screen.dart';
import 'plans_admin_screen.dart';
import 'promotions_admin_screen.dart';
import 'schedules_admin_screen.dart';
import 'services_admin_screen.dart';

class AdminManageScreen extends StatelessWidget {
  const AdminManageScreen({super.key});

  Future<void> _broadcast(BuildContext context) async {
    final t = TextEditingController();
    final b = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Announcement to all members'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: t, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 8),
          TextField(controller: b, maxLines: 3, decoration: const InputDecoration(labelText: 'Message')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Send'))],
      ),
    );
    if (ok == true && context.mounted) {
      final r = await runWithProgress(context, () => Api.broadcast(t.text.trim(), b.text.trim()));
      if (r != null && context.mounted) {
        final sent = r['sent'] ?? 0;
        final pushSent = r['pushSent'] ?? 0;
        final pushFailed = r['pushFailed'] ?? 0;
        showSnack(
          context,
          pushFailed == 0
              ? 'Saved for $sent members; push sent to $pushSent devices.'
              : 'Saved for $sent members; push failed for $pushFailed devices.',
          success: pushFailed == 0,
          error: pushFailed != 0,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final items = <(IconData, String, String, VoidCallback)>[
      (Icons.card_membership, 'Membership Plans', 'Prices, durations, benefits', () => go(const PlansAdminScreen())),
      (Icons.fitness_center, 'Gym Services', 'Strength, cardio, functional…', () => go(const ServicesAdminScreen())),
      (Icons.calendar_month, 'Schedules', 'Sessions, coaches, capacity', () => go(const SchedulesAdminScreen())),
      (Icons.sports_gymnastics, 'Coaches & Staff', 'Trainers, front desk accounts', () => go(const CoachesAdminScreen())),
      (Icons.local_offer, 'Promotions', 'Promo codes & discounts', () => go(const PromotionsAdminScreen())),
      (Icons.qr_code_scanner, 'Scan Member QR', 'Front-desk check-in', () => go(const ScanScreen())),
      (Icons.how_to_reg, 'Attendance', 'Daily check-in records', () => go(const CheckinsScreen())),
      (Icons.campaign, 'Announcement', 'Notify all members', () => _broadcast(context)),
      (Icons.person, 'My Profile', 'Account & logout', () => go(const ProfileScreen())),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Gym')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: items
            .map((e) => Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: AppColors.orange.withValues(alpha: 0.12), child: Icon(e.$1, color: AppColors.orange)),
                    title: Text(e.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(e.$3),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: e.$4,
                  ),
                ))
            .toList(),
      ),
    );
  }
}
