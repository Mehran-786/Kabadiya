import '../utils/format.dart';

// One scrap material inside a listing (table "listing_items").
class ListingItem {
  final String material;
  final String label;
  final double estMinKg;
  final double estMaxKg;
  final double? acceptedRate;
  final double? finalWeightKg;

  ListingItem({
    required this.material,
    required this.label,
    required this.estMinKg,
    required this.estMaxKg,
    this.acceptedRate,
    this.finalWeightKg,
  });

  factory ListingItem.fromMap(Map<String, dynamic> m) {
    return ListingItem(
      material: m['material'] as String,
      label: (m['label'] ?? '') as String,
      estMinKg: toDouble(m['est_min_kg']),
      estMaxKg: toDouble(m['est_max_kg']),
      acceptedRate: m['accepted_rate'] == null ? null : toDouble(m['accepted_rate']),
      finalWeightKg: m['final_weight_kg'] == null ? null : toDouble(m['final_weight_kg']),
    );
  }

  double get middleKg => (estMinKg + estMaxKg) / 2;
}

// A photo of the scrap (table "listing_photos"); the file is in Supabase Storage.
class ListingPhoto {
  final int id;
  final String path;
  final String angle;
  ListingPhoto({required this.id, required this.path, required this.angle});

  factory ListingPhoto.fromMap(Map<String, dynamic> m) {
    return ListingPhoto(id: m['id'] as int, path: m['path'] as String, angle: (m['angle'] ?? 'other') as String);
  }
}

// One step of the pickup timeline (table "listing_events").
class ListingEvent {
  final String status;
  final String note;
  final DateTime? createdAt;
  ListingEvent({required this.status, required this.note, this.createdAt});

  factory ListingEvent.fromMap(Map<String, dynamic> m) {
    return ListingEvent(
      status: m['status'] as String,
      note: (m['note'] ?? '') as String,
      createdAt: toDate(m['created_at']),
    );
  }
}

// The exact address (table "listing_locations"): only seller / chosen collector / admin get it.
class ListingLocation {
  final double lat;
  final double lng;
  final String address;
  final String landmark;
  final String gateNote;
  ListingLocation({
    required this.lat,
    required this.lng,
    required this.address,
    required this.landmark,
    required this.gateNote,
  });

  factory ListingLocation.fromMap(Map<String, dynamic> m) {
    return ListingLocation(
      lat: toDouble(m['lat']),
      lng: toDouble(m['lng']),
      address: (m['address'] ?? '') as String,
      landmark: (m['landmark'] ?? '') as String,
      gateNote: (m['gate_note'] ?? '') as String,
    );
  }
}

class Listing {
  final String id;
  final String sellerId;
  final String status;
  final String area;
  final String city;
  final double approxLat;
  final double approxLng;
  final DateTime biddingClosesAt;
  final DateTime? createdAt;
  final String? acceptedBidId;
  final double? totalAmount;
  final String? scheduleId;
  final List<ListingItem> items;
  final List<ListingPhoto> photos;
  final int bidCount; // only meaningful for the seller (bids are sealed)
  String sellerName;

  Listing({
    required this.id,
    required this.sellerId,
    required this.status,
    required this.area,
    required this.city,
    required this.approxLat,
    required this.approxLng,
    required this.biddingClosesAt,
    this.createdAt,
    this.acceptedBidId,
    this.totalAmount,
    this.scheduleId,
    this.items = const [],
    this.photos = const [],
    this.bidCount = 0,
    this.sellerName = '',
  });

  factory Listing.fromMap(Map<String, dynamic> m) {
    final items = (m['listing_items'] as List? ?? [])
        .map((e) => ListingItem.fromMap(e as Map<String, dynamic>))
        .toList();
    final photos = (m['listing_photos'] as List? ?? [])
        .map((e) => ListingPhoto.fromMap(e as Map<String, dynamic>))
        .toList();
    int count = 0;
    final bids = m['bids'];
    if (bids is List && bids.isNotEmpty && bids.first is Map && (bids.first as Map).containsKey('count')) {
      count = (bids.first as Map)['count'] as int;
    }
    return Listing(
      id: m['id'] as String,
      sellerId: m['seller_id'] as String,
      status: m['status'] as String,
      area: (m['area'] ?? '') as String,
      city: (m['city'] ?? '') as String,
      approxLat: toDouble(m['approx_lat']),
      approxLng: toDouble(m['approx_lng']),
      biddingClosesAt: DateTime.parse(m['bidding_closes_at'] as String),
      createdAt: toDate(m['created_at']),
      acceptedBidId: m['accepted_bid_id'] as String?,
      totalAmount: m['total_amount'] == null ? null : toDouble(m['total_amount']),
      scheduleId: m['schedule_id'] as String?,
      items: items,
      photos: photos,
      bidCount: count,
    );
  }

  String get place => [area, city].where((s) => s.isNotEmpty).join(', ');
  String get materialsText => items.map((i) => itemTitle(i.material, i.label)).join(', ');
  double get estimatedKgMiddle => items.fold(0, (sum, i) => sum + i.middleKg);
}
