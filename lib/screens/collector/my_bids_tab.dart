import 'package:flutter/material.dart';
import '../../models/bid.dart';
import '../../models/listing.dart';
import '../../services/bid_service.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Collector: every bid I placed, with the status of the bid and of the listing.
class MyBidsTab extends StatefulWidget {
  const MyBidsTab({super.key});

  @override
  State<MyBidsTab> createState() => _MyBidsTabState();
}

class _MyBidsTabState extends State<MyBidsTab> {
  late Future<List<MapEntry<Bid, Listing>>> _future;

  @override
  void initState() {
    super.initState();
    _future = BidService.myBids();
  }

  void _reload() => setState(() => _future = BidService.myBids());

  @override
  Widget build(BuildContext context) {
    return FutureView<List<MapEntry<Bid, Listing>>>(
      future: _future,
      onRetry: _reload,
      builder: (context, rows) {
        if (rows.isEmpty) return const EmptyView(icon: Icons.gavel, text: 'You have not placed any bids yet.\nOpen the Browse tab to find scrap.');
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.builder(
            padding: kbPagePadding(context, 12),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final bid = rows[i].key;
              final listing = rows[i].value;
              final total = BidService.estimatedTotal(bid, listing);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListingCard(
                    listing: listing,
                    extra: 'My bid: ${statusName(bid.status)} - about ${money(total)}',
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: listing.id)));
                      _reload();
                    },
                  ),
                  if (bid.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 4),
                      child: Text('Note: ${bid.note}', style: const TextStyle(fontSize: 12)),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
