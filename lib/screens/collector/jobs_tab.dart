import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../common/chat_screen.dart';
import '../common/listing_detail_screen.dart';

class _JobsData {
  final List<Listing> jobs;
  final Map<String, ListingLocation> locations;
  _JobsData(this.jobs, this.locations);
}

// Collector: accepted jobs with the exact address and the next step button.
class JobsTab extends StatefulWidget {
  const JobsTab({super.key});

  @override
  State<JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<JobsTab> {
  late Future<_JobsData> _future;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_JobsData> _load() async {
    final jobs = await ListingService.collectorJobs();
    final locations = await ListingService.locationsFor(jobs.map((j) => j.id).toList());
    return _JobsData(jobs, locations);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _step(Listing job, String status) async {
    setState(() => _busyId = job.id);
    try {
      await ListingService.setStatus(job.id, status);
      if (mounted) showSnack(context, 'Updated');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busyId = null);
  }

  Future<void> _weights(Listing job) async {
    final weights = await askWeights(context, job.items);
    if (weights == null) return;
    setState(() => _busyId = job.id);
    try {
      final total = await ListingService.submitWeights(job.id, weights);
      if (mounted) showSnack(context, 'Weights sent. Total ${money(total)}');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busyId = null);
  }

  Widget _actionButton(Listing job) {
    final busy = _busyId == job.id;
    switch (job.status) {
      case 'accepted':
        return BusyButton(text: 'I am on the way', busy: busy, icon: Icons.directions_walk, onPressed: () => _step(job, 'on_the_way'));
      case 'on_the_way':
        return BusyButton(text: 'I have arrived', busy: busy, icon: Icons.place, onPressed: () => _step(job, 'arrived'));
      case 'arrived':
        return BusyButton(text: 'Enter weights', busy: busy, icon: Icons.scale, onPressed: () => _weights(job));
      case 'weighed':
        return Text('Waiting for the seller to approve the payment.', style: TextStyle(color: AppColors.yellow700));
      case 'disputed':
        return Text('A dispute is open. An admin will decide.', style: TextStyle(color: AppColors.red));
      default:
        return Text(statusName(job.status));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<_JobsData>(
      future: _future,
      onRetry: _reload,
      builder: (context, data) {
        if (data.jobs.isEmpty) return const EmptyView(icon: Icons.local_shipping_outlined, text: 'No accepted jobs yet.');
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.builder(
            padding: kbPagePadding(context, 12),
            itemCount: data.jobs.length,
            itemBuilder: (context, i) {
              final job = data.jobs[i];
              final loc = data.locations[job.id];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(child: Text(job.materialsText, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                        StatusChip(job.status),
                      ]),
                      const SizedBox(height: 6),
                      Text('Seller: ${job.sellerName}'),
                      if (loc != null) ...[
                        InfoRow('Address', loc.address),
                        if (loc.landmark.isNotEmpty) InfoRow('Landmark', loc.landmark),
                        if (loc.gateNote.isNotEmpty) InfoRow('Gate note', loc.gateNote),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 130,
                            child: GoogleMap(
                              initialCameraPosition: CameraPosition(target: LatLng(loc.lat, loc.lng), zoom: 15),
                              markers: {Marker(markerId: const MarkerId('job'), position: LatLng(loc.lat, loc.lng))},
                              liteModeEnabled: true,
                              zoomControlsEnabled: false,
                            ),
                          ),
                        ),
                      ],
                      if (job.totalAmount != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('Total ${money(job.totalAmount)}',
                              style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.green700, fontSize: 16)),
                        ),
                      const SizedBox(height: 10),
                      _actionButton(job),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => Navigator.push(
                                context, MaterialPageRoute(builder: (_) => ChatScreen(listingId: job.id))),
                            icon: const Icon(Icons.chat_bubble_outline),
                            label: const Text('Chat'),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Navigator.push(
                                  context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: job.id)));
                              _reload();
                            },
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Details'),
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
      },
    );
  }
}
