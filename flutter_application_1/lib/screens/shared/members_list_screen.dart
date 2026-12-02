import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/app_user.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'member_detail_screen.dart';

class MembersListScreen extends StatefulWidget {
  const MembersListScreen({super.key});
  @override
  State<MembersListScreen> createState() => _MembersListScreenState();
}

class _MembersListScreenState extends State<MembersListScreen> {
  String _q = '';
  String _filter = 'all';
  static const filters = {'all': 'All', 'active': 'Active', 'expired': 'Expired', 'none': 'No plan', 'expiring': 'Expiring ≤7d', 'deactivated': 'Deactivated'};

  bool _match(AppUser u) {
    final q = _q.toLowerCase();
    if (q.isNotEmpty && !('${u.fullName} ${u.email} ${u.phone} ${u.memberId}'.toLowerCase().contains(q))) return false;
    final st = u.effectiveStatus;
    return switch (_filter) {
      'active' => st == 'active',
      'expired' => st == 'expired',
      'none' => st == 'none',
      'expiring' => st == 'active' && daysRemaining(u.membershipEnd) <= 7,
      'deactivated' => !u.active,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Members')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, email, phone, member ID'),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: filters.entries
                .map((e) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(label: Text(e.value), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = e.key)),
                    ))
                .toList(),
          ),
        ),
        Expanded(
          child: StreamView(
            stream: Db.users.where('role', isEqualTo: 'member').snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(AppUser.fromDoc).where(_match).toList()..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
              if (list.isEmpty) return const EmptyState(icon: Icons.people_outline, title: 'No members found');
              return ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final u = list[i];
                  return ListTile(
                    leading: Avatar(url: u.photoUrl, name: u.fullName),
                    title: Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${u.memberId ?? ''} • ${u.membershipPlanName ?? 'No plan'}${u.membershipEnd != null ? ' • exp ${fmtDate(u.membershipEnd)}' : ''}'),
                    trailing: StatusChip(u.active ? (u.effectiveStatus == 'none' ? 'inactive' : u.effectiveStatus) : 'deactivated'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MemberDetailScreen(uid: u.uid))),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
