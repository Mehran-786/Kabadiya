import 'package:flutter/material.dart';
import '../../models/bid.dart';
import '../../models/listing.dart';
import '../../services/bid_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Seller: all sealed bids on one listing, best estimated total first. Accept one.
class ListingBidsScreen extends StatefulWidget {
  final Listing listing;
  const ListingBidsScreen({super.key, required this.listing});

  @override
  State<ListingBidsScreen> createState() => _ListingBidsScreenState();
}

class _ListingBidsScreenState extends State<ListingBidsScreen> {
  late Future<List<Bid>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = BidService.forListing(widget.listing);
  }

  void _reload() => setState(() => _future = BidService.forListing(widget.listing));

  Future<void> _accept(Bid bid) async {
    final total = BidService.estimatedTotal(bid, widget.listing);
    final ok = await confirmDialog(
      context,
      'Accept this bid',
      'Accept ${bid.collectorName}? Estimated total about ${money(total)}. The other bids will be rejected and your exact address is shared with this collector.',
      yes: 'Accept',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await BidService.accept(widget.listing.id, bid.id);
      if (!mounted) return;
      showSnack(context, 'Bid accepted');
      Navigator.pop(context);
      return;
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bids on your listing')),
      body: FutureView<List<Bid>>(
        future: _future,
        onRetry: _reload,
        builder: (context, bids) {
          final active = bids.where((b) => b.status != 'rejected').toList();
          if (active.isEmpty) {
            return const EmptyView(icon: Icons.hourglass_empty, text: 'No bids yet.\nCollectors will bid soon. Pull down to refresh.');
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: active.length,
              itemBuilder: (context, i) {
                final b = active[i];
                final total = BidService.estimatedTotal(b, widget.listing);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(b.collectorName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                            if (i == 0) const Chip(label: Text('Best'), backgroundColor: AppColors.lime),
                          ],
                        ),
                        Row(children: [
                          StarRow(b.ratingAvg),
                          const SizedBox(width: 6),
                          Text(b.ratingCount == 0 ? 'New collector' : '${b.ratingAvg} (${b.ratingCount})',
                              style: TextStyle(color: AppColors.muted, fontSize: 12)),
                        ]),
                        const Divider(),
                        for (final item in widget.listing.items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(child: Text(itemTitle(item.material, item.label))),
                                Text('${money(b.rateFor(item.material))}/kg', style: const TextStyle(fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Estimated total'),
                            Text(money(total), style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.green700, fontSize: 18)),
                          ],
                        ),
                        if (b.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('"${b.note}"')),
                        const SizedBox(height: 10),
                        if (b.status == 'pending')
                          BusyButton(text: 'Accept this bid', busy: _busy, icon: Icons.check, onPressed: () => _accept(b))
                        else
                          StatusChip(b.status),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
