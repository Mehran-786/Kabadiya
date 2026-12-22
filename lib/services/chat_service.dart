import '../models/misc_models.dart';
import 'supabase_service.dart';

class ChatService {
  // The latest 300 messages, NEWEST FIRST (the chat list is drawn from the bottom up).
  static Future<List<ChatMessage>> messages(String listingId) async {
    final rows = await db.from('messages').select().eq('listing_id', listingId).order('id', ascending: false).limit(300);
    final list = rows.map((r) => ChatMessage.fromMap(r)).toList();
    // newest first by time (id breaks ties), so the order never depends on the database
    list.sort((a, b) {
      final byTime = (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
    return list;
  }

  static Future<void> send(String listingId, String text) async {
    await db.rpc('send_message', params: {'p_listing': listingId, 'p_body': text});
  }

  static Future<void> markRead(String listingId) async {
    await db.rpc('mark_chat_read', params: {'p_listing': listingId});
  }
}
