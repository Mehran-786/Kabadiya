import 'package:flutter/material.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Seller: my listings grouped with a TabBar (Active / Completed / Closed).
class MyListingsTab extends StatefulWidget {
  const MyListingsTab({super.key});

  @override
  State<MyListingsTab> createState() => _MyListingsTabState();
}

class _MyListingsTabState extends State<MyListingsTab> {
  late Future<List<Listing>> _future;

  @override
  void initState() {
    super.initState();
    _future = ListingService.sellerListings();
  }

  void reload() => setState(() => _future = ListingService.sellerListings());

  Widget _list(List<Listing> all, bool Function(Listing) filter, String emptyText) {
    final list = all.where(filter).toList();
    if (list.isEmpty) return EmptyView(icon: Icons.recycling, text: emptyText);
    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView.builder(
        padding: kbPagePadding(context, 12),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final l = list[i];
          return ListingCard(
            listing: l,
            extra: l.status == 'open' ? '${l.bidCount} bid${l.bidCount == 1 ? '' : 's'}' : null,
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: l.id)));
              reload();
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const KbTabBar(tabs: [Tab(text: 'Active'), Tab(text: 'Completed'), Tab(text: 'Closed')]),
          Expanded(
            child: FutureView<List<Listing>>(
              future: _future,
              onRetry: reload,
              builder: (context, all) => TabBarView(
                children: [
                  _list(all, (l) => !['completed', 'cancelled', 'expired'].contains(l.status),
                      'No active listings.\nTap the round "Sell" button to list your scrap.'),
                  _list(all, (l) => l.status == 'completed', 'No completed sales yet.'),
                  _list(all, (l) => l.status == 'cancelled' || l.status == 'expired', 'No cancelled or expired listings.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
