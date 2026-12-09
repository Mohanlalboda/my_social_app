// lib/screens/admin/admin_surveys_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class SurveysManagerScreen extends StatefulWidget {
  const SurveysManagerScreen({super.key});
  @override
  State<SurveysManagerScreen> createState() => _SurveysManagerScreenState();
}

class _SurveysManagerScreenState extends State<SurveysManagerScreen> {
  final TextEditingController _surveyQController = TextEditingController();
  final TextEditingController _surveyOpt1Controller = TextEditingController(
    text: "Yes",
  );
  final TextEditingController _surveyOpt2Controller = TextEditingController(
    text: "No",
  );
  final TextEditingController _surveyRewardController = TextEditingController(
    text: "2",
  );
  bool _isPublishingSurvey = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("Opinion Polls"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Create Opinion Poll 📊",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Ask users for feedback and reward them with coins.",
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 25),
            _buildTextField(
              "Survey Question",
              _surveyQController,
              isDark,
              textColor,
              "e.g. Do you want a Dark Mode feature?",
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    "Option 1",
                    _surveyOpt1Controller,
                    isDark,
                    textColor,
                    "Yes",
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: _buildTextField(
                    "Option 2",
                    _surveyOpt2Controller,
                    isDark,
                    textColor,
                    "No",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            _buildTextField(
              "Reward Coins",
              _surveyRewardController,
              isDark,
              textColor,
              "2",
              isNumber: true,
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isPublishingSurvey
                    ? null
                    : () async {
                        if (_surveyQController.text.trim().isEmpty) return;
                        setState(() => _isPublishingSurvey = true);
                        await FirebaseFirestore.instance
                            .collection('surveys')
                            .add({
                              'question': _surveyQController.text.trim(),
                              'options': [
                                _surveyOpt1Controller.text.trim(),
                                _surveyOpt2Controller.text.trim(),
                              ],
                              'reward':
                                  double.tryParse(
                                    _surveyRewardController.text.trim(),
                                  ) ??
                                  2.0,
                              'isActive': true,
                              'createdBy': 'ADMIN',
                              'createdAt': FieldValue.serverTimestamp(),
                              'votedUsers': [],
                              'results': {
                                _surveyOpt1Controller.text.trim(): 0,
                                _surveyOpt2Controller.text.trim(): 0,
                              },
                            });
                        setState(() {
                          _isPublishingSurvey = false;
                          _surveyQController.clear();
                        });
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Survey Published Successfully! 🚀",
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                      },
                child: _isPublishingSurvey
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(
                        "Publish Survey",
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    bool isDark,
    Color textColor,
    String hint, {
    bool isNumber = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: textColor,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        CupertinoTextField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          placeholder: hint,
          padding: const EdgeInsets.all(14),
          style: TextStyle(color: textColor),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ],
    );
  }
}
