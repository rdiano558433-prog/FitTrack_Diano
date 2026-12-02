import 'package:cloud_firestore/cloud_firestore.dart';
import '_util.dart';

enum UserRole { member, coach, staff, owner }

UserRole roleFromString(String? s) =>
    UserRole.values.firstWhere((r) => r.name == s, orElse: () => UserRole.member);

class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final UserRole role;
  final bool active;
  final String? photoUrl;
  final String? memberId;
  final String membershipStatus; // none | active | expired
  final String? membershipPlanId;
  final String? membershipPlanName;
  final String? membershipCode;
  final String? currentMembershipId;
  final DateTime? membershipStart;
  final DateTime? membershipEnd;
  final DateTime? createdAt;

  AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.role,
    required this.active,
    this.photoUrl,
    this.memberId,
    this.membershipStatus = 'none',
    this.membershipPlanId,
    this.membershipPlanName,
    this.membershipCode,
    this.currentMembershipId,
    this.membershipStart,
    this.membershipEnd,
    this.createdAt,
  });

  /// Effective status considering the expiration date (client clock).
  String get effectiveStatus {
    if (membershipStatus == 'active' && membershipEnd != null && membershipEnd!.isBefore(DateTime.now())) {
      return 'expired';
    }
    return membershipStatus;
  }

  bool get hasActiveMembership => effectiveStatus == 'active';

  String get qrPayload => 'FITTRACK:$uid:$memberId';

  factory AppUser.fromDoc(DocumentSnapshot doc) {
    final d = (doc.data() as Map<String, dynamic>?) ?? {};
    return AppUser(
      uid: doc.id,
      fullName: d['fullName'] ?? '',
      email: d['email'] ?? '',
      phone: d['phone'] ?? '',
      role: roleFromString(d['role']),
      active: d['active'] ?? true,
      photoUrl: d['photoUrl'],
      memberId: d['memberId'],
      membershipStatus: d['membershipStatus'] ?? 'none',
      membershipPlanId: d['membershipPlanId'],
      membershipPlanName: d['membershipPlanName'],
      membershipCode: d['membershipCode'],
      currentMembershipId: d['currentMembershipId'],
      membershipStart: tsToDate(d['membershipStart']),
      membershipEnd: tsToDate(d['membershipEnd']),
      createdAt: tsToDate(d['createdAt']),
    );
  }
}
