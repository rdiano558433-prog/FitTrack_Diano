import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/coach.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import 'booking_result.dart';

class TrainerDetailScreen extends StatefulWidget {
  final String coachId;
  const TrainerDetailScreen({super.key, required this.coachId});
  @override
  State<TrainerDetailScreen> createState() => _TrainerDetailScreenState();
}

class _TrainerDetailScreenState extends State<TrainerDetailScreen> {
  DateTime _day = DateTime.now();
  int? _hour;
  String _type = 'Strength Training';
  final _notes = TextEditingController();
  static const types = [
    'Strength Training',
    'Weight Loss Program',
    'Muscle Building',
    'Functional Fitness',
    'Cardio Conditioning',
    'General Fitness',
  ];

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _book(Coach c) async {
    if (_hour == null) return;
    final date = dateKey(_day);
    final ok = await confirmDialog(
      context,
      'Confirm trainer booking',
      '${c.fullName}\n${fmtDate(_day)} • ${hourLabel(_hour!)}–${hourLabel(_hour! + 1)}\n$_type\nFee: ${peso(c.sessionPrice)}',
      confirm: 'Book Trainer',
    );
    if (!ok || !mounted) return;
    final r = await runWithProgress(
      context,
      () => Api.bookTrainer(
        coachId: c.id,
        date: date,
        hour: _hour!,
        trainingType: _type,
        notes: _notes.text.trim(),
      ),
    );
    if (r != null && mounted) {
      setState(() => _hour = null);
      await showBookingResult(
        context,
        bookingId: r['bookingId'],
        status: r['status'],
        price: (r['price'] as num).toDouble(),
        pt: true,
        title: 'Personal training with ${c.fullName}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Trainer')),
      body: StreamView(
        stream: Db.coaches.doc(widget.coachId).snapshots(),
        builder: (context, doc) {
          final c = Coach.fromDoc(doc);
          final date = dateKey(_day);
          final now = DateTime.now();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  NetImage(
                    c.photoUrl,
                    width: 100,
                    height: 100,
                    radius: BorderRadius.circular(16),
                    placeholder: Icons.person,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.fullName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          c.specialization,
                          style: const TextStyle(
                            color: AppColors.orange,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${c.experienceYears} years experience',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        Text(
                          '${peso(c.sessionPrice)} / 60-min session',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(c.bio.isEmpty ? 'No biography provided.' : c.bio),
              const SectionHeader('Choose a date'),
              DaySelector(
                selected: _day,
                onChanged: (d) => setState(() {
                  _day = d;
                  _hour = null;
                }),
              ),
              const SectionHeader('Available times'),
              StreamBuilder(
                stream: Db.ptSlots
                    .where('coachId', isEqualTo: c.id)
                    .snapshots(),
                builder: (_, s) {
                  if (s.hasError) return ErrorView(s.error!);
                  if (!s.hasData) return const LoadingView();
                  final taken = s.data!.docs
                      .where(
                        (doc) =>
                            doc.data()['date'] == date &&
                            doc.data()['active'] == true,
                      )
                      .map((d) => (d['hour'] as num).toInt())
                      .toSet();
                  final hours = c
                      .hoursFor(_day)
                      .where(
                        (h) => DateTime(
                          _day.year,
                          _day.month,
                          _day.day,
                          h,
                        ).isAfter(now.add(const Duration(hours: 1))),
                      )
                      .toList();
                  if (hours.isEmpty)
                    return const Text(
                      'No available times on this date.',
                      style: TextStyle(color: AppColors.muted),
                    );
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: hours.map((h) {
                      final isTaken = taken.contains(h);
                      return ChoiceChip(
                        label: Text(
                          isTaken ? '${hourLabel(h)} • Booked' : hourLabel(h),
                        ),
                        selected: _hour == h,
                        selectedColor: AppColors.orange,
                        labelStyle: TextStyle(
                          color: _hour == h ? Colors.white : null,
                        ),
                        onSelected: isTaken
                            ? null
                            : (_) => setState(() => _hour = h),
                      );
                    }).toList(),
                  );
                },
              ),
              const SectionHeader('Training session'),
              DropdownButtonFormField<String>(
                initialValue: _type,
                items: types
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) => setState(() => _type = v!),
                decoration: const InputDecoration(labelText: 'Session type'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes for trainer (optional)',
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _hour == null || user.role.name != 'member'
                    ? null
                    : () => _book(c),
                child: Text(
                  _hour == null
                      ? 'SELECT A TIME'
                      : 'BOOK TRAINER • ${hourLabel(_hour!)}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
