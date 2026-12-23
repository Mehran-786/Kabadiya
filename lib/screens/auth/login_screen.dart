import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../services/auth_service.dart';
import '../../services/prefs_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/math_captcha.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _captchaKey = GlobalKey<MathCaptchaState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;
  bool _remember = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // SharedPreferences: fill in the email used last time
    PrefsService.savedEmail().then((email) {
      if (email.isNotEmpty && mounted) setState(() => _emailController.text = email);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.login(_emailController.text, _passwordController.text);
      await PrefsService.saveEmail(_remember ? _emailController.text.trim() : '');
      // AuthGate notices the new session and opens the right home screen.
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
      _captchaKey.currentState?.refresh(); // a new sum for the next try
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // mint card with the logo, like the big picture cards of the tutorial
                        Container(
                          height: 190,
                          clipBehavior: Clip.antiAlias, // keeps the round circles inside the rounded corners
                          decoration: BoxDecoration(gradient: AppColors.limeGradient, borderRadius: BorderRadius.circular(32)),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned(
                                right: -30,
                                top: -30,
                                child: Container(
                                  width: 150,
                                  height: 150,
                                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.35)),
                                ),
                              ),
                              Positioned(
                                left: -20,
                                bottom: -40,
                                child: Container(
                                  width: 120,
                                  height: 120,
                                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.25)),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                                    child: Image.asset('assets/images/logo-mark.png', height: 72),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Kabadiya',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                      color: AppColors.onLime,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'Welcome back',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: AppColors.green900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Log in to turn your scrap into cash.', style: TextStyle(color: AppColors.muted, fontSize: 15)),
                        const SizedBox(height: 22),
                        if (!AppConfig.isConfigured)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.yellow100, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              'Setup needed: put your Supabase URL and anon key in lib/config/app_config.dart (see README).',
                              style: TextStyle(color: AppColors.yellow700),
                            ),
                          ),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
                          validator: (v) {
                            final t = (v ?? '').trim();
                            if (t.isEmpty) return 'Enter your email';
                            if (!t.contains('@') || !t.contains('.')) return 'Enter a valid email';
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _hidePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_hidePassword ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _hidePassword = !_hidePassword),
                            ),
                          ),
                          validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                        ),
                        Row(
                          children: [
                            Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? true)),
                            const Expanded(child: Text('Remember email')),
                            TextButton(
                              onPressed: () =>
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                              child: const Text('Forgot password?'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        MathCaptcha(key: _captchaKey),
                        const SizedBox(height: 16),
                        BusyButton(text: 'Log in', busy: _busy, onPressed: _login, icon: Icons.arrow_forward_rounded),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                          child: const Text('Create a new account'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 12,
              child: IconButton.filledTonal(
                tooltip: 'Dark mode',
                onPressed: () {
                  ThemeController.set(!AppColors.dark);
                  PrefsService.setDarkMode(AppColors.dark);
                },
                icon: Icon(AppColors.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
