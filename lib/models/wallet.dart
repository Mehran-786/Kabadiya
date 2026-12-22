import '../utils/format.dart';

// A row of the wallet ledger. Balance = sum of all rows.
class LedgerEntry {
  final int id;
  final double amount;
  final String kind; // topup | withdraw | payout | sale | refund
  final String note;
  final String reference;
  final DateTime? createdAt;
  LedgerEntry({required this.id, required this.amount, required this.kind, required this.note, this.reference = '', this.createdAt});

  factory LedgerEntry.fromMap(Map<String, dynamic> m) => LedgerEntry(
        id: m['id'] as int,
        amount: toDouble(m['amount']),
        kind: m['kind'] as String,
        note: (m['note'] ?? '') as String,
        reference: (m['reference'] ?? '') as String,
        createdAt: toDate(m['created_at']),
      );

  String get kindText {
    switch (kind) {
      case 'topup':
        return 'Top-up';
      case 'withdraw':
        return 'Withdrawal';
      case 'payout':
        return 'Paid for pickup';
      case 'sale':
        return 'Scrap sale';
      case 'refund':
        return 'Refund';
    }
    return kind;
  }
}

class Payment {
  final String id;
  final String listingId;
  final String sellerId;
  final String collectorId;
  final double amount;
  final DateTime? createdAt;
  final String reference;
  final String place;
  int? rating;
  String otherName;

  Payment({
    required this.id,
    required this.listingId,
    required this.sellerId,
    required this.collectorId,
    required this.amount,
    this.createdAt,
    this.reference = '',
    this.place = '',
    this.rating,
    this.otherName = '',
  });

  factory Payment.fromMap(Map<String, dynamic> m) {
    final l = m['listings'];
    String place = '';
    if (l is Map) {
      place = [l['area'], l['city']].where((s) => s != null && s.toString().isNotEmpty).join(', ');
    }
    return Payment(
      id: m['id'] as String,
      listingId: m['listing_id'] as String,
      sellerId: m['seller_id'] as String,
      collectorId: m['collector_id'] as String,
      amount: toDouble(m['amount']),
      createdAt: toDate(m['created_at']),
      reference: (m['reference'] ?? '') as String,
      place: place,
    );
  }
}

// Name and contact of the person behind a request (joined from "profiles").
class PersonInfo {
  final String name;
  final String email;
  final String phone;
  PersonInfo({this.name = '', this.email = '', this.phone = ''});

  factory PersonInfo.fromMap(dynamic m) {
    if (m is! Map) return PersonInfo();
    return PersonInfo(
      name: (m['full_name'] ?? '') as String,
      email: (m['email'] ?? '') as String,
      phone: (m['phone'] ?? '') as String,
    );
  }
}

// A collector's request to add money (table "topup_requests"). Money moves only after admin approval.
class TopupRequest {
  final String id;
  final String collectorId;
  final double amount;
  final String senderName;
  final String transactionId;
  final String screenshotPath;
  final String status; // pending | approved | rejected
  final String rejectReason;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final PersonInfo collector;

  TopupRequest({
    required this.id,
    required this.collectorId,
    required this.amount,
    required this.senderName,
    required this.transactionId,
    required this.screenshotPath,
    required this.status,
    this.rejectReason = '',
    this.createdAt,
    this.reviewedAt,
    required this.collector,
  });

  factory TopupRequest.fromMap(Map<String, dynamic> m) => TopupRequest(
        id: m['id'] as String,
        collectorId: m['collector_id'] as String,
        amount: toDouble(m['amount']),
        senderName: m['sender_name'] as String,
        transactionId: m['transaction_id'] as String,
        screenshotPath: m['screenshot_path'] as String,
        status: m['status'] as String,
        rejectReason: (m['reject_reason'] ?? '') as String,
        createdAt: toDate(m['created_at']),
        reviewedAt: toDate(m['reviewed_at']),
        collector: PersonInfo.fromMap(m['profiles']),
      );
}

// A withdrawal with the account the money must be sent to (table "withdrawals").
class Withdrawal {
  final String id;
  final String userId;
  final double amount;
  final String method; // easypaisa | jazzcash | bank
  final String accountTitle;
  final String accountNumber;
  final String bankName;
  final String status; // requested | paid | rejected
  final String adminReference;
  final String rejectReason;
  final DateTime? createdAt;
  final DateTime? handledAt;
  final PersonInfo user;

  Withdrawal({
    required this.id,
    required this.userId,
    required this.amount,
    required this.method,
    required this.accountTitle,
    required this.accountNumber,
    this.bankName = '',
    required this.status,
    this.adminReference = '',
    this.rejectReason = '',
    this.createdAt,
    this.handledAt,
    required this.user,
  });

  factory Withdrawal.fromMap(Map<String, dynamic> m) => Withdrawal(
        id: m['id'] as String,
        userId: m['user_id'] as String,
        amount: toDouble(m['amount']),
        method: m['method'] as String,
        accountTitle: m['account_title'] as String,
        accountNumber: m['account_number'] as String,
        bankName: (m['bank_name'] ?? '') as String,
        status: m['status'] as String,
        adminReference: (m['admin_reference'] ?? '') as String,
        rejectReason: (m['reject_reason'] ?? '') as String,
        createdAt: toDate(m['created_at']),
        handledAt: toDate(m['handled_at']),
        user: PersonInfo.fromMap(m['profiles']),
      );

  String get methodName => payoutMethodNames[method] ?? method;

  // Where the money goes, in one line.
  String get accountLine => method == 'bank' ? '$bankName, $accountNumber' : accountNumber;
}
