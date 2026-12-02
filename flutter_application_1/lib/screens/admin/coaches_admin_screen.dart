import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/app_user.dart';
import '../../models/coach.dart';
import '../../models/gym_service.dart';
import '../../services/cloudinary_service.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import '../coach/coach_availability_screen.dart';

class CoachesAdminScreen extends StatelessWidget {
  const CoachesAdminScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: const Text('Coaches & Staff'), bottom: const TabBar(tabs: [Tab(text: 'Coaches'), Tab(text: 'Front Desk / Owners')])),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewAccountScreen())),
          icon: const Icon(Icons.person_add),
          label: const Text('New account'),
        ),
        body: TabBarView(children: [
          StreamView(
            stream: Db.coaches.snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(Coach.fromDoc).toList()..sort((a, b) => a.fullName.compareTo(b.fullName));
              if (list.isEmpty) return const EmptyState(icon: Icons.sports_gymnastics, title: 'No coaches yet', message: 'Tap “New account” to register a coach.');
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                children: list
                    .map((c) => Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(10),
                            leading: NetImage(c.photoUrl, width: 56, height: 56, radius: BorderRadius.circular(10), placeholder: Icons.person),
                            title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text('${c.specialization}\n${peso(c.sessionPrice)}/session • ${c.experienceYears} yrs'),
                            isThreeLine: true,
                            trailing: StatusChip(c.active ? 'active' : 'inactive'),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CoachEditScreen(coachId: c.id))),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          StreamView(
            stream: Db.users.where('role', whereIn: ['staff', 'owner']).snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(AppUser.fromDoc).toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                children: list
                    .map((u) => Card(
                          child: ListTile(
                            leading: Avatar(url: u.photoUrl, name: u.fullName),
                            title: Text(u.fullName),
                            subtitle: Text('${u.email} • ${titleCase(u.role.name)}'),
                            trailing: u.role == UserRole.staff
                                ? Switch(value: u.active, onChanged: (v) => runWithProgress(context, () => Api.setUserActive(u.uid, v)))
                                : const StatusChip('owner'),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
        ]),
      ),
    );
  }
}

class NewAccountScreen extends StatefulWidget {
  const NewAccountScreen({super.key});
  @override
  State<NewAccountScreen> createState() => _NewAccountScreenState();
}

class _NewAccountScreenState extends State<NewAccountScreen> {
  final _form = GlobalKey<FormState>();
  String _role = 'coach';
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  final _spec = TextEditingController();
  final _bio = TextEditingController();
  final _exp = TextEditingController(text: '1');
  final _price = TextEditingController(text: '800');
  String? _photo;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final r = await runWithProgress(context, () => Api.createStaffAccount({
          'role': _role,
          'fullName': _name.text.trim(),
          'email': _email.text.trim(),
          'phone': _phone.text.trim(),
          'password': _pass.text,
          'photoUrl': _photo,
          if (_role == 'coach') ...{
            'specialization': _spec.text.trim(),
            'bio': _bio.text.trim(),
            'experienceYears': int.tryParse(_exp.text) ?? 0,
            'sessionPrice': double.tryParse(_price.text) ?? 0,
          },
        }), success: 'Account created');
    if (r != null && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Staff Account')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'coach', label: Text('Coach')), ButtonSegment(value: 'staff', label: Text('Front desk')), ButtonSegment(value: 'owner', label: Text('Owner'))],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: () async {
                final url = await runWithProgress(context, () => CloudinaryService.pickAndUpload(folder: _role == 'coach' ? 'coaches' : 'staff'));
                if (url != null) setState(() => _photo = url);
              },
              child: Column(children: [
                NetImage(_photo, width: 96, height: 96, radius: BorderRadius.circular(16), placeholder: Icons.add_a_photo),
                const SizedBox(height: 4),
                const Text('Upload photo (Cloudinary)', style: TextStyle(fontSize: 12)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Full name'), validator: (v) => (v ?? '').trim().length < 3 ? 'Required' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email'), validator: (v) => (v ?? '').contains('@') ? null : 'Valid email required'),
          const SizedBox(height: 12),
          TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number')),
          const SizedBox(height: 12),
          TextFormField(controller: _pass, decoration: const InputDecoration(labelText: 'Temporary password'), validator: (v) => (v ?? '').length < 8 ? 'At least 8 characters' : null),
          if (_role == 'coach') ...[
            const SizedBox(height: 12),
            TextFormField(controller: _spec, decoration: const InputDecoration(labelText: 'Specialization (e.g. Strength & Conditioning)'), validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _bio, maxLines: 3, decoration: const InputDecoration(labelText: 'Biography')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextFormField(controller: _exp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Years experience'))),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PT price / session (₱)'), validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Required')),
            ]),
          ],
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _save, child: const Text('CREATE ACCOUNT')),
        ]),
      ),
    );
  }
}

