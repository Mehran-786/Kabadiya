import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

// Shortcut to the one Supabase client used everywhere in the app.
SupabaseClient get db => Supabase.instance.client;

// The id of the logged-in user (or empty text when nobody is logged in).
String get myId => db.auth.currentUser?.id ?? '';

// Turns any error into a short message that is safe to show on screen.
String errorText(Object e) {
  if (e is PostgrestException) {
    return e.message;
  }
  if (e is AuthException) {
    return e.message;
  }
  if (e is StorageException) {
    return e.message;
  }
  if (e is SocketException || e is TimeoutException) {
    return 'No internet connection. Please check your network and try again.';
  }
  final text = e.toString();
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return 'Cannot reach the server. Check your internet and the Supabase URL in lib/config/app_config.dart.';
  }
  return text.replaceFirst('Exception: ', '');
}

// Reads the names of many users from the safe view "public_profiles".
Future<Map<String, String>> namesOf(List<String?> ids) async {
  final clean = ids.whereType<String>().toSet().toList();
  if (clean.isEmpty) return {};
  final rows = await db.from('public_profiles').select('id, full_name, business_name').inFilter('id', clean);
  final result = <String, String>{};
  for (final r in rows) {
    final business = (r['business_name'] ?? '') as String;
    final name = (r['full_name'] ?? '') as String;
    result[r['id'] as String] = business.isNotEmpty ? '$business ($name)' : name;
  }
  return result;
}
