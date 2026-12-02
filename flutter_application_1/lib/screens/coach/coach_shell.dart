import 'package:material_ui/material_ui.dart';
import '../shared/profile_screen.dart';
import 'coach_availability_screen.dart';
import 'coach_home_screen.dart';
import 'coach_pt_screen.dart';
import 'coach_schedules_screen.dart';

class CoachShell extends StatefulWidget {
  const CoachShell({super.key});
  @override
  State<CoachShell> createState() => _CoachShellState();
}

class _CoachShellState extends State<CoachShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _i, children: const [CoachHomeScreen(), CoachSchedulesScreen(), CoachPtScreen(), CoachAvailabilityScreen(), ProfileScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() => _i = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Classes'),
          NavigationDestination(icon: Icon(Icons.sports_gymnastics), label: 'PT'),
          NavigationDestination(icon: Icon(Icons.schedule), label: 'Availability'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
