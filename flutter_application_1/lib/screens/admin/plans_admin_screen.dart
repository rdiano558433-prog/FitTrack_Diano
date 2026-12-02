import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/membership_plan.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class PlansAdminScreen extends StatelessWidget {
  const PlansAdminScreen({super.key});

  Future<void> _edit(BuildContext context, [MembershipPlan? p]) async {
    final name = TextEditingController(text: p?.name);
    final price = TextEditingController(text: p?.price.toStringAsFixed(0));
    final days = TextEditingController(text: p?.durationDays.toString());
    final desc = TextEditingController(text: p?.description);
    final benefits = TextEditingController(text: p?.benefits.join('\n'));
    final order = TextEditingController(text: (p?.sortOrder ?? 10).toString());
    bool active = p?.active ?? true;
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(p == null ? 'New plan' : 'Edit plan'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Plan name'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
                const SizedBox(height: 8),
                TextFormField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₱)'), validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter a price'),
                const SizedBox(height: 8),
                TextFormField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (days)'), validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter days'),
                const SizedBox(height: 8),
                TextFormField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 8),
                TextFormField(controller: benefits, maxLines: 4, decoration: const InputDecoration(labelText: 'Benefits (one per line)')),
                const SizedBox(height: 8),
                TextFormField(controller: order, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display order')),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active (visible to members)'), value: active, onChanged: (v) => set(() => active = v)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => form.currentState!.validate() ? Navigator.pop(d, true) : null, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final data = {
      'name': name.text.trim(),
      'price': double.parse(price.text),
      'durationDays': int.parse(days.text),
      'description': desc.text.trim(),
      'benefits': benefits.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      'sortOrder': int.tryParse(order.text) ?? 10,
      'active': active,
      'updatedAt': Db.now,
    };
    await runWithProgress(context, () => p == null ? Db.plans.add({...data, 'createdAt': Db.now}) : Db.plans.doc(p.id).update(data), success: 'Plan saved');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Membership Plans')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(context), icon: const Icon(Icons.add), label: const Text('New plan')),
      body: StreamView(
        stream: Db.plans.snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map(MembershipPlan.fromDoc).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          if (list.isEmpty) return const EmptyState(icon: Icons.card_membership, title: 'No plans yet');
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            children: list
                .map((p) => Card(
                      child: ListTile(
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${peso(p.price)} • ${p.durationLabel}\n${p.benefits.length} benefits'),
                        isThreeLine: true,
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          StatusChip(p.active ? 'active' : 'inactive'),
                          Switch(value: p.active, onChanged: (v) => Db.plans.doc(p.id).update({'active': v, 'updatedAt': Db.now})),
                        ]),
                        onTap: () => _edit(context, p),
                      ),
                    ))
                .toList(),
          );
        },
      ),
    );
  }
}
