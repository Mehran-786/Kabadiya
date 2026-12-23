import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/math_captcha.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _captchaKey = GlobalKey<MathCaptchaState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _businessTypeController = TextEditingController();
  String _role = 'household';
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _businessNameController.dispose();
    _businessTypeController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.register(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
        phone: _phoneController.text,
        role: _role,
        businessName: _businessNameController.text,
        businessType: _businessTypeController.text,
      );
      if (mounted) Navigator.pop(context); // AuthGate shows the home screen
      return;
    } catch (e) {
      _captchaKey.currentState?.refresh(); // a new sum for the next try
      if (mounted) {
        final text = errorText(e);
        final created = text.startsWith('Account created');
        showSnack(context, text, error: !created);
        if (created) {
          Navigator.pop(context);
          return;
        }
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _roleChip(String value, String label, IconData icon) {
    final selected = _role == value;
    return ChoiceChip(
      avatar: Icon(icon, size: 18, color: selected ? Colors.white : AppColors.green700),
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.green700,
      labelStyle: TextStyle(color: selected ? Colors.white : AppColors.green900, fontWeight: FontWeight.w600),
      showCheckmark: false,
      onSelected: (_) => setState(() => _role = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('I am a...', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _roleChip('household', 'Household', Icons.home_outlined),
                    _roleChip('business', 'Business', Icons.business_outlined),
                    _roleChip('collector', 'Collector', Icons.local_shipping_outlined),
                  ],
                ),
                if (_role != 'household')
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.yellow100, borderRadius: BorderRadius.circular(12)),
                    child: Text('Businesses and collectors need admin approval before they can start.',
                        style: TextStyle(color: AppColors.yellow700)),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
                ),
                const SizedBox(height: 12),
                if (_role == 'business') ...[
                  TextFormField(
                    controller: _businessNameController,
                    decoration: const InputDecoration(labelText: 'Business name'),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the business name' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _businessTypeController,
                    decoration: const InputDecoration(labelText: 'Business type (shop, factory, office...)'),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone (optional)'),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    return RegExp(r'^[0-9+\- ]{7,20}$').hasMatch(t) ? null : 'Enter a valid phone number';
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (!t.contains('@') || !t.contains('.')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (at least 8 characters)'),
                  validator: (v) => (v ?? '').length < 8 ? 'Password must be at least 8 characters' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm password'),
                  validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 16),
                MathCaptcha(key: _captchaKey),
                const SizedBox(height: 20),
                BusyButton(text: 'Register', busy: _busy, onPressed: _register),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
