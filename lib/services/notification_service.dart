import '../models/misc_models.dart';
import 'supabase_service.dart';

class NotificationService {
  static Future<List<AppNotification>> mine() async {
    final rows = await db.from('notifications').select().eq('user_id', myId).order('id', ascending: false).limit(100);
    return rows.map((r) => AppNotification.fromMap(r)).toList();
  }

  // Used for the dot on the bell.
  static Future<int> unreadCount() async {
    final rows = await db.from('notifications').select('id').eq('user_id', myId).eq('is_read', false).limit(50);
    return rows.length;
  }

  static Future<void> markAllRead() async {
    await db.from('notifications').update({'is_read': true}).eq('user_id', myId).eq('is_read', false);
  }

  static Future<void> delete(int id) async {
    await db.from('notifications').delete().eq('id', id);
  }
}
