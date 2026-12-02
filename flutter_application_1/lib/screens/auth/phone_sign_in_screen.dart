import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

class PhoneSignInScreen extends StatefulWidget {
  const PhoneSignInScreen({super.key});

  @override
  State<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

class _PhoneSignInScreenState extends State<PhoneSignInScreen> {
  final _phone = TextEditingController(text: '+63');
  final _smsCode = TextEditingController();
  String? _verificationId;
  int? _resendToken;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _smsCode.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phoneNumber = _phone.text.trim();
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(phoneNumber)) {
      showSnack(
        context,
        'Enter your full phone number in international format, such as +639XXXXXXXXX.',
        error: true,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await AuthService.sendPhoneVerification(
        phoneNumber: phoneNumber,
        forceResendingToken: _resendToken,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _busy = false;
          });
          showSnack(context, 'Verification code sent by SMS.');
        },
        onVerificationFailed: (error) {
          if (!mounted) return;
          setState(() => _busy = false);
          showSnack(context, AuthService.friendlyError(error), error: true);
        },
        onVerificationCompleted: (credential) async {
          try {
            await AuthService.signInWithPhoneCredential(credential);
            _returnToApp();
          } catch (error) {
            if (mounted) {
              showSnack(context, AuthService.friendlyError(error), error: true);
            }
          }
        },
      );
    } catch (error) {
      if (mounted) {
        showSnack(context, AuthService.friendlyError(error), error: true);
      }
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    final verificationId = _verificationId;
    final code = _smsCode.text.trim();
    if (verificationId == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      showSnack(context, 'Enter the 6-digit SMS code.', error: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await AuthService.signInWithPhoneCode(
        verificationId: verificationId,
        smsCode: code,
      );
      _returnToApp();
    } catch (error) {
      if (mounted) {
        showSnack(context, AuthService.friendlyError(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _returnToApp() {
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codeSent = _verificationId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in with phone')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.phone_android, color: AppColors.orange, size: 56),
            const SizedBox(height: 12),
            const Text(
              'Use your phone number',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'We will text you a verification code. Include your country code.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _phone,
              enabled: !codeSent && !_busy,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '+639XXXXXXXXX',
                prefixIcon: Icon(Icons.phone_android),
              ),
            ),
            if (codeSent) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _smsCode,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'SMS verification code',
                  prefixIcon: Icon(Icons.sms_outlined),
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _busy
                  ? null
                  : codeSent
                  ? _verifyCode
                  : _sendCode,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(codeSent ? 'VERIFY AND SIGN IN' : 'SEND SMS CODE'),
            ),
            if (codeSent)
              TextButton(
                onPressed: _busy ? null : _sendCode,
                child: const Text('Resend code'),
              ),
          ],
        ),
      ),
    );
  }
}
