// lib/services/plan_entitlement_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PlanEntitlementService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // 🌟 యూజర్ ప్లాన్ డేటాను గమనించడం
  static Stream<Map<String, dynamic>> getUserEntitlements() {
    String uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return Stream.value({});

    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return {};
      final data = doc.data()!;
      final String plan = (data['vipPlan'] ?? 'none').toString().toLowerCase();
      final bool isAdmin = data['isAdmin'] == true;

      // 🌟 Power-ups Expiry Check (Profile Boost 24 hours)
      bool isBoostActive = false;
      if (data['profileBoostEndsAt'] != null) {
        DateTime endsAt = (data['profileBoostEndsAt'] as Timestamp).toDate();
        isBoostActive = endsAt.isAfter(DateTime.now());
      }

      return {
        // VIP Plan Hierarchy
        'plan': plan,
        'isAdmin': isAdmin,
        'noBannerAds':
            isAdmin || ['bronze', 'silver', 'gold', 'platinum'].contains(plan),
        'premiumBadge':
            isAdmin || ['bronze', 'silver', 'gold', 'platinum'].contains(plan),
        'exclusiveStickers':
            isAdmin || ['bronze', 'silver', 'gold', 'platinum'].contains(plan),
        'profileFrame':
            isAdmin || ['silver', 'gold', 'platinum'].contains(plan),
        'hdVideoUploads':
            isAdmin || ['silver', 'gold', 'platinum'].contains(plan),
        'customThemes': isAdmin || ['gold', 'platinum'].contains(plan),
        'liveStreaming': isAdmin || ['platinum'].contains(plan),
        'businessTools': isAdmin || ['platinum'].contains(plan),

        // Power-ups Entitlements
        'isVerified':
            isAdmin ||
            (data['isVerified'] == true) ||
            ['gold', 'platinum'].contains(plan),
        'isProfileBoosted': isAdmin || isBoostActive,
        'hasMatrimonyPremium': isAdmin || (data['hasMatrimonyPremium'] == true),
      };
    });
  }
}
