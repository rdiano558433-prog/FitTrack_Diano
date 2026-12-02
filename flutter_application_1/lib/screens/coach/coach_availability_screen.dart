import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/coach.dart';
import '../../providers/auth_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

const weekdayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

class CoachAvailabilityScreen extends StatelessWidget {
  const CoachAvailabilityScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('My Trainer Profile')),
      body: StreamView(
        stream: Db.coaches.doc(uid).snapshots(),
        builder: (context, doc) {
          if (!doc.exists) return const EmptyState(icon: Icons.person_off, title: 'Coach profile not found', message: 'Ask the gym owner to set up your trainer profile.');
          return AvailabilityEditor(coach: Coach.fromDoc(doc), selfEdit: true);
        },
      ),
    );
  }
}

/// Weekly availability editor shared by coaches (self) and the owner.
class AvailabilityEditor extends StatefulWidget {
  final Coach coach;
  final bool selfEdit;
  const AvailabilityEditor({super.key, required this.coach, this.selfEdit = false});
  @override
  State<AvailabilityEditor> createState() => _AvailabilityEditorState();
}

class _AvailabilityEditorState extends State<AvailabilityEditor> {
  late Map<String, Set<int>> _av = widget.coach.availability.map((k, v) => MapEntry(k, v.toSet()));
  late final _bio = TextEditingController(text: widget.coach.bio);
  static final hours = List.generate(16, (i) => i + 6); // 6:00–21:00 starts

  @override
  void didUpdateWidget(covariant AvailabilityEditor old) {
    super.didUpdateWidget(old);
    if (old.coach.id != widget.coach.id) _av = widget.coach.availability.map((k, v) => MapEntry(k, v.toSet()));
  }

  Future<void> _save() async {
    final data = <String, dynamic>{
      'availability': _av.map((k, v) => MapEntry(k, (v.toList()..sort()))),
      'updatedAt': Db.now,
    };
    if (widget.selfEdit) data['bio'] = _bio.text.trim();
    await runWithProgress(context, () => Db.coaches.doc(widget.coach.id).update(data), success: 'Availability saved');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.coach;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (widget.selfEdit) ...[
        Row(children: [
          GestureDetector(
            onTap: () async {
              final url = await runWithProgress(context, () => CloudinaryService.pickAndUpload(folder: 'coaches'));
              if (url != null) {
                await Db.coaches.doc(c.id).update({'photoUrl': url, 'updatedAt': Db.now});
                await Db.users.doc(c.id).update({'photoUrl': url, 'updatedAt': Db.now});
              }
            },
            child: Stack(children: [
              NetImage(c.photoUrl, width: 80, height: 80, radius: BorderRadius.circular(14), placeholder: Icons.person),
              const Positioned(right: 4, bottom: 4, child: CircleAvatar(radius: 12, backgroundColor: AppColors.orange, child: Icon(Icons.camera_alt, size: 14, color: Colors.white))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              Text(c.specialization, style: const TextStyle(color: AppColors.orange)),
              Text('${peso(c.sessionPrice)} / session', style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _bio, maxLines: 3, decoration: const InputDecoration(labelText: 'Biography')),
      ],
      const SectionHeader('Weekly availability (1-hour personal training slots)'),
      ...List.generate(7, (d) {
        final key = '$d';
        final sel = _av[key] ?? <int>{};
        return Card(
          child: ExpansionTile(
            title: Text(weekdayNames[d], style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sel.isEmpty ? 'Unavailable' : (sel.toList()..sort()).map(hourLabel).join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: hours
                    .map((h) => FilterChip(
                          label: Text(hourLabel(h)),
                          selected: sel.contains(h),
                          onSelected: (on) => setState(() {
                            final s = _av.putIfAbsent(key, () => <int>{});
                            on ? s.add(h) : s.remove(h);
                          }),
                        ))
                    .toList(),
              ),
            ],
          ),
        );
      }),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: _save, child: const Text('SAVE AVAILABILITY')),
    ]);
  }
}
