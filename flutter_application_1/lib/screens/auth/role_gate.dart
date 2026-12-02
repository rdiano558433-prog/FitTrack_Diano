import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../admin/admin_shell.dart';
import '../coach/coach_shell.dart';
import '../member/member_shell.dart';
import '../staff/staff_shell.dart';
import 'login_screen.dart';

/// Routes the signed-in user to the dashboard for their role. Users can
/// never reach another role's screens because the role comes from the
/// server-controlled `users/{uid}.role` field (protected by security rules).
class RoleGate extends StatelessWidget {
  const RoleGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    switch (auth.status) {
      case AuthStatus.loading:
        return const Scaffold(backgroundColor: AppColors.navy, body: Center(child: CircularProgressIndicator(color: AppColors.orange)));
      case AuthStatus.signedOut:
        return const LoginScreen();
      case AuthStatus.missingProfile:
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Your account profile could not be loaded.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: () => auth.signOut(), child: const Text('Back to login')),
              ]),
            ),
          ),
        );
      case AuthStatus.signedIn:
        switch (auth.user!.role) {
          case UserRole.owner:
            return const AdminShell();
          case UserRole.staff:
            return const StaffShell();
          case UserRole.coach:
            return const CoachShell();
          case UserRole.member:
            return const MemberShell();
        }
    }
  }
}
