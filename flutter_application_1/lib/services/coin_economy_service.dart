// lib/services/coin_economy_service.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

class CoinEconomyService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // =========================================================================
  // 🌟 1. DAILY UPLOAD REWARDS (Reel, Post, Audio, Story)
  // =========================================================================
  static Future<void> rewardUserForUpload(
    BuildContext context,
    String type,
  ) async {
    String uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    int rewardCoins = 0;
    String taskTitle = "";
    String dbKey = "";

    switch (type) {
      case 'story':
        rewardCoins = 5;
        taskTitle = "Story Uploaded";
        dbKey = "lastStoryDate";
        break;
      case 'post':
        rewardCoins = 5;
        taskTitle = "Image Post Uploaded";
        dbKey = "lastPostDate";
        break;
      case 'audio':
        rewardCoins = 5;
        taskTitle = "Audio Uploaded";
        dbKey = "lastAudioDate";
        break;
      case 'reel':
        rewardCoins = 10;
        taskTitle = "Reel Uploaded";
        dbKey = "lastReelDate";
        break;
      default:
        return;
    }

    try {
      var userDoc = await _firestore.collection('users').doc(uid).get();
      if (!userDoc.exists) return;
      var data = userDoc.data()!;

      if (data[dbKey] != null) {
        DateTime lastDate = (data[dbKey] as Timestamp).toDate();
        DateTime now = DateTime.now();
        if (lastDate.year == now.year &&
            lastDate.month == now.month &&
            lastDate.day == now.day) {
          debugPrint("Task '$type' already completed today. No coins awarded.");
          return;
        }
      }

      WriteBatch batch = _firestore.batch();
      DocumentReference userRef = _firestore.collection('users').doc(uid);
      DocumentReference transactionRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('transactions')
          .doc();

      batch.set(userRef, {
        'coins': FieldValue.increment(rewardCoins.toDouble()),
        dbKey: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      batch.set(transactionRef, {
        'title': '$taskTitle 🚀',
        'amount': rewardCoins.toDouble(),
        'isCredit': true,
        'type': 'upload_reward',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      if (context.mounted) {
        _showInstantCelebration(
          context,
          rewardCoins,
          "Awesome! Coins added for your upload.",
        );
      }
    } catch (e) {
      debugPrint("Error rewarding user for upload: $e");
    }
  }

  // =========================================================================
  // 🤝 2. REFERRAL SYSTEM REWARDS (Verification & Processing)
  // =========================================================================
  static Future<void> handleNewUserReferral({
    required String newUserId,
    required String? referralCode,
  }) async {
    if (referralCode == null || referralCode.trim().isEmpty) return;

    try {
      // కొత్త యూజర్ రిజిస్టర్ అయ్యేటప్పుడు రిఫరల్ కోడ్ చెక్ చేయడం
      var refQuery = await _firestore
          .collection('users')
          .where('referralCode', isEqualTo: referralCode.trim())
          .limit(1)
          .get();

      if (refQuery.docs.isNotEmpty) {
        String inviterUid = refQuery.docs.first.id;

        // ఇద్దరికీ కాయిన్స్ ఇచ్చే మాస్టర్ ఫంక్షన్ కాల్ చేయాలి
        await processReferralReward(inviterUid, newUserId);
      }
    } catch (e) {
      debugPrint("Error handling referral code check: $e");
    }
  }

  static Future<void> processReferralReward(
    String inviterUid,
    String newUserUid,
  ) async {
    try {
      WriteBatch batch = _firestore.batch();
      DocumentReference inviterRef = _firestore
          .collection('users')
          .doc(inviterUid);
      DocumentReference newUserRef = _firestore
          .collection('users')
          .doc(newUserUid);

      batch.update(inviterRef, {'coins': FieldValue.increment(100.0)});
      DocumentReference inviterTxRef = inviterRef
          .collection('transactions')
          .doc();
      batch.set(inviterTxRef, {
        'title': 'Referral Bonus (Invited a friend) 🤝',
        'amount': 100.0,
        'isCredit': true,
        'type': 'referral_bonus',
        'timestamp': FieldValue.serverTimestamp(),
      });

      batch.update(newUserRef, {'coins': FieldValue.increment(50.0)});
      DocumentReference newUserTxRef = newUserRef
          .collection('transactions')
          .doc();
      batch.set(newUserTxRef, {
        'title': 'Welcome Bonus (Joined via invite) 🎉',
        'amount': 50.0,
        'isCredit': true,
        'type': 'welcome_bonus',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();
    } catch (e) {
      debugPrint("Error processing referral: $e");
    }
  }

  // =========================================================================
  // 🎁 3. GIFTING SYSTEM (Sender -, Receiver +)
  // =========================================================================
  static Future<bool> sendGift({
    required String senderUid,
    required String receiverUid,
    required double amount,
    required String senderName,
    required String receiverName,
  }) async {
    try {
      var senderDoc = await _firestore.collection('users').doc(senderUid).get();
      if (!senderDoc.exists) return false;

      double senderBalance = (senderDoc.data()?['coins'] ?? 0.0).toDouble();
      bool isAdmin = senderDoc.data()?['isAdmin'] == true;

      if (!isAdmin && senderBalance < amount) return false;

      WriteBatch batch = _firestore.batch();
      DocumentReference senderRef = _firestore
          .collection('users')
          .doc(senderUid);
      DocumentReference receiverRef = _firestore
          .collection('users')
          .doc(receiverUid);

      if (!isAdmin) {
        batch.update(senderRef, {'coins': FieldValue.increment(-amount)});
      }

      DocumentReference senderTxRef = senderRef
          .collection('transactions')
          .doc();
      batch.set(senderTxRef, {
        'title': 'Sent Gift to $receiverName 🎁',
        'amount': amount,
        'isCredit': false,
        'type': 'gift_sent',
        'timestamp': FieldValue.serverTimestamp(),
      });

      batch.update(receiverRef, {'coins': FieldValue.increment(amount)});
      DocumentReference receiverTxRef = receiverRef
          .collection('transactions')
          .doc();
      batch.set(receiverTxRef, {
        'title': 'Gift received from $senderName 🎁',
        'amount': amount,
        'isCredit': true,
        'type': 'gift_received',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      return true;
    } catch (e) {
      debugPrint("Error sending gift: $e");
      return false;
    }
  }

  // =========================================================================
  // 🛍️ 4. STORE PURCHASES
  // =========================================================================
  static Future<bool> deductCoinsForPurchase(
    String itemName,
    double cost,
  ) async {
    String uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return false;
    try {
      var userDoc = await _firestore.collection('users').doc(uid).get();
      double coins = (userDoc.data()?['coins'] ?? 0.0).toDouble();
      bool isAdmin = userDoc.data()?['isAdmin'] == true;

      if (!isAdmin && coins < cost) return false;

      WriteBatch batch = _firestore.batch();
      DocumentReference userRef = _firestore.collection('users').doc(uid);

      if (!isAdmin) {
        batch.update(userRef, {'coins': FieldValue.increment(-cost)});
      }

      DocumentReference txRef = userRef.collection('transactions').doc();
      batch.set(txRef, {
        'title': 'Purchased $itemName 🛒',
        'amount': cost,
        'isCredit': false,
        'type': 'purchase',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      return true;
    } catch (e) {
      return false;
    }
  }

  // =========================================================================
  // 🛡️ 5. ANTI-SPAM & GENERAL COIN METHODS
  // =========================================================================
  static Future<void> reportSuspiciousActivity(
    String uid,
    int score,
    String reason,
  ) async {
    try {
      await _firestore.collection('users').doc(uid).set({
        'fraudScore': FieldValue.increment(score),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Spam report failed: $e");
    }
  }

  static Future<bool> safeAddCoins(
    BuildContext context,
    double amount,
    String title,
  ) async {
    String uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) return false;
    try {
      WriteBatch batch = _firestore.batch();
      DocumentReference userRef = _firestore.collection('users').doc(uid);
      batch.set(userRef, {
        'coins': FieldValue.increment(amount),
      }, SetOptions(merge: true));

      DocumentReference txRef = userRef.collection('transactions').doc();
      batch.set(txRef, {
        'title': title,
        'amount': amount,
        'isCredit': true,
        'type': 'system_reward',
        'timestamp': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      return true;
    } catch (e) {
      return false;
    }
  }

  // =========================================================================
  // 🎉 6. CELEBRATION POP-UP (For Uploads Only)
  // =========================================================================
  static void _showInstantCelebration(
    BuildContext context,
    int coins,
    String message,
  ) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: anim1, curve: Curves.elasticOut),
          child: AlertDialog(
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[900]
                : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("🎉", style: TextStyle(fontSize: 50)),
                const SizedBox(height: 10),
                Text(
                  "Success!",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(50),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber),
                  ),
                  child: Text(
                    "+ $coins Coins 🪙",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Colors.amber,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "Awesome!",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> checkCoinExpiry() async {}
}
