import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/promotion.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class PromotionsAdminScreen extends StatelessWidget {
  const PromotionsAdminScreen({super.key});

  Future<void> _edit(BuildContext context, [Promotion? p]) async {
    final code = TextEditingController(text: p?.code);
    final desc = TextEditingController(text: p?.description);
    final value = TextEditingController(text: p?.discountValue.toStringAsFixed(0));
    final limit = TextEditingController(text: (p?.usageLimit ?? 0).toString());
    String type = p?.discountType ?? 'percent';
    String applies = p?.appliesTo ?? 'all';
    DateTime? expires = p?.expiresAt;
    bool active = p?.active ?? true;
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(p == null ? 'New promotion' : 'Edit ${p.code}'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: code,
                  enabled: p == null,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Promo code (e.g. NEWYEAR20)'),
                  validator: (v) => RegExp(r'^[A-Z0-9]{3,20}$').hasMatch((v ?? '').trim().toUpperCase()) ? null : '3–20 letters/numbers',
                ),
                const SizedBox(height: 8),
                TextFormField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Discount type'),
                  items: const [DropdownMenuItem(value: 'percent', child: Text('Percentage (%)')), DropdownMenuItem(value: 'fixed', child: Text('Fixed amount (₱)'))],
                  onChanged: (v) => set(() => type = v!),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: type == 'percent' ? 'Percent off' : 'Amount off (₱)'),
                  validator: (v) {
                    final n = double.tryParse(v ?? '') ?? 0;
                    if (n <= 0) return 'Enter a value';
                    if (type == 'percent' && n > 100) return 'Max 100%';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: applies,
                  decoration: const InputDecoration(labelText: 'Applies to'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Everything')),
                    DropdownMenuItem(value: 'membership', child: Text('Memberships')),
                    DropdownMenuItem(value: 'service_booking', child: Text('Gym sessions')),
                    DropdownMenuItem(value: 'personal_training', child: Text('Personal training')),
                  ],
                  onChanged: (v) => set(() => applies = v!),
                ),
                const SizedBox(height: 8),
                TextFormField(controller: limit, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Usage limit (0 = unlimited)')),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(expires == null ? 'No expiration' : 'Expires ${fmtDate(expires)}'),
                  trailing: const Icon(Icons.event),
                  onTap: () async {
                    final x = await showDatePicker(context: d, initialDate: expires ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime(2035));
                    if (x != null) set(() => expires = DateTime(x.year, x.month, x.day, 23, 59, 59));
                  },
                ),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: active, onChanged: (v) => set(() => active = v)),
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
    final id = code.text.trim().toUpperCase();
    final data = {
      'code': id,
      'description': desc.text.trim(),
      'discountType': type,
      'discountValue': double.parse(value.text),
      'appliesTo': applies,
      'usageLimit': int.tryParse(limit.text) ?? 0,
      'expiresAt': expires == null ? null : Timestamp.fromDate(expires!),
      'active': active,
      'updatedAt': Db.now,
    };
    await runWithProgress(context, () async {
      if (p == null) {
        final existing = await Db.promotions.doc(id).get();
        if (existing.exists) throw Exception('Promo code $id already exists.');
        await Db.promotions.doc(id).set({...data, 'usedCount': 0, 'createdAt': Db.now});
      } else {
        await Db.promotions.doc(id).update(data);
      }
    }, success: 'Promotion saved');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Promotions')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(context), icon: const Icon(Icons.add), label: const Text('New promo')),
      body: StreamView(
        stream: Db.promotions.snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map(Promotion.fromDoc).toList()..sort((a, b) => a.code.compareTo(b.code));
          if (list.isEmpty) return const EmptyState(icon: Icons.local_offer, title: 'No promotions yet');
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            children: list
                .map((p) => Card(
                      child: ListTile(
                        title: Text(p.code, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
                        subtitle: Text('${p.discountType == 'percent' ? '${p.discountValue.toStringAsFixed(0)}% off' : '${peso(p.discountValue)} off'} • ${titleCase(p.appliesTo)}\n'
                            'Used ${p.usedCount}${p.usageLimit > 0 ? '/${p.usageLimit}' : ''} • ${p.expiresAt == null ? 'No expiry' : 'Expires ${fmtDate(p.expiresAt)}'}'),
                        isThreeLine: true,
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          StatusChip(p.isExpired ? 'expired' : p.active ? 'active' : 'inactive'),
                          Switch(value: p.active, onChanged: (v) => Db.promotions.doc(p.code).update({'active': v, 'updatedAt': Db.now})),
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
