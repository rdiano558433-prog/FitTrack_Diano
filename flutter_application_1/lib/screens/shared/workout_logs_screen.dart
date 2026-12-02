import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/workout_log.dart';
import '../../providers/auth_provider.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

class WorkoutLogsScreen extends StatelessWidget {
  const WorkoutLogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout Logs')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Log workout'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => WorkoutEditScreen(uid: uid)),
        ),
      ),
      body: StreamView(
        stream: Db.workoutLogs.where('userId', isEqualTo: uid).snapshots(),
        builder: (context, snap) {
          final logs = snap.docs.map(WorkoutLog.fromDoc).toList()
            ..sort((a, b) => b.date.compareTo(a.date));
          if (logs.isEmpty)
            return const EmptyState(
              icon: Icons.fitness_center,
              title: 'No workouts logged',
              message: 'Track your training sessions and body measurements.',
            );
          final weights = logs
              .where((l) => l.weightKg != null)
              .toList()
              .reversed
              .toList();
          final now = DateTime.now();
          final weekly = List.generate(8, (i) {
            final start = DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(Duration(days: now.weekday - 1 + 7 * (7 - i)));
            final end = start.add(const Duration(days: 7));
            return logs
                .where((l) => !l.date.isBefore(start) && l.date.isBefore(end))
                .fold<int>(0, (s, l) => s + l.durationMinutes);
          });
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Workouts',
                      value: '${logs.length}',
                      icon: Icons.fitness_center,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatCard(
                      label: 'Total minutes',
                      value:
                          '${logs.fold<int>(0, (s, l) => s + l.durationMinutes)}',
                      icon: Icons.timer,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              const SectionHeader('Training minutes (last 8 weeks)'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
                  child: SizedBox(
                    height: 180,
                    child: BarChart(
                      BarChartData(
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(),
                          rightTitles: const AxisTitles(),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (v, _) => Text(
                                v.toInt() == 7 ? 'Now' : '-${7 - v.toInt()}w',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                        ),
                        barGroups: List.generate(
                          8,
                          (i) => BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: weekly[i].toDouble(),
                                color: AppColors.orange,
                                width: 16,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (weights.length >= 2) ...[
                const SectionHeader('Body weight progress (kg)'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
                    child: SizedBox(
                      height: 180,
                      child: LineChart(
                        LineChartData(
                          gridData: const FlGridData(
                            show: true,
                            drawVerticalLine: false,
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(),
                            rightTitles: const AxisTitles(),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: 1,
                                getTitlesWidget: (v, _) {
                                  final i = v.toInt();
                                  if (i < 0 ||
                                      i >= weights.length ||
                                      v != i.toDouble())
                                    return const SizedBox.shrink();
                                  return Text(
                                    '${weights[i].date.month}/${weights[i].date.day}',
                                    style: const TextStyle(fontSize: 10),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: [
                                for (var i = 0; i < weights.length; i++)
                                  FlSpot(i.toDouble(), weights[i].weightKg!),
                              ],
                              isCurved: true,
                              color: AppColors.navy,
                              barWidth: 3,
                              dotData: const FlDotData(show: true),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SectionHeader('History'),
              ...logs.map(
                (l) => Card(
                  child: ListTile(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WorkoutEditScreen(uid: uid, log: l),
                      ),
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.navy,
                      child: Icon(
                        Icons.fitness_center,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      l.workoutName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${fmtDate(l.date)} • ${l.durationMinutes} min${l.weightKg != null ? ' • ${l.weightKg} kg' : ''}\n${l.exercises}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class WorkoutEditScreen extends StatefulWidget {
  final String uid;
  final WorkoutLog? log;
  const WorkoutEditScreen({super.key, required this.uid, this.log});
  @override
  State<WorkoutEditScreen> createState() => _WorkoutEditScreenState();
}

class _WorkoutEditScreenState extends State<WorkoutEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.log?.workoutName);
  late final _ex = TextEditingController(text: widget.log?.exercises);
  late final _dur = TextEditingController(
    text: widget.log?.durationMinutes.toString(),
  );
  late final _notes = TextEditingController(text: widget.log?.notes);
  late final _weight = TextEditingController(
    text: widget.log?.weightKg?.toString(),
  );
  late final _fat = TextEditingController(
    text: widget.log?.bodyFatPct?.toString(),
  );
  late final _waist = TextEditingController(
    text: widget.log?.waistCm?.toString(),
  );
  late DateTime _date = widget.log?.date ?? DateTime.now();

  double? _num(TextEditingController c) =>
      c.text.trim().isEmpty ? null : double.tryParse(c.text.trim());

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final log = WorkoutLog(
      id: widget.log?.id,
      userId: widget.uid,
      workoutName: _name.text.trim(),
      date: _date,
      exercises: _ex.text.trim(),
      durationMinutes: int.parse(_dur.text.trim()),
      notes: _notes.text.trim(),
      weightKg: _num(_weight),
      bodyFatPct: _num(_fat),
      waistCm: _num(_waist),
    );
    final r = await runWithProgress(context, () async {
      if (widget.log?.id == null) {
        await Db.workoutLogs.add({...log.toMap(), 'createdAt': Db.now});
      } else {
        await Db.workoutLogs.doc(widget.log!.id).update(log.toMap());
      }
      return true;
    }, success: 'Workout saved');
    if (r == true && mounted) Navigator.pop(context);
  }

  String? _optNum(String? v) =>
      (v ?? '').trim().isEmpty || double.tryParse(v!.trim()) != null
      ? null
      : 'Enter a number';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.log == null ? 'Log Workout' : 'Edit Workout'),
        actions: [
          if (widget.log?.id != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await confirmDialog(
                  context,
                  'Delete workout?',
                  'This cannot be undone.',
                  danger: true,
                  confirm: 'Delete',
                )) {
                  await Db.workoutLogs.doc(widget.log!.id).delete();
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Workout name (e.g. Leg Day)',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: Text(fmtDate(_date)),
              subtitle: const Text('Workout date'),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
            TextFormField(
              controller: _ex,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Exercises (e.g. Squat 5x5 @ 80kg)',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dur,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duration (minutes)',
              ),
              validator: (v) => (int.tryParse((v ?? '').trim()) ?? 0) > 0
                  ? null
                  : 'Enter minutes',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SectionHeader('Body measurements (optional)'),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                    validator: _optNum,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _fat,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Body fat %'),
                    validator: _optNum,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _waist,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Waist (cm)'),
                    validator: _optNum,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: _save, child: const Text('SAVE WORKOUT')),
          ],
        ),
      ),
    );
  }
}
