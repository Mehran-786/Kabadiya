import '../utils/format.dart';

class BidItem {
  final String material;
  final double ratePerKg;
  BidItem({required this.material, required this.ratePerKg});

  factory BidItem.fromMap(Map<String, dynamic> m) =>
      BidItem(material: m['material'] as String, ratePerKg: toDouble(m['rate_per_kg']));
}

class Bid {
  final String id;
  final String listingId;
  final String collectorId;
  final String status; // pending | accepted | rejected
  final String note;
  final DateTime? createdAt;
  final List<BidItem> items;
  String collectorName;
  double ratingAvg;
  int ratingCount;

  Bid({
    required this.id,
    required this.listingId,
    required this.collectorId,
    required this.status,
    required this.note,
    this.createdAt,
    this.items = const [],
    this.collectorName = '',
    this.ratingAvg = 0,
    this.ratingCount = 0,
  });

  factory Bid.fromMap(Map<String, dynamic> m) {
    return Bid(
      id: m['id'] as String,
      listingId: m['listing_id'] as String,
      collectorId: m['collector_id'] as String,
      status: m['status'] as String,
      note: (m['note'] ?? '') as String,
      createdAt: toDate(m['created_at']),
      items: (m['bid_items'] as List? ?? [])
          .map((e) => BidItem.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  double rateFor(String material) {
    for (final i in items) {
      if (i.material == material) return i.ratePerKg;
    }
    return 0;
  }
}
