import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/listing.dart';
import '../models/wallet.dart';
import 'supabase_service.dart';

// Wallet, payments, and rating a pickup. Money moves only through RPC functions.
class WalletService {
  static Future<double> balance() async {
    final b = await db.rpc('my_balance');
    return (b as num).toDouble();
  }

  static Future<List<LedgerEntry>> ledger() async {
    final rows = await db.from('wallet_ledger').select().eq('user_id', myId).order('id', ascending: false).limit(100);
    return rows.map((r) => LedgerEntry.fromMap(r)).toList();
  }

  // Collector: send a top-up request. The wallet changes only after the admin approves it.
  // The screenshot goes to the private bucket first, inside my own folder.
  static Future<void> requestTopup({
    required double amount,
    required String senderName,
    required String transactionId,
    required File screenshot,
  }) async {
    final path = '$myId/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await db.storage
        .from(AppConfig.proofBucket)
        .upload(path, screenshot, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    try {
      await db.rpc('submit_topup', params: {
        'p_amount': amount,
        'p_sender': senderName,
        'p_txn': transactionId,
        'p_path': path,
      });
    } catch (e) {
      await db.storage.from(AppConfig.proofBucket).remove([path]); // do not keep a proof without a request
      rethrow;
    }
  }

  static Future<List<TopupRequest>> myTopups() async {
    final rows = await db.from('topup_requests').select('*, profiles:collector_id(full_name, email, phone)').eq('collector_id', myId).order('created_at', ascending: false);
    return rows.map((r) => TopupRequest.fromMap(r)).toList();
  }

  // A temporary link to a private payment screenshot (the owner and the admin can ask for it).
  static Future<String> proofUrl(String path) => db.storage.from(AppConfig.proofBucket).createSignedUrl(path, 600);

  // Money leaves the wallet at once; the admin then sends it to this account.
  static Future<void> withdraw({
    required double amount,
    required String method,
    required String accountTitle,
    required String accountNumber,
    String bankName = '',
  }) async {
    await db.rpc('request_withdrawal', params: {
      'p_amount': amount,
      'p_method': method,
      'p_title': accountTitle,
      'p_number': accountNumber,
      'p_bank': bankName,
    });
  }

  static Future<List<Withdrawal>> myWithdrawals() async {
    final rows = await db.from('withdrawals').select('*, profiles:user_id(full_name, email, phone)').eq('user_id', myId).order('created_at', ascending: false).limit(50);
    return rows.map((r) => Withdrawal.fromMap(r)).toList();
  }

  // Past payments of the logged-in user (as seller or as collector), with ratings.
  static Future<List<Payment>> payments() async {
    final rows = await db
        .from('payments')
        .select('*, listings(area, city)')
        .or('seller_id.eq.$myId,collector_id.eq.$myId')
        .order('created_at', ascending: false);
    final list = rows.map((r) => Payment.fromMap(r)).toList();
    final names = await namesOf(list.map((p) => p.sellerId == myId ? p.collectorId : p.sellerId).toList());
    final ratings = await db.from('ratings').select('listing_id, rating').inFilter('listing_id', list.map((p) => p.listingId).toList());
    for (final p in list) {
      p.otherName = names[p.sellerId == myId ? p.collectorId : p.sellerId] ?? '';
      for (final r in ratings) {
        if (r['listing_id'] == p.listingId) p.rating = r['rating'] as int;
      }
    }
    return list;
  }

  // Seller: weighed listings that wait for "approve payment".
  static Future<List<Listing>> awaitingApproval() async {
    final rows = await db
        .from('listings')
        .select('*, listing_items(*), listing_photos(*)')
        .eq('seller_id', myId)
        .eq('status', 'weighed')
        .order('updated_at', ascending: false);
    return rows.map((r) => Listing.fromMap(r)).toList();
  }

  static Future<void> approve(String listingId) async {
    await db.rpc('approve_payout', params: {'p_listing': listingId});
  }

  static Future<void> rate(String listingId, int stars, String comment) async {
    await db.rpc('rate_pickup', params: {'p_listing': listingId, 'p_rating': stars, 'p_comment': comment});
  }

  // Collector: ratings received.
  static Future<List<Map<String, dynamic>>> ratingsReceived() async {
    final rows = await db.from('ratings').select().eq('collector_id', myId).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  // Seller dashboard numbers (see seller_stats() in schema.sql).
  static Future<Map<String, dynamic>> sellerStats() async {
    final r = await db.rpc('seller_stats');
    return Map<String, dynamic>.from(r as Map);
  }
}
