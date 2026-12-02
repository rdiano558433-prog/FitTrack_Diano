import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/cloudinary_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../member/payment_history_screen.dart';
import '../member/qr_card_screen.dart';
import 'notifications_screen.dart';
import 'workout_logs_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _changePhoto(BuildContext context, AppUser u) async {
    final url = await runWithProgress(
      context,
      () => CloudinaryService.pickAndUpload(folder: 'members'),
    );
    if (url != null) {
      await Db.users.doc(u.uid).update({'photoUrl': url, 'updatedAt': Db.now});
      if (context.mounted)
        showSnack(context, 'Profile photo updated', success: true);
    }
  }

  Future<void> _edit(BuildContext context, AppUser u) async {
    final name = TextEditingController(text: u.fullName);
    final phone = TextEditingController(text: u.phone);
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit profile'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (v) =>
                    (v ?? '').trim().length < 3 ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phone,
                decoration: const InputDecoration(labelText: 'Mobile number'),
                keyboardType: TextInputType.phone,
                validator: (v) =>
                    RegExp(r'^(09\d{9}|\+639\d{9})$').hasMatch((v ?? '').trim())
                    ? null
                    : 'Invalid PH mobile number',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                form.currentState!.validate() ? Navigator.pop(c, true) : null,
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await runWithProgress(
        context,
        () => Db.users.doc(u.uid).update({
          'fullName': name.text.trim(),
          'phone': phone.text.trim(),
          'updatedAt': Db.now,
        }),
        success: 'Profile updated',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final u = auth.user;
    if (u == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const LoadingView(),
      );
    }
    final isMember = u.role == UserRole.member;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Stack(
              children: [
                Avatar(url: u.photoUrl, name: u.fullName, radius: 48),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.orange,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      icon: const Icon(Icons.camera_alt, color: Colors.white),
                      onPressed: () => _changePhoto(context, u),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              u.fullName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
          ),
          Center(child: StatusChip(u.role.name)),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow('Email', u.email),
                  InfoRow('Mobile', u.phone.isEmpty ? '—' : u.phone),
                  if (isMember) InfoRow('Member ID', u.memberId ?? '—'),
                  if (isMember)
                    InfoRow(
                      'Membership',
                      '${u.membershipPlanName ?? 'None'} (${u.effectiveStatus})',
                    ),
                  InfoRow('Joined', fmtDate(u.createdAt)),
                ],
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit),
                  title: const Text('Edit profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _edit(context, u),
                ),
                if (isMember) ...[
                  ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: const Text('Membership QR'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QrCardScreen()),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.monitor_weight_outlined),
                    title: const Text('Workout logs & progress'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkoutLogsScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long),
                    title: const Text('Payment history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PaymentHistoryScreen(),
                      ),
                    ),
                  ),
                ],
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifications'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_reset),
                  title: const Text('Change password'),
                  subtitle: const Text('Sends a reset link to your email'),
                  onTap: () => runWithProgress(
                    context,
                    () => AuthService.sendReset(u.email),
                    success: 'Password reset link sent to ${u.email}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.logout),
            label: const Text('LOG OUT'),
            onPressed: () async {
              if (await confirmDialog(
                context,
                'Log out?',
                'You will need to sign in again.',
                confirm: 'Log out',
              ))
                auth.signOut();
            },
          ),
        ],
      ),
    );
  }
}
