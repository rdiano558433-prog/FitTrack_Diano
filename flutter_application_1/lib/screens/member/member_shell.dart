import 'package:material_ui/material_ui.dart';
import 'member_home_screen.dart';
import 'services_screen.dart';
import 'my_bookings_screen.dart';
import 'membership_screen.dart';
import '../shared/profile_screen.dart';

class MemberShell extends StatefulWidget {
  const MemberShell({super.key});
  @override
  State<MemberShell> createState() => MemberShellState();

  static MemberShellState? of(BuildContext context) => context.findAncestorStateOfType<MemberShellState>();
}

class MemberShellState extends State<MemberShell> {
  int index = 0;
  int servicesTab = 0;

  void goTo(int i, {int tab = 0}) => setState(() {
        index = i;
        servicesTab = tab;
      });

  @override
  Widget build(BuildContext context) {
    final pages = [
      const MemberHomeScreen(),
      ServicesScreen(key: ValueKey('svc$servicesTab'), initialTab: servicesTab),
      const MyBookingsScreen(),
      const MembershipScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => goTo(i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Services'),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Bookings'),
          NavigationDestination(icon: Icon(Icons.card_membership_outlined), selectedIcon: Icon(Icons.card_membership), label: 'Membership'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
