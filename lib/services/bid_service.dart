import '../models/bid.dart';
import '../models/listing.dart';
import 'supabase_service.dart';

class BidService {
  // Collector places (or replaces) a sealed bid: one rate per material.
  static Future<void> place(String listingId, Map<String, double> rates, String note) async {
    final items = rates.entries.map((e) => {'material': e.key, 'rate_per_kg': e.value}).toList();
    await db.rpc('place_bid', params: {'p_listing': listingId, 'p_items': items, 'p_note': note});
  }

  static Future<void> withdraw(String listingId) async {
    await db.rpc('withdraw_bid', params: {'p_listing': listingId});
  }

  // Collector: all my bids with the listing each one belongs to.
  static Future<List<MapEntry<Bid, Listing>>> myBids() async {
    final rows = await db
        .from('bids')
        .select('*, bid_items(*), listings(*, listing_items(*), listing_photos(*))')
        .eq('collector_id', myId)
        .order('created_at', ascending: false);
    final result = <MapEntry<Bid, Listing>>[];
    for (final r in rows) {
      if (r['listings'] == null) continue;
      result.add(MapEntry(Bid.fromMap(r), Listing.fromMap(r['listings'] as Map<String, dynamic>)));
    }
    return result;
  }

  // My bid on one listing (or null).
  static Future<Bid?> myBidOn(String listingId) async {
    final row = await db
        .from('bids')
        .select('*, bid_items(*)')
        .eq('listing_id', listingId)
        .eq('collector_id', myId)
        .maybeSingle();
    return row == null ? null : Bid.fromMap(row);
  }

  // Seller: every bid on my listing, best estimated total first.
  static Future<List<Bid>> forListing(Listing listing) async {
    final rows = await db.from('bids').select('*, bid_items(*)').eq('listing_id', listing.id);
    final bids = rows.map((r) => Bid.fromMap(r)).toList();
    final names = await namesOf(bids.map((b) => b.collectorId).toList());
    final ratings = await db.from('collector_ratings').select().inFilter('collector_id', bids.map((b) => b.collectorId).toList());
    for (final b in bids) {
      b.collectorName = names[b.collectorId] ?? '';
      for (final r in ratings) {
        if (r['collector_id'] == b.collectorId) {
          b.ratingAvg = (r['rating_avg'] as num).toDouble();
          b.ratingCount = r['rating_count'] as int;
        }
      }
    }
    bids.sort((a, b) => estimatedTotal(b, listing).compareTo(estimatedTotal(a, listing)));
    return bids;
  }

  // rate x middle of the estimated weight, summed over all materials
  static double estimatedTotal(Bid bid, Listing listing) {
    double sum = 0;
    for (final i in listing.items) {
      sum += bid.rateFor(i.material) * i.middleKg;
    }
    return sum;
  }

  static Future<void> accept(String listingId, String bidId) async {
    await db.rpc('accept_bid', params: {'p_listing': listingId, 'p_bid': bidId});
  }
}
