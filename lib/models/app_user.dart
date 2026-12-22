import '../utils/format.dart';

// One row of the "profiles" table.
class AppUser {
  final String id;
  final String email;
  final String fullName;
  final String phone;
  final String role; // household | business | collector | admin
  final String verificationStatus; // pending | approved | rejected
  final String? businessName;
  final String? businessType;
  final DateTime? createdAt;

  AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.role,
    required this.verificationStatus,
    this.businessName,
    this.businessType,
    this.createdAt,
  });

  factory AppUser.fromMap(Map<String, dynamic> m) {
    return AppUser(
      id: m['id'] as String,
      email: (m['email'] ?? '') as String,
      fullName: (m['full_name'] ?? '') as String,
      phone: (m['phone'] ?? '') as String,
      role: (m['role'] ?? 'household') as String,
      verificationStatus: (m['verification_status'] ?? 'pending') as String,
      businessName: m['business_name'] as String?,
      businessType: m['business_type'] as String?,
      createdAt: toDate(m['created_at']),
    );
  }

  bool get isSeller => role == 'household' || role == 'business';
  bool get isCollector => role == 'collector';
  bool get isAdmin => role == 'admin';
  bool get isApproved => verificationStatus == 'approved';
}
