import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/app_user.dart';
import '../../models/bid.dart';
import '../../models/listing.dart';
import '../../models/misc_models.dart';
import '../../services/auth_service.dart';
import '../../services/bid_service.dart';
import '../../services/dispute_service.dart';
import '../../services/listing_service.dart';
import '../../services/photo_service.dart';
import '../../services/supabase_service.dart';
import '../../services/wallet_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/photo_gallery.dart';
import '../../widgets/state_views.dart';
import '../collector/place_bid_screen.dart';
import '../seller/listing_bids_screen.dart';
import 'chat_screen.dart';

// Everything the detail screen needs, loaded together.
class _DetailData {
  final AppUser me;
  final Listing listing;
  final ListingLocation? location;
  final List<ListingEvent> events;
  final Bid? acceptedBid;
  final Bid? myBid;
  final Dispute? dispute;
  final int? rating;
  _DetailData(this.me, this.listing, this.location, this.events, this.acceptedBid, this.myBid, this.dispute, this.rating);
}

// One screen for all roles: the buttons shown depend on who is looking and on the status.
class ListingDetailScreen extends StatefulWidget {
  final String listingId;
  const ListingDetailScreen({super.key, required this.listingId});

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  late Future<_DetailData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DetailData> _load() async {
    final me = await AuthService.currentProfile();
    if (me == null) throw Exception('Please log in again');
    final listing = await ListingService.getListing(widget.listingId);
    final location = await ListingService.getLocation(widget.listingId);
    final events = await ListingService.getEvents(widget.listingId);
    final accepted = await ListingService.acceptedBid(listing);
    final myBid = me.isCollector ? await BidService.myBidOn(widget.listingId) : null;
    final dispute = await DisputeService.forListing(widget.listingId);
    final ratingRow = await db.from('ratings').select('rating').eq('listing_id', widget.listingId).maybeSingle();
    return _DetailData(me, listing, location, events, accepted, myBid, dispute, ratingRow?['rating'] as int?);
  }

  void _reload() => setState(() => _future = _load());

  // Runs one action with the busy flag, shows the result and reloads.
  Future<void> _run(Future<void> Function() action, String doneMessage) async {
    if (_busy) return; // ignore repeated taps while a request is running
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, doneMessage);
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  // ---------- seller actions ----------

