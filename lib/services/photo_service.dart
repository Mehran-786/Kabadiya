import 'dart:io';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import 'supabase_service.dart';

// Picking photos (camera / gallery) and storing them in Supabase Storage.
class PhotoService {
  static final ImagePicker _picker = ImagePicker();

  static Future<File?> pickFromCamera() async {
    final x = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
    return x == null ? null : File(x.path);
  }

  // One picture from the gallery (used for payment screenshots).
  static Future<File?> pickOneFromGallery() async {
    final x = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    return x == null ? null : File(x.path);
  }

  // One picture as XFile (works on phones and on the web), used for material pictures.
  static Future<XFile?> pickPicture() =>
      _picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);

  // Uploads picture bytes to the photo bucket and returns the public web address.
  static Future<String> uploadBytes(String path, List<int> bytes) async {
    await db.storage.from(AppConfig.photoBucket).uploadBinary(path, Uint8List.fromList(bytes),
        fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return urlOf(path);
  }

  static Future<List<File>> pickFromGallery() async {
    final xs = await _picker.pickMultiImage(maxWidth: 1600, imageQuality: 80, limit: 8);
    return xs.map((x) => File(x.path)).toList();
  }

  // Uploads one file to  <my id>/<listing id>/<time>.jpg  and saves a row in listing_photos.
  static Future<void> upload(String listingId, File file, String angle) async {
    final path = '$myId/$listingId/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await db.storage.from(AppConfig.photoBucket).upload(path, file, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    await db.from('listing_photos').insert({'listing_id': listingId, 'path': path, 'angle': angle});
  }

  static Future<void> delete(int photoId, String path) async {
    await db.storage.from(AppConfig.photoBucket).remove([path]);
    await db.from('listing_photos').delete().eq('id', photoId);
  }

  // The public web address of a stored photo, used with Image.network.
  static String urlOf(String path) => db.storage.from(AppConfig.photoBucket).getPublicUrl(path);
}
