import '../models/app_user.dart';
import '../models/misc_models.dart';
import '../models/wallet.dart';
import 'supabase_service.dart';

class AdminService {
  static Future<List<AppUser>> users({String? status}) async {
    var q = db.from('profiles').select();
    if (status != null) q = q.eq('verification_status', status);
    final rows = await q.order('created_at', ascending: false);
    return rows.map((r) => AppUser.fromMap(r)).toList();
  }

  static Future<void> setVerification(String userId, String status) async {
    await db.rpc('admin_set_verification', params: {'p_user': userId, 'p_status': status});
  }

  static Future<void> topUp(String userId, double amount) async {
    await db.rpc('admin_top_up', params: {'p_user': userId, 'p_amount': amount});
  }

  // ---- top-up requests and withdrawals (the admin reads all rows; RLS allows only admins) ----

  static Future<List<TopupRequest>> topups() async {
    final rows = await db.from('topup_requests').select('*, profiles:collector_id(full_name, email, phone)').order('created_at', ascending: false).limit(200);
    return rows.map((r) => TopupRequest.fromMap(r)).toList();
  }

  static Future<void> approveTopup(String id) async {
    await db.rpc('approve_topup', params: {'p_id': id});
  }

  static Future<void> rejectTopup(String id, String reason) async {
    await db.rpc('reject_topup', params: {'p_id': id, 'p_reason': reason});
  }

  static Future<List<Withdrawal>> withdrawals() async {
    final rows = await db.from('withdrawals').select('*, profiles:user_id(full_name, email, phone)').order('created_at', ascending: false).limit(200);
    return rows.map((r) => Withdrawal.fromMap(r)).toList();
  }

  static Future<void> payWithdrawal(String id, String reference) async {
    await db.rpc('admin_pay_withdrawal', params: {'p_id': id, 'p_reference': reference});
  }

  static Future<void> rejectWithdrawal(String id, String reason) async {
    await db.rpc('admin_reject_withdrawal', params: {'p_id': id, 'p_reason': reason});
  }

  // How many wallet requests wait for the admin (shown on the admin hub).
  static Future<int> pendingWalletRequests() async {
    final t = await db.from('topup_requests').select('id').eq('status', 'pending');
    final w = await db.from('withdrawals').select('id').eq('status', 'requested');
    return t.length + w.length;
  }

  static Future<Map<String, dynamic>> stats() async {
    final r = await db.rpc('admin_stats');
    return Map<String, dynamic>.from(r as Map);
  }

  static Future<List<ActivityEntry>> activity() async {
    final rows = await db.from('activity_log').select().order('id', ascending: false).limit(100);
    return rows.map((r) => ActivityEntry.fromMap(r)).toList();
  }

  // Every payment on the platform (admin can read all rows), with seller and collector names.
  static Future<List<Payment>> allPayments() async {
    final rows = await db.from('payments').select('*, listings(area, city)').order('created_at', ascending: false).limit(200);
    final list = rows.map((r) => Payment.fromMap(r)).toList();
    final names = await namesOf([for (final p in list) ...[p.sellerId, p.collectorId]]);
    for (final p in list) {
      final seller = names[p.sellerId] ?? '';
      final collector = names[p.collectorId] ?? '';
      p.otherName = '$seller -> $collector';
    }
    return list;
  }
}
