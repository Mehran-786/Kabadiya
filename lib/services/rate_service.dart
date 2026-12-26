import '../models/misc_models.dart';
import 'supabase_service.dart';

// Market rates. Everybody can read them, only admin can change them.
class RateService {
  static Future<List<Rate>> current() async {
    final rows = await db.from('current_rates').select().order('material');
    return rows.map((r) => Rate.fromMap(r)).toList();
  }

  // Newest first: the first row of each material is today's rate.
  static Future<List<Rate>> history() async {
    final rows = await db.from('rates').select().order('id', ascending: false).limit(100);
    return rows.map((r) => Rate.fromMap(r)).toList();
  }

  static Future<void> add(String material, double ratePerKg) async {
    await db.from('rates').insert({'material': material, 'rate_per_kg': ratePerKg, 'set_by': myId});
  }

  // Deleting the newest row brings back the previous rate.
  static Future<void> delete(int id) async {
    await db.from('rates').delete().eq('id', id);
  }
}
