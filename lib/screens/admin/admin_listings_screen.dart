import 'package:flutter/material.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../utils/format.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Admin: every listing on the platform, with a status filter.
class AdminListingsScreen extends StatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  State<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends State<AdminListingsScreen> {
  late Future<List<Listing>> _future;
  String? _status;

  static const List<String> _statuses = [
    'open', 'accepted', 'on_the_way', 'arrived', 'weighed', 'disputed', 'completed', 'cancelled', 'expired',
  ];

  @override
  void initState() {
    super.initState();
    _future = ListingService.sellerListings(all: true);
  }

  void _reload() => setState(() => _future = ListingService.sellerListings(all: true, status: _status));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All listings')),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _status == null,
                    onSelected: (_) {
                      _status = null;
                      _reload();
                    },
                  ),
                ),
                for (final s in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(statusName(s)),
                      selected: _status == s,
                      onSelected: (_) {
                        _status = s;
                        _reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureView<List<Listing>>(
              future: _future,
              onRetry: _reload,
              builder: (context, list) {
                if (list.isEmpty) return const EmptyView(text: 'No listings found.');
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (context, i) => ListingCard(
                      listing: list[i],
                      showSeller: true,
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: list[i].id)));
                        _reload();
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
