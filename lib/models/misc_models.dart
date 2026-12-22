import '../utils/format.dart';
import 'listing.dart';

// Chat message (table "messages").
class ChatMessage {
  final int id;
  final String senderId;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;
  ChatMessage({required this.id, required this.senderId, required this.body, this.createdAt, this.readAt});

  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(
        id: m['id'] as int,
        senderId: m['sender_id'] as String,
        body: m['body'] as String,
        createdAt: toDate(m['created_at']),
        readAt: toDate(m['read_at']),
      );
}

// Dispute (table "disputes").
class Dispute {
  final String id;
  final String listingId;
  final String raisedBy;
  final String reason;
  final String status; // open | resolved
  final String? outcome;
  final String resolutionNote;
  final DateTime? createdAt;
  String raisedByName;
  String place;
  double? totalAmount;
  List<String> messages;

  Dispute({
    required this.id,
    required this.listingId,
    required this.raisedBy,
    required this.reason,
    required this.status,
    this.outcome,
    this.resolutionNote = '',
    this.createdAt,
    this.raisedByName = '',
    this.place = '',
    this.totalAmount,
    this.messages = const [],
  });

  factory Dispute.fromMap(Map<String, dynamic> m) {
    String place = '';
    double? total;
    final l = m['listings'];
    if (l is Map) {
      place = [l['area'], l['city']].where((s) => s != null && s.toString().isNotEmpty).join(', ');
      total = l['total_amount'] == null ? null : toDouble(l['total_amount']);
    }
    return Dispute(
      id: m['id'] as String,
      listingId: m['listing_id'] as String,
      raisedBy: m['raised_by'] as String,
      reason: m['reason'] as String,
      status: m['status'] as String,
      outcome: m['outcome'] as String?,
      resolutionNote: (m['resolution_note'] ?? '') as String,
      createdAt: toDate(m['created_at']),
      place: place,
      totalAmount: total,
    );
  }
}

// One row of "current_rates" / "rates".
class Rate {
  final int id;
  final String material;
  final double ratePerKg;
  final DateTime? createdAt;
  Rate({required this.id, required this.material, required this.ratePerKg, this.createdAt});

  factory Rate.fromMap(Map<String, dynamic> m) => Rate(
        id: m['id'] as int,
        material: m['material'] as String,
        ratePerKg: toDouble(m['rate_per_kg']),
        createdAt: toDate(m['created_at']),
      );
}

// Weekly repeat pickup (table "schedules").
class Schedule {
  final String id;
  final int weekday; // 0 = Sunday
  final List<ListingItem> items;
  final String address;
  final String area;
  final String city;
  final bool active;
  final DateTime? lastCreatedOn;

  Schedule({
    required this.id,
    required this.weekday,
    required this.items,
    required this.address,
    required this.area,
    required this.city,
    required this.active,
    this.lastCreatedOn,
  });

  factory Schedule.fromMap(Map<String, dynamic> m) => Schedule(
        id: m['id'] as String,
        weekday: m['weekday'] as int,
        items: (m['items'] as List).map((e) => ListingItem.fromMap(e as Map<String, dynamic>)).toList(),
        address: (m['address'] ?? '') as String,
        area: (m['area'] ?? '') as String,
        city: (m['city'] ?? '') as String,
        active: m['active'] as bool,
        lastCreatedOn: toDate(m['last_created_on']),
      );
}

class AppNotification {
  final int id;
  final String kind;
  final String title;
  final String body;
  final String? listingId;
  bool isRead;
  final DateTime? createdAt;

  AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.listingId,
    required this.isRead,
    this.createdAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> m) => AppNotification(
        id: m['id'] as int,
        kind: m['kind'] as String,
        title: m['title'] as String,
        body: (m['body'] ?? '') as String,
        listingId: m['listing_id'] as String?,
        isRead: m['is_read'] as bool,
        createdAt: toDate(m['created_at']),
      );
}

class ActivityEntry {
  final String action;
  final String detail;
  final String role;
  final DateTime? createdAt;
  ActivityEntry({required this.action, required this.detail, required this.role, this.createdAt});

  factory ActivityEntry.fromMap(Map<String, dynamic> m) => ActivityEntry(
        action: m['action'] as String,
        detail: (m['detail'] ?? '') as String,
        role: (m['role'] ?? 'system') as String,
        createdAt: toDate(m['created_at']),
      );
}
