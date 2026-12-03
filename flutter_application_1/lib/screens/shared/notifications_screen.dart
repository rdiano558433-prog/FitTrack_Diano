import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/app_notification.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../member/membership_plans_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static const icons = {
    'payment': Icons.payments,
    'booking': Icons.event_available,
    'cancellation': Icons.event_busy,
    'reminder': Icons.alarm,
    'membership': Icons.card_membership,
    'expiry': Icons.warning_amber,
    'announcement': Icons.campaign,
    'waitlist': Icons.hourglass_top,
  };

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              final q = await Db.notifications
                  .where('userId', isEqualTo: uid)
                  .get();
              final batch = Db.fs.batch();
              for (final d in q.docs.where((d) => d.data()['read'] == false)) {
                batch.update(d.reference, {'read': true});
              }
              await batch.commit();
            },
            child: const Text(
              'Mark all read',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: StreamView(
        stream: Db.notifications.where('userId', isEqualTo: uid).snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map(AppNotification.fromDoc).toList()
            ..sort(
              (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
                a.createdAt ?? DateTime(0),
              ),
            );
          if (list.isEmpty)
            return const EmptyState(
              icon: Icons.notifications_none,
              title: 'No notifications yet',
            );
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final n = list[i];
              return Dismissible(
                key: ValueKey(n.id),
                onDismissed: (_) => Db.notifications.doc(n.id).delete(),
                background: Container(color: AppColors.danger),
                child: ListTile(
                  tileColor: n.read
                      ? null
                      : AppColors.orange.withValues(alpha: 0.06),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.navy,
                    child: Icon(
                      icons[n.type] ?? Icons.notifications,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: n.read ? FontWeight.w500 : FontWeight.w800,
                    ),
                  ),
                  subtitle: Text('${n.body}\n${fmtDateTime(n.createdAt)}'),
                  isThreeLine: true,
                  onTap: () {
                    if (!n.read) {
                      Db.notifications.doc(n.id).update({'read': true});
                    }
                    if (n.type == 'expiry') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MembershipPlansScreen(),
                        ),
                      );
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
