// lib/helpers/review_helper.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';

class ReviewHelper {
  static Future<void> askForReview(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // యూజర్ ఆల్రెడీ సబ్మిట్ చేశాడా లేదా 'Never show again' టిక్ చేశాడా అని చెక్
      bool hasReviewed = prefs.getBool('has_reviewed') ?? false;
      bool neverShowAgain = prefs.getBool('never_show_again') ?? false;

      // సబ్మిట్ చేయకపోయినా, "Never show again" టిక్ చేయకపోయినా మాత్రమే పాపప్ చూపిస్తాం
      if (!hasReviewed && !neverShowAgain) {
        if (!context.mounted) return;

        showDialog(
          context: context,
          barrierDismissible: false, // బయట క్లిక్ చేస్తే క్లోజ్ అవ్వదు
          builder: (ctx) => const _ReviewDialogWidget(),
        );
      }
    } catch (e) {
      debugPrint("Review Error: $e");
    }
  }
}

class _ReviewDialogWidget extends StatefulWidget {
  // 🌟 THE FIX: ప్రైవేట్ విడ్జెట్ కి అవసరం లేని 'key' పారామీటర్ ని తీసేశాం
  const _ReviewDialogWidget();

  @override
  State<_ReviewDialogWidget> createState() => _ReviewDialogWidgetState();
}

class _ReviewDialogWidgetState extends State<_ReviewDialogWidget> {
  bool _neverShowAgain = false;
  final TextEditingController _feedbackController = TextEditingController();
  int _rating = 5; // డిఫాల్ట్ గా 5 స్టార్స్ సెలెక్ట్ అయి ఉంటాయి

  void _submitReview() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    // 🌟 సబ్మిట్ చేశారు కాబట్టి ఇక మళ్ళీ ఎప్పటికీ అడగం (has_reviewed = true)
    await prefs.setBool('has_reviewed', true);

    if (!mounted) return;
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    Navigator.pop(context); // మన కస్టమ్ పాపప్ క్లోజ్ చేస్తాం

    // 🌟 యూజర్ 4 లేదా 5 స్టార్స్ ఇస్తేనే Google Play Store రేటింగ్ అడుగుతాం
    if (_rating >= 4) {
      final InAppReview inAppReview = InAppReview.instance;

      try {
        if (!kIsWeb && await inAppReview.isAvailable()) {
          // 🌟 మొబైల్ అయితే, గూగుల్ అఫీషియల్ రేటింగ్ పాపప్ ని యాప్ లోపలే చూపిస్తాం
          await inAppReview.requestReview();
        } else {
          // 🌟 ఒకవేళ సపోర్ట్ లేకపోతే లేదా వెబ్ లో ఉంటే డైరెక్ట్ గా ప్లే స్టోర్ లింక్ కి పంపుతాం
          await inAppReview.openStoreListing(appStoreId: 'in.mybanjara.app');
        }
      } catch (e) {
        debugPrint("In-App Review Error: $e");
      }
    } else {
      // 🌟 తక్కువ రేటింగ్ ఇస్తే ప్లే స్టోర్ కి పంపకుండా జస్ట్ యాప్ లోనే థాంక్స్ చెప్తాం
      scaffoldMessenger.showSnackBar(
        const SnackBar(
          content: Text("Thank you for your feedback! We will improve. 💖"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _onLaterClicked() async {
    // 🌟 "Later" నొక్కినప్పుడు, ఒకవేళ "Never show again" టిక్ చేసి ఉంటే ఇక ఎప్పటికీ రాదు
    if (_neverShowAgain) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('never_show_again', true);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.star_circle_fill,
              color: Colors.amber,
              size: 60,
            ),
            const SizedBox(height: 15),
            Text(
              "Enjoying MyBanjara? 🌟",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "Please give us 5 Stars on the Play Store to support us!",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
            ),
            const SizedBox(height: 20),

            // 🌟 స్టార్ రేటింగ్ కంట్రోల్
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < _rating
                        ? CupertinoIcons.star_fill
                        : CupertinoIcons.star,
                    color: Colors.amber,
                    size: 30,
                  ),
                  onPressed: () => setState(() => _rating = index + 1),
                );
              }),
            ),

            const SizedBox(height: 10),
            TextField(
              controller: _feedbackController,
              maxLines: 3,
              style: TextStyle(color: textColor, fontSize: 14),
              decoration: InputDecoration(
                hintText: "Write your feedback (optional)...",
                hintStyle: TextStyle(color: Colors.grey.shade500),
                filled: true,
                fillColor: isDark ? Colors.black12 : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 15),

            // 🌟 Never Show Again Checkbox
            Row(
              children: [
                Checkbox(
                  value: _neverShowAgain,
                  activeColor: Colors.blueAccent,
                  onChanged: (val) {
                    setState(() => _neverShowAgain = val ?? false);
                  },
                ),
                Text(
                  "Never show again",
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 🌟 బటన్స్
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _onLaterClicked,
                    child: Text(
                      "Later ⏰",
                      style: GoogleFonts.inter(
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _submitReview,
                    child: const Text(
                      "Rate on Play Store 🌟",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}