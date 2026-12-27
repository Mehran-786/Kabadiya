import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_user.dart';
import 'supabase_service.dart';

// Everything about logging in, registering and passwords.
class AuthService {
  static Future<void> register({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String role,
    String businessName = '',
    String businessType = '',
  }) async {
    final response = await db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'role': role,
        'business_name': businessName.trim(),
        'business_type': businessType.trim(),
      },
    );
    // When "Confirm email" is ON in Supabase there is no session yet.
    if (response.session == null) {
      throw Exception('Account created. Please confirm your email, then log in.');
    }
  }

  static Future<void> login(String email, String password) async {
    await db.auth.signInWithPassword(email: email.trim(), password: password);
  }

  static Future<void> logout() async {
    await db.auth.signOut();
  }

  // Step 1 of "forgot password": Supabase emails a 6 digit code.
  static Future<void> sendResetCode(String email) async {
    await db.auth.resetPasswordForEmail(email.trim());
  }

  // Step 2: check the code, then set the new password.
  static Future<void> resetPassword(String email, String code, String newPassword) async {
    await db.auth.verifyOTP(type: OtpType.recovery, email: email.trim(), token: code.trim());
    await db.auth.updateUser(UserAttributes(password: newPassword));
    await db.auth.signOut();
  }

  static Future<void> changePassword(String newPassword) async {
    await db.auth.updateUser(UserAttributes(password: newPassword));
  }

  // The profile row of the logged-in user.
  // Without internet the request could wait for minutes, so it stops after 10 seconds.
  static Future<AppUser?> currentProfile() async {
    if (myId.isEmpty) return null;
    final row = await db.from('profiles').select().eq('id', myId).maybeSingle().timeout(const Duration(seconds: 10));
    return row == null ? null : AppUser.fromMap(row);
  }

  static Future<void> updateProfile({
    required String fullName,
    required String phone,
    String? businessName,
    String? businessType,
  }) async {
    final changes = <String, dynamic>{'full_name': fullName.trim(), 'phone': phone.trim()};
    if (businessName != null) changes['business_name'] = businessName.trim();
    if (businessType != null) changes['business_type'] = businessType.trim();
    await db.from('profiles').update(changes).eq('id', myId);
  }
}
