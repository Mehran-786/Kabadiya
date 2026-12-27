import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/state_views.dart';
import '../common/listing_detail_screen.dart';

// Collector: open listings as a list or on a map (TabBar), with a material filter.
class BrowseTab extends StatefulWidget {
  final bool approved;
  const BrowseTab({super.key, required this.approved});

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> {
  late Future<List<Listing>> _future;
  String? _material;

  @override
  void initState() {
    super.initState();
    _future = ListingService.openForCollector();
  }

  void _reload() => setState(() => _future = ListingService.openForCollector(material: _material));

  void _open(Listing l) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: l.id)));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.approved) {
      return const EmptyView(
        icon: Icons.hourglass_top,
        text: 'Your collector account is waiting for admin approval.\nYou can browse listings after it is approved.',
      );
    }
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const KbTabBar(tabs: [
            Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.view_list_rounded, size: 18), SizedBox(width: 6), Text('List')])),
            Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.map_outlined, size: 18), SizedBox(width: 6), Text('Map')])),
          ]),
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
                    selected: _material == null,
                    onSelected: (_) {
                      _material = null;
                      _reload();
                    },
                  ),
                ),
                for (final m in materialKeys)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(materialName(m)),
                      selected: _material == m,
                      onSelected: (_) {
                        _material = m;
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
              builder: (context, listings) {
                return TabBarView(
                  children: [
                    listings.isEmpty
                        ? const EmptyView(text: 'No open listings right now.')
                        : RefreshIndicator(
                            onRefresh: () async => _reload(),
                            child: ListView.builder(
                              padding: kbPagePadding(context, 12),
                              itemCount: listings.length,
                              itemBuilder: (context, i) => ListingCard(listing: listings[i], onTap: () => _open(listings[i])),
                            ),
                          ),
                    _MapView(listings: listings, onOpen: _open),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Markers use the rounded (approximate) pin, never the exact address.
class _MapView extends StatelessWidget {
  final List<Listing> listings;
  final void Function(Listing) onOpen;
  const _MapView({required this.listings, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (listings.isEmpty) return const EmptyView(icon: Icons.map_outlined, text: 'No open listings to show on the map.');
    final markers = {
      for (final l in listings)
        Marker(
          markerId: MarkerId(l.id),
          position: LatLng(l.approxLat, l.approxLng),
          infoWindow: InfoWindow(title: l.materialsText, snippet: 'Tap to open', onTap: () => onOpen(l)),
        ),
    };
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: LatLng(listings.first.approxLat, listings.first.approxLng), zoom: 11),
      markers: markers,
      zoomControlsEnabled: true,
    );
  }
}
