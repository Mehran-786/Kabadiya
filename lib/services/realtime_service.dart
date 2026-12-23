import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'material_service.dart';
import 'supabase_service.dart';

// Live updates. Supabase tells the app the moment a row changes (a new bid, a payment, a status ...),
// so screens refresh by themselves without pulling down and without a timer.
// Row Level Security still applies: the app is only told about rows this user is allowed to read.
class RealtimeService {
  // Tables to watch. They must be added to the "supabase_realtime" publication (supabase/wallet_topup.sql).
  static const List<String> _tables = [
    'listings', 'listing_items', 'listing_photos', 'listing_events', 'bids', 'bid_items', 'messages',
    'wallet_ledger', 'payments', 'disputes', 'ratings', 'schedules', 'notifications',
    'topup_requests', 'withdrawals', 'profiles', 'rates', 'materials',
  ];

  // Screens listen to this; it goes up by one every time something changed.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static RealtimeChannel? _channel;

  // Call after login.
  static void start() {
    if (_channel != null) return;
    var channel = db.channel('kabadiya-changes');
    for (final table in _tables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        // a new material: load the list again first, then refresh the screens
        callback: (_) => table == 'materials' ? MaterialService.load().whenComplete(() => changes.value++) : changes.value++,
      );
    }
    var firstConnect = true;
    channel.subscribe((status, error) {
      if (status != RealtimeSubscribeStatus.subscribed) return;
      // After a lost connection something may have been missed: refresh once.
      if (!firstConnect) changes.value++;
      firstConnect = false;
    });
    _channel = channel;
  }

  // Call after logout.
  static Future<void> stop() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) await db.removeChannel(channel);
  }
}
