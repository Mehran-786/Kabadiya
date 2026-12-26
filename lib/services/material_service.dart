import 'package:image_picker/image_picker.dart';
import '../utils/format.dart';
import 'photo_service.dart';
import 'rate_service.dart';
import 'supabase_service.dart';

// Scrap materials (table "materials"). Everybody can read them, only the admin can add new ones.
// The list is kept in materialKeys / materialNames / materialImages (utils/format.dart).
class MaterialService {
  // Loads the list from the database. Called when the app starts and when the table changes.
  static Future<void> load() async {
    final rows = await db.from('materials').select().order('created_at', ascending: true).order('key', ascending: true);
    // built-in materials keep their usual order, the admin's new ones come after them
    final fromDb = rows.map((r) => r['key'] as String).toSet();
    final keys = [for (final k in builtInMaterials) if (fromDb.contains(k)) k];
    for (final r in rows) {
      final key = r['key'] as String;
      if (key == 'other') continue; // "Other" always stays last
      if (!builtInMaterials.contains(key)) keys.add(key);
      materialNames[key] = r['name'] as String;
      final url = r['image_url'] as String?;
      if (url != null && url.isNotEmpty) materialImages[key] = url;
    }
    if (keys.isEmpty) return;
    materialKeys
      ..clear()
      ..addAll(keys)
      ..add('other');
  }

  // "Old TV set" -> "old_tv_set"
  static String keyFromName(String name) {
    final key = name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    return key.length > 30 ? key.substring(0, 30) : key;
  }

  // Admin: new material with an optional picture and its first rate.
  static Future<void> add({required String name, required double ratePerKg, XFile? picture}) async {
    final key = keyFromName(name);
    if (key.length < 2) throw Exception('Use a name with at least 2 letters or numbers');
    if (materialKeys.contains(key)) throw Exception('${materialName(key)} is already in the list');
    String? url;
    if (picture != null) {
      // stored in the admin's own folder of the photo bucket
      final path = '$myId/materials/$key-${DateTime.now().millisecondsSinceEpoch}.jpg';
      url = await PhotoService.uploadBytes(path, await picture.readAsBytes());
    }
    await db.from('materials').insert({'key': key, 'name': name.trim(), 'image_url': url, 'created_by': myId});
    await RateService.add(key, ratePerKg);
    await load();
  }
}