  Future<void> _addPhotos(Listing l, bool camera) async {
    try {
      List<File> files = [];
      if (camera) {
        final f = await PhotoService.pickFromCamera();
        if (f != null) files = [f];
      } else {
        files = await PhotoService.pickFromGallery();
      }
      if (files.isEmpty) return;
      if (l.photos.length + files.length > 8) {
        if (mounted) showSnack(context, 'A listing can have at most 8 photos', error: true);
        return;
      }
      setState(() => _busy = true);
      for (final f in files) {
        await PhotoService.upload(l.id, f, 'other');
      }
      if (mounted) showSnack(context, 'Photo added');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deletePhoto(ListingPhoto p) async {
    final ok = await confirmDialog(context, 'Delete photo', 'Remove this photo?');
    if (!ok) return;
    await _run(() => PhotoService.delete(p.id, p.path), 'Photo removed');
  }

  Future<void> _cancel(Listing l) async {
    final ok = await confirmDialog(context, 'Cancel listing', 'Cancel this listing? This cannot be undone.');
    if (!ok) return;
    await _run(() => ListingService.setStatus(l.id, 'cancelled', note: 'Cancelled by user'), 'Listing cancelled');
  }

  Future<void> _approve(Listing l) async {
    final ok = await confirmDialog(context, 'Approve payment',
        'Release ${money(l.totalAmount)}? The amount moves from the collector wallet to yours.',
        yes: 'Approve');
    if (!ok) return;
    await _run(() => WalletService.approve(l.id), 'Payment released');
  }

  Future<void> _dispute(Listing l) async {
    final reason = await askDisputeReason(context);
    if (reason == null) return;
    await _run(() => DisputeService.raise(l.id, reason), 'Dispute sent to admin');
  }

  Future<void> _rate(Listing l) async {
    final result = await askRating(context);
    if (result == null) return;
    await _run(() => WalletService.rate(l.id, result['stars'] as int, result['comment'] as String), 'Thanks for rating');
  }

  // ---------- collector actions ----------

  Future<void> _openBid(_DetailData d) async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PlaceBidScreen(listing: d.listing, existing: d.myBid)),
    );
    if (done == true) _reload();
  }

  Future<void> _withdrawBid(Listing l) async {
    final ok = await confirmDialog(context, 'Withdraw bid', 'Withdraw your bid on this listing?');
    if (!ok) return;
    await _run(() => BidService.withdraw(l.id), 'Bid withdrawn');
  }

  Future<void> _weights(Listing l) async {
    final weights = await askWeights(context, l.items);
    if (weights == null) return;
    await _run(() async {
      await ListingService.submitWeights(l.id, weights);
    }, 'Weights sent to the seller');
  }

  // ---------- screen ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Listing details')),
      body: FutureView<_DetailData>(
        future: _future,
        onRetry: _reload,
        builder: (context, d) => RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _header(d.listing),
              const SectionTitle('Photos'),
              PhotoGallery(photos: d.listing.photos, onDelete: _canEditPhotos(d) ? _deletePhoto : null),
              if (_canEditPhotos(d))
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _busy ? null : () => _addPhotos(d.listing, true),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Camera'),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : () => _addPhotos(d.listing, false),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery'),
                    ),
                  ],
                ),
              const SectionTitle('Materials'),
              _itemsCard(d.listing),
              const SectionTitle('Location'),
              _locationCard(d),
              if (d.acceptedBid != null) ...[
                const SectionTitle('Chosen collector'),
                _collectorCard(d),
              ],
              ..._actions(d),
              if (d.dispute != null) ...[
                const SectionTitle('Dispute'),
                _disputeCard(d.dispute!),
              ],
              const SectionTitle('Pickup progress'),
              _timeline(d),
            ],
          ),
        ),
      ),
    );
  }

  bool _canEditPhotos(_DetailData d) => d.me.id == d.listing.sellerId && d.listing.status == 'open';

  Widget _header(Listing l) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l.materialsText, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ),
                StatusChip(l.status),
              ],
            ),
            const SizedBox(height: 6),
            if (l.sellerName.isNotEmpty) Text('Seller: ${l.sellerName}'),
            Text('Listed: ${formatDate(l.createdAt)}', style: TextStyle(color: AppColors.muted)),
            if (l.status == 'open')
              Text('Bidding: ${timeLeft(l.biddingClosesAt)}',
                  style: TextStyle(color: AppColors.accent600, fontWeight: FontWeight.w700)),
            if (l.totalAmount != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Total: ${money(l.totalAmount)}',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.green700)),
              ),
          ],
        ),
      ),
    );
  }

  // The materials as a DataTable: estimate, accepted rate, real weight, amount.
  Widget _itemsCard(Listing l) {
    final hasRate = l.items.any((i) => i.acceptedRate != null);
    final hasWeight = l.items.any((i) => i.finalWeightKg != null);
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 18,
          columns: [
            const DataColumn(label: Text('Material')),
            const DataColumn(label: Text('Estimate')),
            if (hasRate) const DataColumn(label: Text('Rate/kg')),
            if (hasWeight) const DataColumn(label: Text('Weight')),
            if (hasWeight) const DataColumn(label: Text('Amount')),
          ],
          rows: [
            for (final i in l.items)
              DataRow(cells: [
                DataCell(Text(i.label.isEmpty ? materialName(i.material) : '${materialName(i.material)} (${i.label})')),
                DataCell(Text('${i.estMinKg.toStringAsFixed(0)}-${kg(i.estMaxKg)}')),
                if (hasRate) DataCell(Text(i.acceptedRate == null ? '-' : money(i.acceptedRate))),
                if (hasWeight) DataCell(Text(i.finalWeightKg == null ? '-' : kg(i.finalWeightKg))),
                if (hasWeight)
                  DataCell(Text(i.finalWeightKg == null || i.acceptedRate == null
                      ? '-'
                      : money(i.finalWeightKg! * i.acceptedRate!))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _locationCard(_DetailData d) {
    final l = d.listing;
    final exact = d.location;
    final point = exact != null ? LatLng(exact.lat, exact.lng) : LatLng(l.approxLat, l.approxLng);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 180,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: point, zoom: exact != null ? 15 : 13),
              markers: {Marker(markerId: const MarkerId('listing'), position: point)},
              circles: exact == null
                  ? {
                      Circle(
                        circleId: const CircleId('area'),
                        center: point,
                        radius: 700,
                        fillColor: AppColors.green600.withValues(alpha: 0.2),
                        strokeColor: AppColors.green600,
                        strokeWidth: 1,
                      )
                    }
                  : {},
              zoomControlsEnabled: false,
              scrollGesturesEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (l.place.isNotEmpty) InfoRow('Area', l.place),
                if (exact != null) ...[
                  InfoRow('Address', exact.address),
                  if (exact.landmark.isNotEmpty) InfoRow('Landmark', exact.landmark),
                  if (exact.gateNote.isNotEmpty) InfoRow('Gate note', exact.gateNote),
                ] else
                  Text('Only the approximate area is shown. The exact address is shared with the collector whose bid is accepted.',
                      style: TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _collectorCard(_DetailData d) {
    final b = d.acceptedBid!;
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: AppColors.green100, child: Icon(Icons.local_shipping, color: AppColors.green700)),
        title: Text(b.collectorName, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Row(
          children: [
            StarRow(b.ratingAvg),
            const SizedBox(width: 6),
            Text(b.ratingCount == 0 ? 'No ratings yet' : '${b.ratingAvg} (${b.ratingCount})'),
          ],
        ),
        trailing: d.listing.acceptedBidId != null
            ? IconButton(
                icon: Icon(Icons.chat, color: AppColors.green700),
                tooltip: 'Open chat',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChatScreen(listingId: d.listing.id, canSend: !d.me.isAdmin)),
                ),
              )
            : null,
      ),
    );
  }

  Widget _disputeCard(Dispute x) {
    return Card(
      color: AppColors.red100,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusChip(x.status),
            const SizedBox(height: 6),
            Text(x.reason),
            if (x.status == 'resolved') ...[
              const Divider(),
              Text('Outcome: ${x.outcome == 'payout' ? 'Payment released' : 'Listing cancelled'}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              if (x.resolutionNote.isNotEmpty) Text(x.resolutionNote),
            ],
          ],
        ),
      ),
    );
  }

  // The timeline built from the listing_events rows.
  Widget _timeline(_DetailData d) {
    if (d.events.isEmpty) return const Text('No events yet.');
    return Column(
      children: [
        for (int i = 0; i < d.events.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: i == d.events.length - 1 ? AppColors.green700 : AppColors.limeDark,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (i != d.events.length - 1) Container(width: 2, height: 36, color: AppColors.border),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(statusName(d.events[i].status), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        '${formatDate(d.events[i].createdAt)}${d.events[i].note.isEmpty ? '' : ' - ${d.events[i].note}'}',
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  // The buttons that fit this user and this status.
  List<Widget> _actions(_DetailData d) {
    final l = d.listing;
    final isSeller = d.me.id == l.sellerId;
    final widgets = <Widget>[];
    Widget gap() => const SizedBox(height: 10);

    if (isSeller) {
      if (l.status == 'open') {
        widgets.add(const SectionTitle('Actions'));
        widgets.add(ElevatedButton.icon(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingBidsScreen(listing: l)));
            _reload();
          },
          icon: const Icon(Icons.gavel),
          label: Text('View bids (${l.bidCount})'),
        ));
      }
      if (l.status == 'open' || l.status == 'accepted') {
        if (l.status == 'open') widgets.add(gap());
        if (l.status == 'accepted') widgets.add(const SectionTitle('Actions'));
        widgets.add(OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: BorderSide(color: AppColors.red)),
          onPressed: _busy ? null : () => _cancel(l),
          icon: const Icon(Icons.cancel_outlined),
          label: const Text('Cancel listing'),
        ));
      }
      if (l.status == 'weighed') {
        widgets.add(const SectionTitle('Actions'));
        widgets.add(BusyButton(text: 'Approve payment', busy: _busy, icon: Icons.check_circle_outline, onPressed: () => _approve(l)));
        widgets.add(gap());
        widgets.add(OutlinedButton.icon(
          onPressed: _busy ? null : () => _dispute(l),
          icon: const Icon(Icons.report_problem_outlined),
          label: const Text('Raise a dispute'),
        ));
      }
      if (l.status == 'completed') {
        widgets.add(const SectionTitle('Rating'));
        if (d.rating != null) {
          widgets.add(Row(children: [StarRow(d.rating!.toDouble()), const SizedBox(width: 8), const Text('You rated this pickup')]));
        } else {
          widgets.add(ElevatedButton.icon(
            onPressed: _busy ? null : () => _rate(l),
            icon: const Icon(Icons.star_outline),
            label: const Text('Rate the collector'),
          ));
        }
      }
    }

    if (d.me.isCollector) {
      final chosen = d.acceptedBid?.collectorId == d.me.id;
      if (l.status == 'open') {
        widgets.add(const SectionTitle('Your bid'));
        if (d.myBid != null && d.myBid!.status == 'pending') {
          for (final i in d.myBid!.items) {
            widgets.add(Text('${materialName(i.material)}: ${money(i.ratePerKg)}/kg'));
          }
          widgets.add(gap());
          widgets.add(Row(children: [
            Expanded(child: ElevatedButton(onPressed: () => _openBid(d), child: const Text('Change bid'))),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: _busy ? null : () => _withdrawBid(l), child: const Text('Withdraw')),
          ]));
        } else {
          widgets.add(ElevatedButton.icon(
            onPressed: () => _openBid(d),
            icon: const Icon(Icons.gavel),
            label: Text(d.myBid == null ? 'Place a bid' : 'Bid again'),
          ));
        }
      }
      if (chosen) {
        widgets.add(const SectionTitle('Pickup'));
        if (l.status == 'accepted') {
          widgets.add(BusyButton(
            text: 'I am on the way',
            busy: _busy,
            icon: Icons.directions_walk,
            onPressed: () => _run(() => ListingService.setStatus(l.id, 'on_the_way'), 'Seller notified'),
          ));
        }
        if (l.status == 'on_the_way') {
          widgets.add(BusyButton(
            text: 'I have arrived',
            busy: _busy,
            icon: Icons.place,
            onPressed: () => _run(() => ListingService.setStatus(l.id, 'arrived'), 'Seller notified'),
          ));
        }
        if (l.status == 'arrived') {
          widgets.add(BusyButton(text: 'Enter weights', busy: _busy, icon: Icons.scale, onPressed: () => _weights(l)));
        }
        if (l.status == 'weighed') {
          widgets.add(const Text('Waiting for the seller to approve the payment.'));
          widgets.add(gap());
          widgets.add(OutlinedButton.icon(
            onPressed: _busy ? null : () => _dispute(l),
            icon: const Icon(Icons.report_problem_outlined),
            label: const Text('Raise a dispute'),
          ));
        }
      } else if (d.myBid != null && l.status != 'open') {
        widgets.add(const SectionTitle('Your bid'));
        widgets.add(Row(children: [const Text('Status: '), StatusChip(d.myBid!.status)]));
      }
    }

    if (d.me.isAdmin && !['completed', 'cancelled', 'expired'].contains(l.status)) {
      widgets.add(const SectionTitle('Admin'));
      widgets.add(OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: BorderSide(color: AppColors.red)),
        onPressed: _busy ? null : () => _cancel(l),
        icon: const Icon(Icons.cancel_outlined),
        label: const Text('Cancel this listing'),
      ));
    }
    return widgets;
  }
}
