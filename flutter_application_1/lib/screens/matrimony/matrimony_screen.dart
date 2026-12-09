// lib/screens/matrimony/matrimony_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/firestore_methods.dart';
import '../chat/chat_room_screen.dart';

class MatrimonyScreen extends StatefulWidget {
  const MatrimonyScreen({super.key});

  @override
  State<MatrimonyScreen> createState() => _MatrimonyScreenState();
}

class _MatrimonyScreenState extends State<MatrimonyScreen> {
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  // 🌟 THE FIX: Premium Unlock "Coming Soon" Dialog (No coins cut)
  void _showPremiumDialog(double currentCoins) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 25),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.pinkAccent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.heart_circle_fill,
                  color: Colors.pinkAccent,
                  size: 45,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "Matrimony Premium ✨\nComing Soon! 🚀",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Creating your own profile and chatting directly with matches will be available in the next update. Stay tuned! 💖",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: Colors.grey.shade500,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.pinkAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Got it! 👍',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /* 🌟 FUTURE USE: పాత ఫైర్‌బేస్ లాజిక్. ఫ్యూచర్ లో 150 కాయిన్స్ కట్ అవ్వాలంటే దీన్ని వాడుకోవచ్చు.
  void _showPremiumDialogFuture(double currentCoins) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[900]
            : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(CupertinoIcons.lock_fill, color: Colors.pinkAccent),
            const SizedBox(width: 8),
            Text(
              "Premium Feature",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          "To Chat with matches and Create your own profile, you need to unlock Matrimony Premium.\n\nCost: 150 🪙\nYour Balance: ${currentCoins.toInt()} 🪙",
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.pinkAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              if (currentCoins >= 150) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Unlocking Premium... ⏳")),
                );

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(_currentUid)
                    .update({
                      'coins': FieldValue.increment(-150.0),
                      'isMatrimonyPremium': true,
                    });

                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Unlocked Successfully! Welcome to Matrimony Premium 💖",
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
              } else {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Not enough coins! Earn more to unlock. 🪙"),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            },
            child: const Text(
              "Pay 150 🪙",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
  */

  // 🌟 Profile Creation Sheet (Auto Shares to Story)
  void _showCreateProfileSheet() {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController ageCtrl = TextEditingController();
    final TextEditingController heightCtrl = TextEditingController();
    final TextEditingController gotraCtrl = TextEditingController();
    final TextEditingController eduCtrl = TextEditingController();
    final TextEditingController jobCtrl = TextEditingController();
    final TextEditingController villageCtrl = TextEditingController();
    String selectedGender = "Female";
    File? selectedImage;
    bool isLoading = false;
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[900]
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 20,
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Create Matrimony Profile 💖",
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),

                  GestureDetector(
                    onTap: () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 70,
                      );
                      if (picked != null)
                        setSheetState(() => selectedImage = File(picked.path));
                    },
                    child: CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.pinkAccent.withValues(alpha: 0.2),
                      backgroundImage: selectedImage != null
                          ? FileImage(selectedImage!)
                          : null,
                      child: selectedImage == null
                          ? const Icon(
                              CupertinoIcons.camera_fill,
                              size: 30,
                              color: Colors.pinkAccent,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 15),

                  Row(
                    children: [
                      Expanded(child: _buildTextField("Full Name", nameCtrl)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTextField("Age", ageCtrl, isNumber: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          "Height (e.g. 5'6\")",
                          heightCtrl,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTextField("Gotra / Surname", gotraCtrl),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildTextField("Education (e.g. B.Tech)", eduCtrl),
                  const SizedBox(height: 10),
                  _buildTextField("Profession (e.g. Software)", jobCtrl),
                  const SizedBox(height: 10),
                  _buildTextField("Native Village", villageCtrl),
                  const SizedBox(height: 15),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Looking for: ",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text("Bride (Female)"),
                        selected: selectedGender == "Female",
                        selectedColor: Colors.pinkAccent.withValues(alpha: 0.3),
                        onSelected: (val) =>
                            setSheetState(() => selectedGender = "Female"),
                      ),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text("Groom (Male)"),
                        selected: selectedGender == "Male",
                        selectedColor: Colors.blueAccent.withValues(alpha: 0.3),
                        onSelected: (val) =>
                            setSheetState(() => selectedGender = "Male"),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.pinkAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: isLoading
                          ? null
                          : () async {
                              if (nameCtrl.text.isEmpty ||
                                  selectedImage == null) {
                                scaffoldMessenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      "Name and Photo are required! 📸",
                                    ),
                                  ),
                                );
                                return;
                              }
                              setSheetState(() => isLoading = true);

                              // 1. Create Profile
                              String res = await FirestoreMethods()
                                  .createMatrimonyProfile(
                                    name: nameCtrl.text.trim(),
                                    gender: selectedGender,
                                    age: ageCtrl.text.trim(),
                                    height: heightCtrl.text.trim(),
                                    gotra: gotraCtrl.text.trim(),
                                    education: eduCtrl.text.trim(),
                                    profession: jobCtrl.text.trim(),
                                    village: villageCtrl.text.trim(),
                                    imageFile: selectedImage!,
                                  );

                              // 2. Auto Share to Story
                              if (res == "success") {
                                String storyCaption =
                                    "Looking for a match! 💖\nName: ${nameCtrl.text.trim()}\nAge: ${ageCtrl.text.trim()}\nJob: ${jobCtrl.text.trim()}";
                                await FirestoreMethods().uploadStory(
                                  selectedImage,
                                  "image",
                                  storyCaption,
                                  commerceLink: 'matrimony_page',
                                  commerceType: 'matrimony',
                                  commerceTitle: 'VIEW MATCH 💖',
                                  isBusinessAd: false,
                                );
                              }

                              if (!sheetCtx.mounted) return;
                              setSheetState(() => isLoading = false);

                              if (res == "success") {
                                Navigator.pop(sheetCtx);
                                if (mounted) {
                                  scaffoldMessenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        "Profile Created & Shared to Story! 🎉",
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              } else {
                                scaffoldMessenger.showSnackBar(
                                  SnackBar(
                                    content: Text(res),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            },
                      child: isLoading
                          ? const CupertinoActivityIndicator(
                              color: Colors.white,
                            )
                          : Text(
                              "Publish Profile",
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTextField(
    String hint,
    TextEditingController ctrl, {
    bool isNumber = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        var userData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
        bool isPremium = userData['isMatrimonyPremium'] == true;
        double coins = (userData['coins'] ?? 0.0).toDouble();

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.grey[100],
            appBar: AppBar(
              elevation: 0,
              backgroundColor: isDark ? Colors.black : Colors.white,
              leading: IconButton(
                icon: Icon(
                  CupertinoIcons.back,
                  color: isDark ? Colors.white : Colors.black,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Text(
                "Banjara Matrimony 💖",
                style: GoogleFonts.lobster(
                  color: Colors.pinkAccent,
                  fontSize: 24,
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(
                    CupertinoIcons.person_crop_circle_badge_plus,
                    color: Colors.pinkAccent,
                    size: 28,
                  ),
                  onPressed: () {
                    if (isPremium) {
                      _showCreateProfileSheet();
                    } else {
                      _showPremiumDialog(coins);
                    }
                  },
                ),
              ],
              bottom: TabBar(
                labelColor: Colors.pinkAccent,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Colors.pinkAccent,
                indicatorWeight: 3,
                labelStyle: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                tabs: const [
                  Tab(text: "Brides 👰"),
                  Tab(text: "Grooms 🤵"),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                MatrimonyList(
                  gender: "Female",
                  isPremium: isPremium,
                  coins: coins,
                  onRequirePremium: () => _showPremiumDialog(coins),
                ),
                MatrimonyList(
                  gender: "Male",
                  isPremium: isPremium,
                  coins: coins,
                  onRequirePremium: () => _showPremiumDialog(coins),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: Colors.pinkAccent,
              icon: Icon(
                isPremium ? Icons.add_reaction : CupertinoIcons.lock_fill,
                color: Colors.white,
              ),
              label: Text(
                isPremium ? "Create Profile" : "Unlock Matrimony",
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () {
                if (isPremium) {
                  _showCreateProfileSheet();
                } else {
                  _showPremiumDialog(coins);
                }
              },
            ),
          ),
        );
      },
    );
  }
}

// 🌟 THE CARD LIST UI (Now checks for premium)
class MatrimonyList extends StatelessWidget {
  final String gender;
  final bool isPremium;
  final double coins;
  final VoidCallback onRequirePremium;

  const MatrimonyList({
    super.key,
    required this.gender,
    required this.isPremium,
    required this.coins,
    required this.onRequirePremium,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('matrimony_profiles')
          .where('gender', isEqualTo: gender)
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.pinkAccent),
          );
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              "No profiles found yet. Be the first to create one! 🌟",
              style: GoogleFonts.inter(color: Colors.grey),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.only(
            top: 15,
            bottom: 80,
            left: 15,
            right: 15,
          ),
          physics: const BouncingScrollPhysics(),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var doc = snapshot.data!.docs[index];
            var data = doc.data() as Map<String, dynamic>;

            return Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[900] : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.pinkAccent.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
                border: Border.all(
                  color: Colors.pinkAccent.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: data['photoUrl'] ?? '',
                      width: double.infinity,
                      height: 250,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        height: 250,
                        color: Colors.grey[300],
                        child: const CupertinoActivityIndicator(),
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                "${data['name']}, ${data['age']}",
                                style: GoogleFonts.inter(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.pinkAccent.withValues(
                                  alpha: 0.15,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                data['gotra'] ?? 'N/A',
                                style: GoogleFonts.inter(
                                  color: Colors.pinkAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildInfoRow(
                          Icons.height,
                          "Height",
                          data['height'] ?? 'N/A',
                          isDark,
                        ),
                        _buildInfoRow(
                          Icons.school,
                          "Education",
                          data['education'] ?? 'N/A',
                          isDark,
                        ),
                        _buildInfoRow(
                          Icons.work,
                          "Profession",
                          data['profession'] ?? 'N/A',
                          isDark,
                        ),
                        _buildInfoRow(
                          Icons.location_on,
                          "Native",
                          data['village'] ?? 'N/A',
                          isDark,
                        ),

                        const SizedBox(height: 15),

                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.pinkAccent,
                                  side: const BorderSide(
                                    color: Colors.pinkAccent,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                icon: const Icon(CupertinoIcons.star_fill),
                                label: const Text(
                                  "Shortlist",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Profile Shortlisted! ⭐"),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isPremium
                                      ? Colors.pinkAccent
                                      : Colors.grey.shade400,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                icon: Icon(
                                  isPremium
                                      ? CupertinoIcons.chat_bubble_text_fill
                                      : CupertinoIcons.lock_fill,
                                ),
                                label: Text(
                                  isPremium ? "Chat Now" : "Unlock Chat",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onPressed: () {
                                  if (!isPremium) {
                                    onRequirePremium(); // Show dialog if not premium
                                    return;
                                  }

                                  if (data['uid'] ==
                                      FirebaseAuth.instance.currentUser!.uid) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "This is your own profile! 😅",
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ChatRoomScreen(
                                        receiverUid: data['uid'],
                                        receiverUsername: data['name'],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Text(
            "$label: ",
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.black87,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
