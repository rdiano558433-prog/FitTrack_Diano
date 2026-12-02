import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../models/attendance.dart';
import '../../models/payment.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import '../member/receipt_screen.dart';

class MemberDetailScreen extends StatelessWidget {
  final String uid;
  const MemberDetailScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    final isOwner = context.read<AuthProvider>().user!.role == UserRole.owner;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: const Text('Member Profile'), bottom: const TabBar(tabs: [Tab(text: 'Profile'), Tab(text: 'Payments'), Tab(text: 'Attendance')])),
        body: StreamView(
          stream: Db.users.doc(uid).snapshots(),
          builder: (context, doc) {
            final u = AppUser.fromDoc(doc);
            return TabBarView(children: [
              ListView(padding: const EdgeInsets.all(16), children: [
                Center(child: Avatar(url: u.photoUrl, name: u.fullName, radius: 44)),
                const SizedBox(height: 8),
                Center(child: Text(u.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                Center(child: StatusChip(u.active ? 'active account' : 'deactivated')),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      InfoRow('Member ID', u.memberId ?? '—', bold: true),
                      InfoRow('Email', u.email),
                      InfoRow('Mobile', u.phone),
                      InfoRow('Registered', fmtDate(u.createdAt)),
                      const Divider(),
                      InfoRow('Membership', u.membershipPlanName ?? 'None'),
                      InfoRow('Membership No.', u.membershipCode ?? '—'),
                      InfoRow('Status', titleCase(u.effectiveStatus)),
                      InfoRow('Start', fmtDate(u.membershipStart)),
                      InfoRow('Expiration', fmtDate(u.membershipEnd)),
                      if (u.effectiveStatus == 'active') InfoRow('Days remaining', '${daysRemaining(u.membershipEnd)}'),
                    ]),
                  ),
                ),
                if (isOwner) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: u.active ? AppColors.danger : AppColors.success),
                    icon: Icon(u.active ? Icons.block : Icons.check_circle),
                    label: Text(u.active ? 'DEACTIVATE ACCOUNT' : 'ACTIVATE ACCOUNT'),
                    onPressed: () async {
                      final ok = await confirmDialog(context, u.active ? 'Deactivate account?' : 'Activate account?',
                          u.active ? '${u.fullName} will be signed out and denied at check-in.' : '${u.fullName} will be able to sign in again.',
                          danger: u.active);
                      if (ok && context.mounted) await runWithProgress(context, () => Api.setUserActive(u.uid, !u.active), success: 'Account updated');
                    },
                  ),
                ],
              ]),
              StreamView(
                stream: Db.payments.where('userId', isEqualTo: uid).orderBy('createdAt', descending: true).snapshots(),
                builder: (context, snap) {
                  final list = snap.docs.map(Payment.fromDoc).toList();
                  if (list.isEmpty) return const EmptyState(icon: Icons.receipt_long, title: 'No payments');
                  return ListView(
                    children: list
                        .map((p) => ListTile(
                              title: Text(p.description),
                              subtitle: Text('${p.methodLabel} • ${fmtDateTime(p.paidAt ?? p.createdAt)}'),
                              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(peso(p.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                                StatusChip(p.status),
                              ]),
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptScreen(paymentId: p.id))),
                            ))
                        .toList(),
                  );
                },
              ),
              StreamView(
                stream: Db.attendance.where('userId', isEqualTo: uid).orderBy('checkInAt', descending: true).limit(100).snapshots(),
                builder: (context, snap) {
                  final list = snap.docs.map(Attendance.fromDoc).toList();
                  if (list.isEmpty) return const EmptyState(icon: Icons.how_to_reg, title: 'No check-ins yet');
                  return ListView(
                    children: list
                        .map((a) => ListTile(
                              leading: const Icon(Icons.how_to_reg, color: AppColors.success),
                              title: Text(fmtDate(a.checkInAt)),
                              subtitle: Text('Checked in ${fmtTime(a.checkInAt)} • by ${a.recordedByName}'),
                            ))
                        .toList(),
                  );
                },
              ),
            ]);
          },
        ),
      ),
    );
  }
}
