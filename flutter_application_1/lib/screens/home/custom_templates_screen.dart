// lib/screens/home/custom_templates_screen.dart

import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';

import '../../services/firestore_methods.dart';

class CustomTemplatesScreen extends StatefulWidget {
  const CustomTemplatesScreen({super.key});

  @override
  State<CustomTemplatesScreen> createState() => _CustomTemplatesScreenState();
}

class _CustomTemplatesScreenState extends State<CustomTemplatesScreen> {
  final GlobalKey _previewContainerKey = GlobalKey();
  bool _isLoading = false;
  int _selectedTab = 0; // 0: Matrimony, 1: Festival

  // 🌟 THE UPGRADE: Premium User Logic (ఫ్యూచర్ లో ఫైర్‌బేస్ నుండి తెచ్చుకోవచ్చు)
  bool _isPremiumUser = false; // ప్రస్తుతానికి ఫాల్స్ పెట్టాం (లాక్ చేసి ఉంచడానికి)

  // Matrimony Controllers
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _gotraCtrl = TextEditingController();
  final TextEditingController _eduCtrl = TextEditingController();
  final TextEditingController _jobCtrl = TextEditingController();
  final TextEditingController _villageCtrl = TextEditingController();
  bool _isLookingForBride = true;

  // Festival Controllers
  final TextEditingController _wishesCtrl = TextEditingController();
  String _selectedFestival = "Teej Festival";
  final List<String> _festivals = ["Teej Festival", "Sevalal Maharaj Jayanti", "Diwali", "Holi"];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _gotraCtrl.dispose();
    _eduCtrl.dispose();
    _jobCtrl.dispose();
    _villageCtrl.dispose();
    _wishesCtrl.dispose();
    super.dispose();
  }

  Future<void> _shareTemplateAsStory() async {
    // 🌟 లాక్ అయ్యి ఉంటే షేర్ చేయకుండా ఆపేయాలి
    if (_selectedTab == 0 && !_isPremiumUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Upgrade to Premium to share Matrimony Cards! 👑"), backgroundColor: Colors.orange),
      );
      return;
    }

    FocusScope.of(context).unfocus(); 
    setState(() => _isLoading = true);

    try {
      RenderRepaintBoundary boundary = _previewContainerKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0); 
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final directory = await getTemporaryDirectory();
      File imgFile = File('${directory.path}/template_${DateTime.now().millisecondsSinceEpoch}.png');
      await imgFile.writeAsBytes(pngBytes);

      String caption = _selectedTab == 0 ? "Looking for Alliance ✨" : "Happy $_selectedFestival 🎉";
      String res = await FirestoreMethods().uploadStory(imgFile, "image", caption);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res == "success") {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Template Shared as Story! 🎉"), backgroundColor: Colors.green));
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $res ❌"), backgroundColor: Colors.redAccent));
      }
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint("Error sharing template: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        leading: IconButton(icon: Icon(CupertinoIcons.back, color: isDark ? Colors.white : Colors.black), onPressed: () => Navigator.pop(context)),
        title: Text("Community Templates", style: GoogleFonts.inter(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // 🌟 Tabs
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: isDark ? Colors.grey.shade900 : Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                Expanded(child: _buildTabBtn(0, "💍 Matrimony", isDark)),
                Expanded(child: _buildTabBtn(1, "🎉 Festival", isDark)),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Text("Live Preview 👀", style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 10),

                  // 📸 Preview Card
                  RepaintBoundary(
                    key: _previewContainerKey,
                    child: _selectedTab == 0 ? _buildMatrimonyCard(isDark) : _buildFestivalCard(),
                  ),

                  const SizedBox(height: 30),
                  
                  // ✍️ Input Forms OR Premium Lock
                  if (_selectedTab == 0) ...[
                    if (_isPremiumUser) ...[
                      // 🌟 Premium యూజర్ అయితే ఈ ఫార్మ్ కనిపిస్తుంది
                      Row(
                        children: [
                          Expanded(child: _buildTextField("Name", _nameCtrl)),
                          const SizedBox(width: 10),
                          Expanded(child: _buildTextField("Gotra/Surname", _gotraCtrl)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildTextField("Education", _eduCtrl)),
                          const SizedBox(width: 10),
                          Expanded(child: _buildTextField("Profession", _jobCtrl)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildTextField("Native Village", _villageCtrl),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text("Looking for: "),
                          ChoiceChip(label: const Text("Bride"), selected: _isLookingForBride, onSelected: (val) => setState(() => _isLookingForBride = true)),
                          const SizedBox(width: 10),
                          ChoiceChip(label: const Text("Groom"), selected: !_isLookingForBride, onSelected: (val) => setState(() => _isLookingForBride = false)),
                        ],
                      ),
                    ] else ...[
                      // 🔒 ఫ్రీ యూజర్ అయితే ఈ "Premium Block" వస్తుంది
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.1),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.5), width: 2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            const Icon(CupertinoIcons.lock_shield_fill, color: Colors.amber, size: 50),
                            const SizedBox(height: 15),
                            Text("Premium Feature 👑", style: GoogleFonts.poppins(color: isDark ? Colors.white : Colors.black, fontSize: 20, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 10),
                            Text(
                              "Matrimony templates are exclusive to MyBanjara Premium users. Upgrade to find your perfect match!",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(color: Colors.grey, fontSize: 13),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              ),
                              onPressed: () {
                                // 🌟 Toggling for testing now. Future lo payment screen ki vellali.
                                setState(() => _isPremiumUser = true);
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Mock: Upgraded to Premium! 🥳")));
                              },
                              child: Text("Upgrade Now", style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
                            )
                          ],
                        ),
                      )
                    ]
                  ] else ...[
                    // 🌟 Festival Form (అందరికీ ఫ్రీ)
                    DropdownButtonFormField<String>(
                      initialValue: _selectedFestival,
                      decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                      items: _festivals.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                      onChanged: (val) => setState(() => _selectedFestival = val!),
                    ),
                    const SizedBox(height: 15),
                    _buildTextField("Custom Wishes (Optional)", _wishesCtrl, maxLines: 2),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
          
          // 🚀 Share Button
          Container(
            padding: const EdgeInsets.all(16),
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: (_selectedTab == 0 && !_isPremiumUser) ? Colors.grey : Colors.blueAccent, 
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: _isLoading ? const CupertinoActivityIndicator(color: Colors.white) : const Icon(CupertinoIcons.paperplane_fill, color: Colors.white),
              label: Text(
                _isLoading ? "Processing..." : ((_selectedTab == 0 && !_isPremiumUser) ? "Locked 🔒" : "Share to Story 🚀"), 
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)
              ),
              onPressed: _isLoading ? null : _shareTemplateAsStory,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBtn(int index, String title, bool isDark) {
    bool isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: isSelected ? (isDark ? Colors.grey.shade700 : Colors.white) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
        child: Center(child: Text(title, style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: isSelected ? (isDark ? Colors.white : Colors.black) : Colors.grey))),
      ),
    );
  }

  Widget _buildTextField(String hint, TextEditingController controller, {int maxLines = 1}) {
    return TextField(
      controller: controller, maxLines: maxLines,
      onChanged: (val) => setState(() {}),
      decoration: InputDecoration(hintText: hint, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: Colors.grey.withValues(alpha: 0.1)),
    );
  }

  Widget _buildMatrimonyCard(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        // 🌟 ఫ్రీ యూజర్ అయితే కార్డ్ బ్లాక్ అండ్ వైట్ గా (బ్లర్ లాగా) కనిపిస్తుంది
        gradient: LinearGradient(
          colors: _isPremiumUser ? [const Color(0xFF800000), const Color(0xFF4A0000)] : [Colors.grey.shade800, Colors.grey.shade900], 
          begin: Alignment.topLeft, end: Alignment.bottomRight
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _isPremiumUser ? Colors.amber : Colors.grey, width: 2), 
      ),
      child: Column(
        children: [
          Text("✨ MyBanjara Matrimony ✨", style: GoogleFonts.cinzel(color: _isPremiumUser ? Colors.amber : Colors.grey, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 15),
          Text(_isLookingForBride ? "Wanted Bride" : "Wanted Groom", style: GoogleFonts.poppins(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          _buildInfoRow("Name", _nameCtrl.text.isEmpty ? "John Doe" : _nameCtrl.text),
          _buildInfoRow("Gotra", _gotraCtrl.text.isEmpty ? "Jadhav / Rathod" : _gotraCtrl.text),
          _buildInfoRow("Education", _eduCtrl.text.isEmpty ? "B.Tech" : _eduCtrl.text),
          _buildInfoRow("Profession", _jobCtrl.text.isEmpty ? "Software Engineer" : _jobCtrl.text),
          _buildInfoRow("Native", _villageCtrl.text.isEmpty ? "Hyderabad" : _villageCtrl.text),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: _isPremiumUser ? Colors.amber : Colors.grey, borderRadius: BorderRadius.circular(20)),
            child: Text("Reply to this story to contact", style: GoogleFonts.inter(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
          )
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(label, style: GoogleFonts.inter(color: Colors.white70, fontWeight: FontWeight.w500))),
          Text(" :  ", style: TextStyle(color: _isPremiumUser ? Colors.amber : Colors.white)),
          Expanded(flex: 3, child: Text(value, style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Widget _buildFestivalCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 10)],
      ),
      child: Column(
        children: [
          const Icon(CupertinoIcons.sparkles, color: Colors.orange, size: 40),
          const SizedBox(height: 15),
          Text("Happy", style: GoogleFonts.dancingScript(color: Colors.black87, fontSize: 32, fontWeight: FontWeight.bold)),
          Text(_selectedFestival, textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.blue.shade900, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 15),
          Text(
            _wishesCtrl.text.isEmpty ? "Wishing you and your family joy, prosperity, and peace." : _wishesCtrl.text,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(color: Colors.black87, fontSize: 16, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 20),
          Text("via MyBanjara App", style: GoogleFonts.inter(color: Colors.grey.shade700, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}