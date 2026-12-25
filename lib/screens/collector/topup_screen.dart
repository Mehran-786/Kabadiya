import 'dart:io';
import 'package:flutter/material.dart';
import '../../services/photo_service.dart';
import '../../services/supabase_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/validators.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/kb_widgets.dart';

// Collector: ask the admin to add money to the wallet.
// The wallet does not change until the admin approves the request.
class TopupScreen extends StatefulWidget {
  const TopupScreen({super.key});

  @override
  State<TopupScreen> createState() => _TopupScreenState();
}

class _TopupScreenState extends State<TopupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _sender = TextEditingController();
  final _txn = TextEditingController();
  File? _screenshot;
  String? _screenshotError;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _sender.dispose();
    _txn.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final file = await PhotoService.pickOneFromGallery();
      if (file != null) {
        setState(() {
          _screenshot = file;
          _screenshotError = null;
        });
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Could not open the gallery: ${errorText(e)}', error: true);
    }
  }

  Future<void> _submit() async {
    final formOk = _formKey.currentState!.validate();
    if (_screenshot == null) setState(() => _screenshotError = 'Payment screenshot is required');
    if (!formOk || _screenshot == null || _busy) return;
    setState(() => _busy = true);
    try {
      await WalletService.requestTopup(
        amount: double.parse(_amount.text.trim()),
        senderName: _sender.text.trim(),
        transactionId: _txn.text.trim(),
        screenshot: _screenshot!,
      );
      if (!mounted) return;
      showSnack(context, 'Top-up request sent. The admin will review it.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e), error: true);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Top up wallet')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.green50, borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'Send the money to the admin first, then fill in the payment details below. '
              'Your wallet is credited only after the admin checks and approves the request.',
            ),
          ),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AmountField(controller: _amount, validator: Validators.amount),
                KbTextField(
                  controller: _sender,
                  label: 'Sender name',
                  validator: (v) => Validators.minLength(v, 2, 'Sender name is required'),
                ),
                KbTextField(
                  controller: _txn,
                  label: 'Transaction ID',
                  validator: (v) => Validators.minLength(v, 4, 'Transaction ID is required'),
                ),
              ],
            ),
          ),
          const SectionTitle('Payment screenshot'),
          if (_screenshot != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(_screenshot!, height: 220, width: double.infinity, fit: BoxFit.cover),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickScreenshot,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_screenshot == null ? 'Choose screenshot from gallery' : 'Change screenshot'),
          ),
          if (_screenshotError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(_screenshotError!, style: TextStyle(color: AppColors.red, fontSize: 12)),
            ),
          const SizedBox(height: 20),
          BusyButton(text: 'Submit request', busy: _busy, icon: Icons.send, onPressed: _submit),
        ],
      ),
    );
  }
}
