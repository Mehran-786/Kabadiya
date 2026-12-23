import '../models/misc_models.dart';
import 'supabase_service.dart';

// Weekly repeat pickups for business sellers.
class ScheduleService {
  static Future<List<Schedule>> mine() async {
    final rows = await db.from('schedules').select().eq('seller_id', myId).order('weekday');
    return rows.map((r) => Schedule.fromMap(r)).toList();
  }

  static Future<void> create({
    required int weekday,
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> place,
  }) async {
    await db.from('schedules').insert({
      'seller_id': myId,
      'weekday': weekday,
      'items': items,
      'address': place['address'],
      'area': place['area'],
      'city': place['city'],
      'landmark': place['landmark'],
      'gate_note': place['gate_note'],
      'lat': place['lat'],
      'lng': place['lng'],
    });
  }

  static Future<void> setActive(String id, bool active) async {
    await db.from('schedules').update({'active': active}).eq('id', id);
  }

  static Future<void> delete(String id) async {
    await db.from('schedules').delete().eq('id', id);
  }

  // Creates today's listings for schedules that are due. Returns how many were made.
  static Future<int> runDue() async {
    final n = await db.rpc('create_recurring_listings');
    return (n as num).toInt();
  }
}
