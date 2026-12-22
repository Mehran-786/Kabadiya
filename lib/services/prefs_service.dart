import 'package:shared_preferences/shared_preferences.dart';

// SharedPreferences is used only for small settings, never as the database.
class PrefsService {
  static Future<String> savedEmail() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('saved_email') ?? '';
  }

  static Future<void> saveEmail(String email) async {
    final p = await SharedPreferences.getInstance();
    if (email.isEmpty) {
      await p.remove('saved_email');
    } else {
      await p.setString('saved_email', email);
    }
  }

  // Shows the welcome slides only the first time.
  static Future<bool> seenWelcome() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('seen_welcome') ?? false;
  }

  static Future<void> setSeenWelcome() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_welcome', true);
  }

  // Dark mode: null = never chosen (then the phone's own setting is used).
  static Future<bool?> darkMode() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('dark_mode');
  }

  static Future<void> setDarkMode(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark_mode', value);
  }

  // The role tutorial is shown once per account (after the first sign-in on this phone).
  static Future<bool> seenTutorial(String userId) async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('seen_tutorial_$userId') ?? false;
  }

  static Future<void> setSeenTutorial(String userId) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_tutorial_$userId', true);
  }
}
