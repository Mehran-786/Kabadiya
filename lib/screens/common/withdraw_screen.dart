import 'package:flutter/material.dart';
import '../../services/supabase_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/validators.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/kb_widgets.dart';

// Withdraw money: the user chooses Easypaisa, JazzCash or a bank account and gives the account details.
// The amount leaves the wallet at once; the admin sends it to this account.
class WithdrawScreen extends StatefulWidget {
  final double balance;
  const WithdrawScreen({super.key, required this.balance});

  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _number = TextEditingController();
  final _bank = TextEditingController();
  String _method = 'easypaisa';
  bool _busy = false;

  bool get _isBank => _method == 'bank';

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _number.dispose();
    _bank.dispose();
    super.dispose();
  }

  String? _checkAmount(String? v) {
    final problem = Validators.amount(v);
    if (problem != null) return problem;
    if (double.parse(v!.trim()) > widget.balance) return 'More than your balance (${money(widget.balance)})';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await WalletService.withdraw(
        amount: double.parse(_amount.text.trim()),
        method: _method,
        accountTitle: _title.text.trim(),
        accountNumber: _number.text.trim(),
        bankName: _isBank ? _bank.text.trim() : '',
      );
      if (!mounted) return;
      showSnack(context, 'Withdrawal requested. The admin will send the money to your account.');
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
      appBar: AppBar(title: const Text('Withdraw money')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.green50, borderRadius: BorderRadius.circular(14)),
            child: Text('Available balance: ${money(widget.balance)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          const SectionTitle('Receive money in'),
          Wrap(
            spacing: 8,
            children: [
              for (final e in payoutMethodNames.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _method == e.key,
                  selectedColor: AppColors.green100,
                  onSelected: (_) => setState(() => _method = e.key),
                ),
            ],
          ),
          Form(
            key: _formKey,
            child: Column(
              children: [
                AmountField(controller: _amount, label: 'Amount to withdraw (Rs)', validator: _checkAmount),
                KbTextField(
                  controller: _title,
                  label: 'Account holder name',
                  validator: (v) => Validators.minLength(v, 2, 'Account holder name is required'),
                ),
                if (_isBank)
                  KbTextField(
                    controller: _bank,
                    label: 'Bank name',
                    validator: (v) => Validators.minLength(v, 2, 'Bank name is required'),
                  ),
                KbTextField(
                  controller: _number,
                  label: _isBank ? 'Account number or IBAN' : '${payoutMethodNames[_method]} account number',
                  helper: _isBank ? null : 'Mobile number, like 03001234567',
                  keyboardType: _isBank ? TextInputType.text : TextInputType.phone,
                  validator: _isBank ? Validators.bankAccount : Validators.mobileAccount,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          BusyButton(text: 'Request withdrawal', busy: _busy, icon: Icons.arrow_downward, onPressed: _submit),
        ],
      ),
    );
  }
}
