// lib/services/anti_spam_service.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'coin_economy_service.dart';

class AntiSpamService {
  static final List<DateTime> _clickTimestamps = [];

  // సెకనులో ఎన్ని క్లిక్స్ వస్తే ఫేక్ (Auto Clicker) అని డిసైడ్ చేయాలి?
  static const int maxClicksAllowed = 5;
  static const Duration timeWindow = Duration(seconds: 1);

  /// యూజర్ బటన్ నొక్కిన ప్రతిసారీ ఈ ఫంక్షన్ కాల్ చేయాలి.
  static Future<bool> isFakeClick(BuildContext context) async {
    final now = DateTime.now();
    _clickTimestamps.add(now);

    // 1 సెకను కంటే పాత టైమ్ స్టాంప్స్ ని క్లియర్ చేస్తున్నాం
    _clickTimestamps.removeWhere(
      (timestamp) => now.difference(timestamp) > timeWindow,
    );

    // ఒకవేళ 1 సెకనులో 5 కంటే ఎక్కువ సార్లు బటన్ నొక్కితే...
    if (_clickTimestamps.length > maxClicksAllowed) {
      _showSpamWarning(context);
      await _penalizeUser(context);
      _clickTimestamps.clear(); // పెనాల్టీ వేశాక కౌంట్ రీసెట్ చేస్తాం
      return true; // True అంటే ఇది ఫేక్ క్లిక్ (Spam), ఫంక్షన్ రన్ అవ్వదు
    }

    return false; // False అంటే ఇది నార్మల్ హ్యూమన్ క్లిక్, సేఫ్!
  }

  // 🌟 యూజర్ కి వార్నింగ్ చూపించడానికి
  static void _showSpamWarning(BuildContext context) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "⚠️ Auto-Clicker Detected! Stop using third-party apps, or your account will be permanently banned!",
          ),
          backgroundColor: Colors.redAccent,
          duration: Duration(seconds: 5),
        ),
      );
    }
  }

  // 🌟 డేటాబేస్ లో యూజర్ Fraud Score పెంచడానికి (లేదా ఆటో బ్యాన్)
  static Future<void> _penalizeUser(BuildContext context) async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // 🌟 అడ్మిన్ కి ఈ పెనాల్టీ పడకుండా సేఫ్ గా బైపాస్ చేస్తున్నాం
      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (userDoc.exists && userDoc.data()?['isAdmin'] == true) {
        return; // అడ్మిన్ అయితే ఎలాంటి యాక్షన్ తీసుకోదు
      }

      // 🌟 కాయిన్ ఎకానమీ సర్వీస్ ద్వారా 15 ఫ్రాడ్ పాయింట్స్ యాడ్ చేస్తున్నాం
      await CoinEconomyService.reportSuspiciousActivity(
        user.uid,
        15, // ఒక్కో ఆటో-క్లిక్ ఎటాక్ కి 15 పాయింట్స్ (100 దాటితే బ్యాన్)
        "System AI: Auto-Clicker scripts detected (5+ clicks per sec)",
      );
    } catch (e) {
      debugPrint("Anti-Spam Penalty Error: $e");
    }
  }
}
