// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/screens/auth/login_screen.dart';
import 'package:flutter_application_1/models/payment.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/screens/auth/phone_sign_in_screen.dart';
import 'package:flutter_application_1/screens/member/payment_status_screen.dart';

void main() {
  test('Google configuration errors explain the required setup', () {
    const error = GoogleSignInException(
      code: GoogleSignInExceptionCode.clientConfigurationError,
      description: 'serverClientId must be provided on Android',
    );

    expect(AuthService.friendlyError(error), contains('Web OAuth client ID'));
  });

  testWidgets('FitTrack login screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('FitTrack'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with phone number'), findsOneWidget);
  });

  testWidgets('phone sign-in screen requests an SMS code', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PhoneSignInScreen()));

    expect(find.text('Use your phone number'), findsOneWidget);
    expect(find.text('SEND SMS CODE'), findsOneWidget);
  });

  testWidgets('temporary payment status opens a local demo receipt', (
    WidgetTester tester,
  ) async {
    final payment = Payment(
      id: 'demo-test',
      userId: 'user-test',
      memberName: 'Demo Member',
      type: 'membership',
      referenceId: 'plan-test',
      description: 'Monthly plan',
      subtotal: 100,
      discount: 0,
      amount: 100,
      method: 'temporary_demo',
      status: 'paid',
      mode: 'temporary',
      receiptNo: 'DEMO-test',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PaymentStatusScreen(paymentId: payment.id, demoPayment: payment),
      ),
    );

    expect(find.text('Demo payment successful'), findsOneWidget);
    expect(find.textContaining('No money was collected'), findsOneWidget);

    await tester.tap(find.text('VIEW DEMO RECEIPT'));
    await tester.pumpAndSettle();

    expect(find.text('Temporary demo receipt — no charge'), findsOneWidget);
    expect(find.text('Local-only demo (no payment saved)'), findsOneWidget);
  });
}
