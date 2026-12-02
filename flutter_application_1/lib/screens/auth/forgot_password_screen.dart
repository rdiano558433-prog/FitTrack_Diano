import 'package:material_ui/material_ui.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Enter your account email and we will send you a password reset link.'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.email_outlined)),
              validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                final ok = await runWithProgress(context, () => AuthService.sendReset(_email.text).then((_) => true));
                if (ok == true && context.mounted) {
                  showSnack(context, 'Reset link sent to ${_email.text.trim()}', success: true);
                  Navigator.pop(context);
                }
              },
              child: const Text('SEND RESET LINK'),
            ),
          ]),
        ),
      ),
    );
  }
}
