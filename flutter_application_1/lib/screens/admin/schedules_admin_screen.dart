import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/formatters.dart';
import '../../models/coach.dart';
import '../../models/gym_service.dart';
import '../../models/schedule.dart';
import '../../services/db.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';
import '../coach/coach_schedules_screen.dart';

class SchedulesAdminScreen extends StatefulWidget {
  const SchedulesAdminScreen({super.key});
  @override
  State<SchedulesAdminScreen> createState() => _SchedulesAdminScreenState();
}

class _SchedulesAdminScreenState extends State<SchedulesAdminScreen> {
  DateTime _day = DateTime.now();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedules')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ScheduleEditScreen(initialDate: _day))),
        icon: const Icon(Icons.add),
        label: const Text('New session'),
      ),
      body: Column(children: [
        DaySelector(selected: _day, onChanged: (d) => setState(() => _day = d), days: 30),
        Expanded(
          child: StreamView(
            stream: Db.schedules.where('date', isEqualTo: dateKey(_day)).snapshots(),
            builder: (context, snap) {
              final list = snap.docs.map(Schedule.fromDoc).toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
              if (list.isEmpty) return const EmptyState(icon: Icons.event_busy, title: 'No sessions on this date');
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                children: list
                    .map((s) => Card(
                          child: ListTile(
                            title: Text(s.serviceName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text('${fmtHhmm(s.startTime)}–${fmtHhmm(s.endTime)} • ${s.coachName}\n${s.bookedCount}/${s.capacity} booked • ${s.waitlistCount} waitlisted • ${s.price > 0 ? peso(s.price) : 'Included'}'),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) async {
                                if (v == 'members') {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => ScheduleMembersScreen(schedule: s)));
                                } else if (v == 'edit') {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => ScheduleEditScreen(schedule: s)));
                                } else if (v == 'cancel') {
                                  if (await confirmDialog(context, 'Cancel session?', 'All ${s.bookedCount} booked members will be notified and paid bookings marked for refund.', danger: true, confirm: 'Cancel session') && context.mounted) {
                                    await runWithProgress(context, () => Api.cancelSchedule(s.id), success: 'Session cancelled');
                                  }
                                } else if (v == 'delete') {
                                  await runWithProgress(context, () => Db.schedules.doc(s.id).delete(), success: 'Session deleted');
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'members', child: Text('View members')),
                                if (s.status != 'cancelled') const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                if (s.status != 'cancelled') const PopupMenuItem(value: 'cancel', child: Text('Cancel session')),
                                if (s.bookedCount == 0 && s.waitlistCount == 0) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                              child: StatusChip(s.status == 'cancelled' ? 'cancelled' : s.isFull ? 'full' : 'open'),
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class ScheduleEditScreen extends StatefulWidget {
  final Schedule? schedule;
  final DateTime? initialDate;
  const ScheduleEditScreen({super.key, this.schedule, this.initialDate});
  @override
  State<ScheduleEditScreen> createState() => _ScheduleEditScreenState();
}

class _ScheduleEditScreenState extends State<ScheduleEditScreen> {
  final _form = GlobalKey<FormState>();
  late String? _serviceId = widget.schedule?.serviceId;
  late String? _coachId = widget.schedule?.coachId;
  late DateTime _date = widget.schedule?.startAt ?? widget.initialDate ?? DateTime.now();
  late TimeOfDay _start = widget.schedule != null ? _tod(widget.schedule!.startTime) : const TimeOfDay(hour: 7, minute: 0);
  late final _dur = TextEditingController(text: widget.schedule?.durationMinutes.toString() ?? '60');
  late final _cap = TextEditingController(text: widget.schedule?.capacity.toString() ?? '15');
  late final _price = TextEditingController(text: widget.schedule?.price.toStringAsFixed(0) ?? '0');
  int _repeatWeeks = 1;

  static TimeOfDay _tod(String hhmm) => TimeOfDay(hour: int.parse(hhmm.split(':')[0]), minute: int.parse(hhmm.split(':')[1]));
  static String _hhmm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  Future<void> _save(List<GymService> services, List<Coach> coaches) async {
    if (!_form.currentState!.validate()) return;
    final svc = services.firstWhere((s) => s.id == _serviceId);
    final coach = coaches.firstWhere((c) => c.id == _coachId);
    final dur = int.parse(_dur.text);
    final cap = int.parse(_cap.text);
    if (widget.schedule != null && cap < widget.schedule!.bookedCount) {
      showSnack(context, 'Capacity cannot be below the ${widget.schedule!.bookedCount} existing bookings.', error: true);
      return;
    }
    final startMin = _start.hour * 60 + _start.minute;
    if (startMin + dur > 24 * 60) {
      showSnack(context, 'Session must end before midnight.', error: true);
      return;
    }
    Map<String, dynamic> build(DateTime day) {
      // Manila is UTC+8 with no DST; store absolute instants.
      final startAt = DateTime.utc(day.year, day.month, day.day, _start.hour, _start.minute).subtract(const Duration(hours: 8));
      return {
        'serviceId': svc.id,
        'serviceName': svc.name,
        'coachId': coach.id,
        'coachName': coach.fullName,
        'date': dateKey(day),
        'startTime': _hhmm(startMin),
        'endTime': _hhmm(startMin + dur),
        'startAt': Timestamp.fromDate(startAt),
        'endAt': Timestamp.fromDate(startAt.add(Duration(minutes: dur))),
        'durationMinutes': dur,
        'price': double.parse(_price.text),
        'capacity': cap,
        'status': 'scheduled',
        'updatedAt': Db.now,
      };
    }

    final ok = await runWithProgress(context, () async {
      if (widget.schedule != null) {
        await Db.schedules.doc(widget.schedule!.id).update(build(_date));
      } else {
        final batch = Db.fs.batch();
        for (var w = 0; w < _repeatWeeks; w++) {
          batch.set(Db.schedules.doc(), {...build(_date.add(Duration(days: 7 * w))), 'bookedCount': 0, 'waitlistCount': 0, 'createdAt': Db.now});
        }
        await batch.commit();
      }
      return true;
    }, success: 'Schedule saved');
    if (ok == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.schedule == null ? 'New Session' : 'Edit Session')),
      body: StreamBuilder(
        stream: Db.services.where('active', isEqualTo: true).snapshots(),
        builder: (_, ss) => StreamBuilder(
          stream: Db.coaches.where('active', isEqualTo: true).snapshots(),
          builder: (_, cs) {
            if (!ss.hasData || !cs.hasData) return const LoadingView();
            final services = ss.data!.docs.map(GymService.fromDoc).toList();
            final coaches = cs.data!.docs.map(Coach.fromDoc).toList();
            if (_serviceId != null && !services.any((s) => s.id == _serviceId)) _serviceId = null;
            if (_coachId != null && !coaches.any((c) => c.id == _coachId)) _coachId = null;
            return Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                DropdownButtonFormField<String>(
                  initialValue: _serviceId,
                  decoration: const InputDecoration(labelText: 'Gym service'),
                  items: services.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                  validator: (v) => v == null ? 'Select a service' : null,
                  onChanged: (v) => setState(() {
                    _serviceId = v;
                    final s = services.firstWhere((x) => x.id == v);
                    if (widget.schedule == null) {
                      _dur.text = '${s.durationMinutes}';
                      _cap.text = '${s.defaultCapacity}';
                      _price.text = s.defaultPrice.toStringAsFixed(0);
                    }
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _coachId,
                  decoration: const InputDecoration(labelText: 'Coach'),
                  items: coaches.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.fullName} • ${c.specialization}'))).toList(),
                  validator: (v) => v == null ? (coaches.isEmpty ? 'Add a coach first' : 'Select a coach') : null,
                  onChanged: (v) => setState(() => _coachId = v),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: Text(fmtDate(_date)),
                  subtitle: const Text('Date'),
                  onTap: () async {
                    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
                    if (d != null) setState(() => _date = d);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule),
                  title: Text(_start.format(context)),
                  subtitle: const Text('Start time'),
                  onTap: () async {
                    final t = await showTimePicker(context: context, initialTime: _start);
                    if (t != null) setState(() => _start = t);
                  },
                ),
                Row(children: [
                  Expanded(child: TextFormField(controller: _dur, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minutes'), validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : '> 0')),
                  const SizedBox(width: 8),
                  Expanded(child: TextFormField(controller: _cap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Capacity'), validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : '> 0')),
                  const SizedBox(width: 8),
                  Expanded(child: TextFormField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price ₱'), validator: (v) => double.tryParse(v ?? '') == null ? 'Number' : null)),
                ]),
                if (widget.schedule == null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _repeatWeeks,
                    decoration: const InputDecoration(labelText: 'Repeat weekly'),
                    items: [1, 2, 4, 8, 12].map((w) => DropdownMenuItem(value: w, child: Text(w == 1 ? 'Does not repeat' : 'For $w weeks'))).toList(),
                    onChanged: (v) => setState(() => _repeatWeeks = v!),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(onPressed: () => _save(services, coaches), child: const Text('SAVE SESSION')),
              ]),
            );
          },
        ),
      ),
    );
  }
}
