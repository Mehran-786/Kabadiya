import 'package:flutter/material.dart';
import '../../models/listing.dart';
import '../../models/wallet.dart';
import '../../services/dispute_service.dart';
import '../../services/supabase_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/wallet_tiles.dart';
import '../collector/topup_screen.dart';
import 'listing_detail_screen.dart';
import 'withdraw_screen.dart';

// Everything loaded for this screen at once.
class _WalletData {
  final double balance;
  final List<LedgerEntry> ledger;
  final List<Listing> awaiting;
  final List<TopupRequest> topups;
  final List<Withdrawal> withdrawals;
  _WalletData(this.balance, this.ledger, this.awaiting, this.topups, this.withdrawals);
}

// Wallet for sellers and collectors: balance, withdraw, transaction history.
// Collectors can also top up (request money from the admin).
// Sellers also see weighed listings that wait for "approve payment".
class WalletScreen extends StatefulWidget {
  final bool isSeller;
  const WalletScreen({super.key, required this.isSeller});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late Future<_WalletData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_WalletData> _load() async {
    final balance = await WalletService.balance();
    final ledger = await WalletService.ledger();
    final awaiting = widget.isSeller ? await WalletService.awaitingApproval() : <Listing>[];
    final topups = widget.isSeller ? <TopupRequest>[] : await WalletService.myTopups();
    final withdrawals = await WalletService.myWithdrawals();
    return _WalletData(balance, ledger, awaiting, topups, withdrawals);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _withdraw(double balance) async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => WithdrawScreen(balance: balance)));
    if (done == true) _reload();
  }

  Future<void> _topUp() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const TopupScreen()));
    if (done == true) _reload();
  }

  Future<void> _approve(Listing l) async {
    final ok = await confirmDialog(
      context,
      'Approve payment',
      'Release ${money(l.totalAmount)} to your wallet? The collector will be charged this amount.',
      yes: 'Approve',
    );
    if (!ok || _busy) return;
    setState(() => _busy = true);
    try {
      await WalletService.approve(l.id);
      if (mounted) showSnack(context, 'Payment released');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _dispute(Listing l) async {
    final reason = await askDisputeReason(context);
    if (reason == null) return;
    try {
      await DisputeService.raise(l.id, reason);
      if (mounted) showSnack(context, 'Dispute sent to admin');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<_WalletData>(
      future: _future,
      onRetry: _reload,
      builder: (context, data) {
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: kbPagePadding(context),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(28)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Wallet balance', style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text(money(data.balance),
                        style: const TextStyle(color: AppColors.lime, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (!widget.isSeller)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                            onPressed: _topUp,
                            icon: const Icon(Icons.add),
                            label: const Text('Top up'),
                          ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white, foregroundColor: AppColors.onLime, minimumSize: const Size(0, 46)),
                          onPressed: () => _withdraw(data.balance),
                          icon: const Icon(Icons.arrow_downward),
                          label: const Text('Withdraw'),
                        ),
                      ],
                    ),
                    if (!widget.isSeller)
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'Keep enough balance: when a seller approves a pickup, the amount is taken from your wallet.',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.isSeller && data.awaiting.isNotEmpty) ...[
                const SectionTitle('Waiting for your approval'),
                for (final l in data.awaiting)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.place.isEmpty ? 'Weighed listing' : l.place, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          for (final i in l.items)
                            Text('${itemTitle(i.material, i.label)}: ${kg(i.finalWeightKg)} x ${money(i.acceptedRate)} = '
                                '${money((i.finalWeightKg ?? 0) * (i.acceptedRate ?? 0))}'),
                          const Divider(),
                          Text('Total ${money(l.totalAmount)}',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.green700)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: BusyButton(text: 'Approve payment', busy: _busy, onPressed: () => _approve(l)),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(onPressed: () => _dispute(l), child: const Text('Dispute')),
                            ],
                          ),
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: l.id)),
                            ),
                            child: const Text('Open listing'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (!widget.isSeller && data.topups.isNotEmpty) ...[
                const SectionTitle('Top-up requests'),
                for (final t in data.topups) TopupTile(t),
              ],
              if (data.withdrawals.isNotEmpty) ...[
                const SectionTitle('Withdrawals'),
                for (final w in data.withdrawals) WithdrawalTile(w),
              ],
              const SectionTitle('Transaction history'),
              if (data.ledger.isEmpty)
                const Padding(padding: EdgeInsets.all(20), child: EmptyView(text: 'No money movements yet.'))
              else
                for (final e in data.ledger) LedgerTile(e),
            ],
          ),
        );
      },
    );
  }
}
