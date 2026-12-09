// lib/services/ai_moderation_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AiModerationService {
  // 🌟 ఇక్కడ మీకు కావాల్సిన బూతులు, స్పామ్ లింక్స్ యాడ్ చేసుకోండి
  static final List<String> _badWords = [
    'idiot',
    'stupid',
    'scam',
    'spam',
    'fuck',
    'bitch',
    'asshole',
    'click here to earn',
    'free money link',
    'lottery',
    'bastard',
  ];

  /// 1. టెక్స్ట్ లో బూతులు ఉంటే వాటిని *** లాగా మారుస్తుంది
  static String censorText(String text) {
    String censoredText = text;
    for (String word in _badWords) {
      final regExp = RegExp(r'\b' + word + r'\b', caseSensitive: false);
      censoredText = censoredText.replaceAll(regExp, '***');
    }
    return censoredText;
  }

  /// 2. కంటెంట్ మరీ ట్యాక్సిక్ గా ఉందా అని చెక్ చేస్తుంది
  static bool isContentToxic(String text) {
    int badWordCount = 0;
    String lowerText = text.toLowerCase();

    for (String word in _badWords) {
      if (lowerText.contains(word.toLowerCase())) {
        badWordCount++;
      }
    }
    // 2 కంటే ఎక్కువ బూతులు ఉంటే ట్యాక్సిక్!
    return badWordCount >= 2;
  }

  /// 3. అడ్మిన్ కి ఆటోమేటిక్ గా రిపోర్ట్ పంపుతుంది
  static Future<void> autoReportContent({
    required String contentType, // 'post', 'reel', or 'comment'
    required String contentId,
    required String text,
  }) async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance.collection('reports').add({
      'postId': contentId, // అడ్మిన్ చూడటానికి
      'type': contentType,
      'reason': 'System AI: Toxic or Abusive Content Detected',
      'reportedText': text,
      'reportedUserUid': user.uid,
      'reportedByUid': 'AI_SYSTEM',
      'timestamp': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }
}
