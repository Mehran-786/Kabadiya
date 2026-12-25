import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/dispute_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Admin: open and resolved disputes. Resolve = pay the seller or cancel the listing.
class AdminDisputesTab extends StatefulWidget {
  const AdminDisputesTab({super.key});

  @override
  State<AdminDisputesTab> createState() => _AdminDisputesTabState();
}

class _AdminDisputesTabState extends State<AdminDisputesTab> {
  late Future<List<Dispute>> _future;

  @override
  void initState() {
    super.initState();
    _future = DisputeService.all();
  }

  void _reload() => setState(() => _future = DisputeService.all());

  Future<void> _resolve(Dispute d, String outcome) async {
    final noteController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(outcome == 'payout' ? 'Pay the seller' : 'Cancel the listing'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(outcome == 'payout'
                ? 'The payment is released now (collector wallet to seller wallet).'
                : 'The listing is cancelled and no money moves.'),
            const SizedBox(height: 10),
            TextField(controller: noteController, maxLength: 500, decoration: const InputDecoration(labelText: 'Resolution note')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    final note = noteController.text.trim();
    if (ok != true) return;
    try {
      await DisputeService.resolve(d.id, outcome, note);
      if (mounted) showSnack(context, 'Dispute resolved');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
      _reload(); // the dispute may already be settled: show the fresh list
    }
  }

  Widget _list(List<Dispute> all, String status) {
    final list = all.where((d) => d.status == status).toList();
    if (list.isEmpty) return EmptyView(icon: Icons.verified_outlined, text: 'No $status disputes.');
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView.builder(
        padding: kbPagePadding(context, 12),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final d = list[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(d.place.isEmpty ? 'Listing' : d.place, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                    StatusChip(d.status, label: d.status == 'open' ? 'Open dispute' : 'Resolved'),
                  ]),
                  Text('Raised by ${d.raisedByName} on ${formatDate(d.createdAt)}', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  if (d.totalAmount != null) Text('Amount: ${money(d.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(d.reason),
                  if (d.messages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text('Chat:', style: TextStyle(fontWeight: FontWeight.w700)),
                    for (final m in d.messages.take(5)) Text('- $m', style: const TextStyle(fontSize: 13)),
                  ],
                  if (d.status == 'resolved')
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Outcome: ${d.outcome == 'payout' ? 'seller paid' : 'listing cancelled'}. ${d.resolutionNote}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (d.status == 'open') ...[
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38)),
                          onPressed: () => _resolve(d, 'payout'),
                          child: const Text('Pay seller'),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38), foregroundColor: AppColors.red, side: BorderSide(color: AppColors.red)),
                          onPressed: () => _resolve(d, 'cancel'),
                          child: const Text('Cancel listing'),
                        ),
                      ],
                      TextButton(
                        onPressed: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: d.listingId))),
                        child: const Text('Open listing'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const KbTabBar(tabs: [Tab(text: 'Open'), Tab(text: 'Resolved')]),
          Expanded(
            child: FutureView<List<Dispute>>(
              future: _future,
              onRetry: _reload,
              builder: (context, all) => TabBarView(children: [_list(all, 'open'), _list(all, 'resolved')]),
            ),
          ),
        ],
      ),
    );
  }
}
