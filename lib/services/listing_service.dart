import '../models/bid.dart';
import '../models/listing.dart';
import 'supabase_service.dart';

const String _listingColumns = '*, listing_items(*), listing_photos(*)';

class ListingService {
  // Closes old listings (24 hours, or no bid after 30 minutes). Safe to call often.
  static Future<void> expireOld() async {
    try {
      await db.rpc('expire_listings');
    } catch (_) {
      // not important for the screen, ignore
    }
  }

  // Seller: my listings (admin sees all). Optional status filter.
  static Future<List<Listing>> sellerListings({String? status, bool all = false}) async {
    await expireOld();
    var query = db.from('listings').select('$_listingColumns, bids(count)');
    if (!all) query = query.eq('seller_id', myId);
    if (status != null) query = query.eq('status', status);
    final rows = await query.order('created_at', ascending: false).limit(200);
    final list = rows.map((r) => Listing.fromMap(r)).toList();
    final names = await namesOf(list.map((l) => l.sellerId).toList());
    for (final l in list) {
      l.sellerName = names[l.sellerId] ?? '';
    }
    return list;
  }

  // Collector: open listings I can bid on, with my own bid (bids are sealed).
  static Future<List<Listing>> openForCollector({String? material}) async {
    await expireOld();
    final rows = await db
        .from('listings')
        .select(_listingColumns)
        .eq('status', 'open')
        .gt('bidding_closes_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .limit(100);
    var list = rows.map((r) => Listing.fromMap(r)).toList();
    if (material != null) {
      list = list.where((l) => l.items.any((i) => i.material == material)).toList();
    }
    return list;
  }

  // One listing with everything the detail screen needs.
  static Future<Listing> getListing(String id) async {
    final row = await db.from('listings').select(_listingColumns).eq('id', id).single();
    final listing = Listing.fromMap(row);
    final names = await namesOf([listing.sellerId]);
    listing.sellerName = names[listing.sellerId] ?? '';
    return listing;
  }

  static Future<ListingLocation?> getLocation(String id) async {
    final row = await db.from('listing_locations').select().eq('listing_id', id).maybeSingle();
    return row == null ? null : ListingLocation.fromMap(row);
  }

  static Future<List<ListingEvent>> getEvents(String id) async {
    final rows = await db.from('listing_events').select().eq('listing_id', id).order('id');
    return rows.map((r) => ListingEvent.fromMap(r)).toList();
  }

  // The bid the seller accepted (to show collector name and rating).
  static Future<Bid?> acceptedBid(Listing l) async {
    if (l.acceptedBidId == null) return null;
    final row = await db.from('bids').select('*, bid_items(*)').eq('id', l.acceptedBidId!).maybeSingle();
    if (row == null) return null;
    final bid = Bid.fromMap(row);
    final names = await namesOf([bid.collectorId]);
    bid.collectorName = names[bid.collectorId] ?? '';
    final r = await db.from('collector_ratings').select().eq('collector_id', bid.collectorId).maybeSingle();
    if (r != null) {
      bid.ratingAvg = (r['rating_avg'] as num).toDouble();
      bid.ratingCount = r['rating_count'] as int;
    }
    return bid;
  }

  // payload format is explained in supabase/schema.sql (create_listing)
  static Future<String> create(Map<String, dynamic> payload) async {
    final id = await db.rpc('create_listing', params: {'p': payload});
    return id as String;
  }

  static Future<void> setStatus(String listingId, String status, {String note = ''}) async {
    await db.rpc('set_status', params: {'p_listing': listingId, 'p_status': status, 'p_note': note});
  }

  static Future<double> submitWeights(String listingId, Map<String, double> weights) async {
    final list = weights.entries.map((e) => {'material': e.key, 'weight_kg': e.value}).toList();
    final total = await db.rpc('submit_weights', params: {'p_listing': listingId, 'p_weights': list});
    return (total as num).toDouble();
  }

  // Collector: accepted jobs (my accepted bids) with their listing and exact location.
  static Future<List<Listing>> collectorJobs() async {
    await expireOld();
    final rows = await db
        .from('bids')
        .select('listing_id, listings(*, listing_items(*), listing_photos(*))')
        .eq('collector_id', myId)
        .eq('status', 'accepted')
        .order('created_at', ascending: false);
    final list = <Listing>[];
    for (final r in rows) {
      if (r['listings'] != null) list.add(Listing.fromMap(r['listings'] as Map<String, dynamic>));
    }
    final names = await namesOf(list.map((l) => l.sellerId).toList());
    for (final l in list) {
      l.sellerName = names[l.sellerId] ?? '';
    }
    return list;
  }

  static Future<Map<String, ListingLocation>> locationsFor(List<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await db.from('listing_locations').select().inFilter('listing_id', ids);
    return {for (final r in rows) r['listing_id'] as String: ListingLocation.fromMap(r)};
  }
}
