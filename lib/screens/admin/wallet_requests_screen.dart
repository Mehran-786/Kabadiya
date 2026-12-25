import 'package:flutter/material.dart';
import '../../models/wallet.dart';
import '../../services/admin_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/wallet_tiles.dart';
import 'topup_detail_screen.dart';

class _RequestsData {
  final List<TopupRequest> topups;
  final List<Withdrawal> withdrawals;
  _RequestsData(this.topups, this.withdrawals);
}

// Admin: collector top-up requests (pending / approved / rejected) and withdrawals to pay out.
class WalletRequestsScreen extends StatefulWidget {
  const WalletRequestsScreen({super.key});

  @override
  State<WalletRequestsScreen> createState() => _WalletRequestsScreenState();
}

class _WalletRequestsScreenState extends State<WalletRequestsScreen> {
  late Future<_RequestsData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RequestsData> _load() async => _RequestsData(await AdminService.topups(), await AdminService.withdrawals());

  void _reload() => setState(() => _future = _load());

  Future<void> _openTopup(TopupRequest r) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => TopupDetailScreen(request: r)));
    if (changed == true) _reload();
  }

  Future<void> _runWithdrawalAction(Future<void> Function() action, String doneText) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, doneText);
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pay(Withdrawal w) async {
    final reference = await askText(
      context,
      title: 'Mark as paid',
      label: 'Transfer reference / transaction ID (optional)',
      yes: 'Mark paid',
      minLength: 0,
      maxLines: 1,
    );
    if (reference != null) await _runWithdrawalAction(() => AdminService.payWithdrawal(w.id, reference), 'Marked as paid.');
  }

  Future<void> _rejectWithdrawal(Withdrawal w) async {
    final reason = await askText(
      context,
      title: 'Reject withdrawal',
      label: 'Reason (the money returns to the wallet)',
      yes: 'Reject',
      minLength: 3,
      tooShortMessage: 'Write a short reason',
    );
    if (reason != null) await _runWithdrawalAction(() => AdminService.rejectWithdrawal(w.id, reason), 'Rejected. Money returned to the wallet.');
  }

  Widget _topupList(List<TopupRequest> all, String? status) {
    final list = status == null ? all : all.where((r) => r.status == status).toList();
    if (list.isEmpty) return const EmptyView(icon: Icons.account_balance_wallet_outlined, text: 'No top-up requests here.');
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [for (final r in list) TopupTile(r, showCollector: true, onTap: () => _openTopup(r))],
      ),
    );
  }

  Widget _withdrawalList(List<Withdrawal> list) {
    if (list.isEmpty) return const EmptyView(icon: Icons.arrow_downward, text: 'No withdrawals yet.');
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final w in list)
            WithdrawalTile(
              w,
              showUser: true,
              actions: w.status != 'requested'
                  ? const []
                  : [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38)),
                        onPressed: _busy ? null : () => _pay(w),
                        child: const Text('Mark paid'),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38), foregroundColor: AppColors.red, side: BorderSide(color: AppColors.red)),
                        onPressed: _busy ? null : () => _rejectWithdrawal(w),
                        child: const Text('Reject'),
                      ),
                    ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Wallet requests'),
          bottom: const KbTabBar(isScrollable: true, tabs: [Tab(text: 'Pending'), Tab(text: 'Approved'), Tab(text: 'Rejected'), Tab(text: 'Withdrawals')]),
        ),
        body: FutureView<_RequestsData>(
          future: _future,
          onRetry: _reload,
          builder: (context, data) => TabBarView(
            children: [
              _topupList(data.topups, 'pending'),
              _topupList(data.topups, 'approved'),
              _topupList(data.topups, 'rejected'),
              _withdrawalList(data.withdrawals),
            ],
          ),
        ),
      ),
    );
  }
}
