import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/gym_service.dart';
import '../../services/cloudinary_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class ServicesAdminScreen extends StatelessWidget {
  const ServicesAdminScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gym Services')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ServiceEditScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New service'),
      ),
      body: StreamView(
        stream: Db.services.snapshots(),
        builder: (context, snap) {
          final list = snap.docs.map(GymService.fromDoc).toList()..sort((a, b) => a.name.compareTo(b.name));
          if (list.isEmpty) return const EmptyState(icon: Icons.fitness_center, title: 'No services yet');
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            children: list
                .map((g) => Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(10),
                        leading: NetImage(g.imageUrl, width: 64, height: 64, radius: BorderRadius.circular(10)),
                        title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${g.durationMinutes} min • cap ${g.defaultCapacity} • ${g.defaultPrice > 0 ? peso(g.defaultPrice) : 'Included'}'),
                        trailing: StatusChip(g.active ? 'active' : 'inactive'),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceEditScreen(service: g))),
                      ),
                    ))
                .toList(),
          );
        },
      ),
    );
  }
}

class ServiceEditScreen extends StatefulWidget {
  final GymService? service;
  const ServiceEditScreen({super.key, this.service});
  @override
  State<ServiceEditScreen> createState() => _ServiceEditScreenState();
}

class _ServiceEditScreenState extends State<ServiceEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.service?.name);
  late final _desc = TextEditingController(text: widget.service?.description);
  late final _price = TextEditingController(text: widget.service?.defaultPrice.toStringAsFixed(0) ?? '0');
  late final _cap = TextEditingController(text: widget.service?.defaultCapacity.toString() ?? '15');
  late final _dur = TextEditingController(text: widget.service?.durationMinutes.toString() ?? '60');
  late String? _image = widget.service?.imageUrl;
  late bool _active = widget.service?.active ?? true;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final data = {
      'name': _name.text.trim(),
      'description': _desc.text.trim(),
      'imageUrl': _image,
      'defaultPrice': double.parse(_price.text),
      'defaultCapacity': int.parse(_cap.text),
      'durationMinutes': int.parse(_dur.text),
      'active': _active,
      'updatedAt': Db.now,
    };
    final ok = await runWithProgress(context, () async {
      if (widget.service == null) {
        await Db.services.add({...data, 'createdAt': Db.now});
      } else {
        await Db.services.doc(widget.service!.id).update(data);
      }
      return true;
    }, success: 'Service saved');
    if (ok == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.service == null ? 'New Service' : 'Edit Service')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          GestureDetector(
            onTap: () async {
              final url = await runWithProgress(context, () => CloudinaryService.pickAndUpload(folder: 'services'));
              if (url != null) setState(() => _image = url);
            },
            child: Stack(children: [
              NetImage(_image, height: 180, width: double.infinity, radius: BorderRadius.circular(14)),
              Positioned(
                right: 8,
                bottom: 8,
                child: Chip(avatar: const Icon(Icons.cloud_upload, size: 18), label: Text(_image == null ? 'Upload image' : 'Change image')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Service name'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextFormField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₱, 0 = included)'), validator: (v) => double.tryParse(v ?? '') == null ? 'Number' : null)),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: _cap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Capacity'), validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : '> 0')),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: _dur, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minutes'), validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : '> 0')),
          ]),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _save, child: const Text('SAVE SERVICE')),
        ]),
      ),
    );
  }
}
