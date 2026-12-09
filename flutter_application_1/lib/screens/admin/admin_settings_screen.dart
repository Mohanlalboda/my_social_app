// lib/screens/admin/admin_settings_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class SettingsManagerScreen extends StatefulWidget {
  const SettingsManagerScreen({super.key});
  @override
  State<SettingsManagerScreen> createState() => _SettingsManagerScreenState();
}

class _SettingsManagerScreenState extends State<SettingsManagerScreen> {
  final TextEditingController _adLimitController = TextEditingController(
    text: "10",
  );
  final TextEditingController _rewardCoinController = TextEditingController(
    text: "1",
  );
  bool _isSavingSettings = false;

  @override
  void initState() {
    super.initState();
    _fetchCurrentSettings();
  }

  void _fetchCurrentSettings() async {
    var doc = await FirebaseFirestore.instance
        .collection('admin_settings')
        .doc('config')
        .get();
    if (doc.exists && doc.data() != null) {
      setState(() {
        _adLimitController.text = (doc.data()!['maxAdsPerDay'] ?? 10)
            .toString();
        _rewardCoinController.text = (doc.data()!['rewardCoinsPerAd'] ?? 1)
            .toString();
      });
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSavingSettings = true);
    try {
      await FirebaseFirestore.instance
          .collection('admin_settings')
          .doc('config')
          .set({
            'maxAdsPerDay': int.tryParse(_adLimitController.text.trim()) ?? 10,
            'rewardCoinsPerAd':
                double.tryParse(_rewardCoinController.text.trim()) ?? 1.0,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Settings Updated! ✅"),
            backgroundColor: Colors.green,
          ),
        );
    } finally {
      if (mounted) setState(() => _isSavingSettings = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("App Settings"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "App Economy Controls 🪙",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Manage global app limits and reward rates.",
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 25),
            _buildTextField(
              "Max Rewarded Ads Per User / Day",
              _adLimitController,
              isDark,
              textColor,
              "10",
              isNumber: true,
            ),
            const SizedBox(height: 20),
            _buildTextField(
              "Reward Coins Per Ad Watched",
              _rewardCoinController,
              isDark,
              textColor,
              "1",
              isNumber: true,
            ),
            const SizedBox(height: 35),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isSavingSettings ? null : _saveSettings,
                child: _isSavingSettings
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(
                        "Save Settings",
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
