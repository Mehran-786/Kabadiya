import '../models/misc_models.dart';
import 'supabase_service.dart';

class DisputeService {
  static Future<void> raise(String listingId, String reason) async {
    await db.rpc('raise_dispute', params: {'p_listing': listingId, 'p_reason': reason});
  }

  // Admin: all disputes (optionally only open or resolved) with chat messages.
  static Future<List<Dispute>> all({String? status}) async {
    var q = db.from('disputes').select('*, listings(area, city, total_amount)');
    if (status != null) q = q.eq('status', status);
    final rows = await q.order('created_at', ascending: false);
    final list = rows.map((r) => Dispute.fromMap(r)).toList();
    final names = await namesOf(list.map((d) => d.raisedBy).toList());
    for (final d in list) {
      d.raisedByName = names[d.raisedBy] ?? '';
      final msgs = await db.from('messages').select('body').eq('listing_id', d.listingId).order('id').limit(20);
      d.messages = msgs.map((m) => m['body'] as String).toList();
    }
    return list;
  }

  static Future<Dispute?> forListing(String listingId) async {
    final row = await db
        .from('disputes')
        .select('*, listings(area, city, total_amount)')
        .eq('listing_id', listingId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Dispute.fromMap(row);
  }

  static Future<void> resolve(String disputeId, String outcome, String note) async {
    await db.rpc('resolve_dispute', params: {'p_dispute': disputeId, 'p_outcome': outcome, 'p_note': note});
  }
}