class CoachEditScreen extends StatefulWidget {
  final String coachId;
  const CoachEditScreen({super.key, required this.coachId});
  @override
  State<CoachEditScreen> createState() => _CoachEditScreenState();
}

class _CoachEditScreenState extends State<CoachEditScreen> {
  Future<void> _editProfile(Coach c, List<GymService> services) async {
    final spec = TextEditingController(text: c.specialization);
    final bio = TextEditingController(text: c.bio);
    final exp = TextEditingController(text: '${c.experienceYears}');
    final price = TextEditingController(text: c.sessionPrice.toStringAsFixed(0));
    final selected = c.serviceIds.toSet();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text('Edit ${c.fullName}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: spec, decoration: const InputDecoration(labelText: 'Specialization')),
              const SizedBox(height: 8),
              TextField(controller: bio, maxLines: 3, decoration: const InputDecoration(labelText: 'Biography')),
              const SizedBox(height: 8),
              TextField(controller: exp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Years experience')),
              const SizedBox(height: 8),
              TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PT price / session (₱)')),
              const SizedBox(height: 12),
              const Text('Assigned services', style: TextStyle(fontWeight: FontWeight.w700)),
              Wrap(
                spacing: 6,
                children: services
                    .map((s) => FilterChip(label: Text(s.name), selected: selected.contains(s.id), onSelected: (v) => set(() => v ? selected.add(s.id) : selected.remove(s.id))))
                    .toList(),
              ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok == true && mounted) {
      await runWithProgress(context, () => Db.coaches.doc(c.id).update({
            'specialization': spec.text.trim(),
            'bio': bio.text.trim(),
            'experienceYears': int.tryParse(exp.text) ?? c.experienceYears,
            'sessionPrice': double.tryParse(price.text) ?? c.sessionPrice,
            'serviceIds': selected.toList(),
            'updatedAt': Db.now,
          }), success: 'Coach updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Db.services.snapshots(),
      builder: (_, ss) => Scaffold(
        appBar: AppBar(title: const Text('Coach Profile')),
        body: StreamView(
          stream: Db.coaches.doc(widget.coachId).snapshots(),
          builder: (context, doc) {
            final c = Coach.fromDoc(doc);
            final services = ss.hasData ? ss.data!.docs.map(GymService.fromDoc).toList() : <GymService>[];
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(children: [
                  GestureDetector(
                    onTap: () async {
                      final url = await runWithProgress(context, () => CloudinaryService.pickAndUpload(folder: 'coaches'));
                      if (url != null) {
                        await Db.coaches.doc(c.id).update({'photoUrl': url, 'updatedAt': Db.now});
                        await Db.users.doc(c.id).update({'photoUrl': url, 'updatedAt': Db.now});
                      }
                    },
                    child: NetImage(c.photoUrl, width: 84, height: 84, radius: BorderRadius.circular(14), placeholder: Icons.add_a_photo),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      Text(c.specialization),
                      Text('${peso(c.sessionPrice)}/session • ${c.experienceYears} yrs', style: const TextStyle(fontSize: 12)),
                      Text(services.where((s) => c.serviceIds.contains(s.id)).map((s) => s.name).join(', '), style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                  Column(children: [
                    IconButton(icon: const Icon(Icons.edit), onPressed: () => _editProfile(c, services)),
                    Switch(value: c.active, onChanged: (v) => runWithProgress(context, () => Api.setUserActive(c.id, v))),
                  ]),
                ]),
              ),
              Expanded(child: AvailabilityEditor(coach: c)),
            ]);
          },
        ),
      ),
    );
  }
}
