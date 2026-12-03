import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/models/app_user.dart';
import 'package:flutter_application_1/screens/auth/login_screen.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/widgets/membership_qr_card.dart';

void main() {
  test('AuthService formats credential errors clearly', () {
    final error = FirebaseAuthException(code: 'invalid-credential');
    expect(AuthService.friendlyError(error), 'Incorrect email or password.');
  });

  testWidgets('FitTrack login screen renders email and password login only', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('FitTrack'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);
    expect(find.textContaining('Create an account'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Continue with phone number'), findsNothing);
  });

  testWidgets('MembershipQrCard displays member QR payload when active', (
    WidgetTester tester,
  ) async {
    final user = AppUser(
      uid: 'uid12345',
      fullName: 'Alex Santos',
      email: 'alex@example.com',
      phone: '09171234567',
      role: UserRole.member,
      active: true,
      memberId: 'FT-UID12345',
      membershipStatus: 'active',
      membershipPlanName: 'Monthly Plan',
      membershipCode: 'MEM-001',
      membershipEnd: DateTime.now().add(const Duration(days: 15)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MembershipQrCard(user: user)),
      ),
    );

    expect(find.text('Alex Santos'), findsOneWidget);
    expect(find.text('Member ID: FT-UID12345'), findsOneWidget);
    expect(find.text('Monthly Plan'), findsOneWidget);
    expect(find.text('NOT VALID\nfor check-in'), findsNothing);
  });
}
