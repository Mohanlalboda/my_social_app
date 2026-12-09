// lib/widgets/universal_share_sheet.dart

import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/firestore_methods.dart';

const flavor = String.fromEnvironment('FLAVOR', defaultValue: 'dev');

class UniversalShareSheet extends StatefulWidget {
  final String postId;
  final String postType; // 'post', 'reel', 'audio'
  final String mediaUrl;
  final String title;

  const UniversalShareSheet({
    super.key,
    required this.postId,
    required this.postType,
    required this.mediaUrl,
    required this.title,
  });

  @override
  State<UniversalShareSheet> createState() => _UniversalShareSheetState();
}

class _UniversalShareSheetState extends State<UniversalShareSheet> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  final TextEditingController _searchController = TextEditingController();
  String searchQuery = "";
  List<String> selectedUsers = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 🌟 Share Externally Logic
  Future<void> _shareExternally() async {
    String myDeepLink =
        "https://my-social-app-d3394.web.app/share?id=${widget.postId}&type=${widget.postType}&env=$flavor";

    String shareText =
        "Check out this amazing ${widget.postType} on MyBanjara! 🚀\n\n${widget.title}\n\nWatch here: $myDeepLink";

    if (context.mounted) {
      Navigator.pop(context); // షీట్ క్లోజ్
    }

    await SharePlus.instance.share(ShareParams(text: shareText));
  }

  // 🌟 Send Internally Logic
  Future<void> _sendInternally() async {
    if (selectedUsers.isEmpty) return;

    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Sending... 🚀",
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.blueAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    }

    for (String uid in selectedUsers) {
      await FirestoreMethods().sendMessage(
        uid,
        "Shared a ${widget.postType}: ${widget.mediaUrl}",
      );
    }

    // 🌟 Linter warning రాకుండా ఇక్కడ కూడా context.mounted చెక్
    if (!context.mounted) return;

    // ignore: use_build_context_synchronously
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Sent successfully! ✅",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.75,
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(color: bgColor.withValues(alpha: 0.85)),
          child: Column(
            children: [
              // 🌟 iOS Drag Handle
              Container(
                width: 45,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),

              // 🌟 iOS Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: CupertinoSearchTextField(
                  controller: _searchController,
                  backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
                  placeholder: "Search friends...",
                  placeholderStyle: GoogleFonts.inter(
                    color: Colors.grey.shade500,
                  ),
                  style: GoogleFonts.inter(color: textColor),
                  itemColor: Colors.grey.shade500,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 10,
                  ),
                  onChanged: (val) {
                    setState(() {
                      searchQuery = val.trim().toLowerCase();
                    });
                  },
                ),
              ),
              const SizedBox(height: 15),

              // 🌟 Instagram Style Grid View
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CupertinoActivityIndicator(radius: 14),
                      );
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Text(
                          "No users found.",
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    var users = snapshot.data!.docs.where((doc) {
                      var data = doc.data() as Map<String, dynamic>;
                      bool isNotMe = doc.id != currentUid;
                      bool matchesSearch = (data['username'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(searchQuery);
                      return isNotMe && matchesSearch;
                    }).toList();

                    if (users.isEmpty) {
                      return Center(
                        child: Text(
                          "No matches found.",
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            childAspectRatio: 0.85,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        var user = users[index].data() as Map<String, dynamic>;
                        String uid = users[index].id;
                        bool isSelected = selectedUsers.contains(uid);

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              isSelected
                                  ? selectedUsers.remove(uid)
                                  : selectedUsers.add(uid);
                            });
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 32,
                                    backgroundColor: isDark
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    backgroundImage: CachedNetworkImageProvider(
                                      user['profilePic']?.isNotEmpty == true
                                          ? user['profilePic']
                                          : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                    ),
                                  ),
                                  if (isSelected)
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          CupertinoIcons.checkmark_circle_fill,
                                          size: 20,
                                          color: Colors.blueAccent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                user['username'] ?? 'User',
                                style: GoogleFonts.inter(
                                  color: textColor,
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              const Divider(height: 1, thickness: 0.5),

              // 🌟 External Share Buttons Row
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildExternalShareBtn(
                      CupertinoIcons.link,
                      "Copy Link",
                      textColor,
                      isDark,
                      _shareExternally,
                    ),
                    _buildExternalShareBtn(
                      CupertinoIcons.share,
                      "Share via...",
                      textColor,
                      isDark,
                      _shareExternally,
                    ),
                  ],
                ),
              ),

              // 🌟 Send Button
              if (selectedUsers.isNotEmpty)
                Container(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    bottom: 20,
                    top: 5,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      color: Colors.blueAccent,
                      borderRadius: BorderRadius.circular(14),
                      onPressed: _sendInternally,
                      child: Text(
                        "Send to ${selectedUsers.length} friends",
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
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

  // 🌟 Premium External Share Button Widget
  Widget _buildExternalShareBtn(
    IconData icon,
    String label,
    Color textColor,
    bool isDark,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: textColor, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              color: textColor.withValues(alpha: 0.8),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
