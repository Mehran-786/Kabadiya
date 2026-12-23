import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/supabase_service.dart';
import '../../widgets/kb_widgets.dart';
import 'reset_password_screen.dart';

// Step 1 of "forgot password": type your email, Supabase sends a 6 digit code.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _goToReset() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => ResetPasswordScreen(email: _emailController.text.trim())),
    );
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.sendResetCode(_emailController.text);
      if (!mounted) return;
      showSnack(context, 'Code sent. Check your email.');
      _goToReset();
      return;
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Enter the email of your account. We will send you a 6 digit code to set a new password.'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) {
                  final t = (v ?? '').trim();
                  return (!t.contains('@') || !t.contains('.')) ? 'Enter a valid email' : null;
                },
              ),
              const SizedBox(height: 20),
              BusyButton(text: 'Send code', busy: _busy, onPressed: _send),
              TextButton(
                onPressed: () {
                  if (_formKey.currentState!.validate()) _goToReset();
                },
                child: const Text('I already have a code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
