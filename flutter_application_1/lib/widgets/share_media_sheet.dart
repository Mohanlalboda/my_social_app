// lib/widgets/share_media_sheet.dart
import 'dart:ui'; // 🌟 NEW: Glassmorphism Blur కోసం
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 NEW: iOS Styles & Icons
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 NEW: Premium Fonts

import '../services/firestore_methods.dart';

class ShareMediaSheet extends StatefulWidget {
  final String mediaId;
  final String mediaUrl;
  final bool isReel;

  const ShareMediaSheet({
    super.key,
    required this.mediaId,
    required this.mediaUrl,
    this.isReel = false,
  });

  @override
  State<ShareMediaSheet> createState() => _ShareMediaSheetState();
}

class _ShareMediaSheetState extends State<ShareMediaSheet> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  final Map<String, bool> _sendingState =
      {}; // ప్రతి యూజర్ సెండింగ్ స్టేట్ ట్రాక్ చేయడానికి

  // 🌟 NEW: సెర్చ్ కంట్రోలర్
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), // 🌟 Glassmorphism
        child: Container(
          height:
              MediaQuery.of(context).size.height * 0.75, // కొంచెం పెద్దగా చేశాం
          decoration: BoxDecoration(color: bgColor.withValues(alpha: 0.85)),
          child: Column(
            children: [
              // 🌟 iOS Drag Handle
              const SizedBox(height: 12),
              Container(
                width: 45,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),

              // 🌟 Title Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Send to Friends',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        CupertinoIcons.clear_circled_solid,
                        color: Colors.grey.shade500,
                        size: 24,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // 🌟 NEW: iOS Style Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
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
                      _searchQuery = val.trim().toLowerCase();
                    });
                  },
                ),
              ),

              const Divider(height: 1, thickness: 0.5),

              // 🌟 Friends List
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
                    if (!snapshot.hasData) {
                      return Center(
                        child: Text(
                          'No users found.',
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    // 🌟 ఫిల్టరింగ్ లాజిక్ (మన ఐడీ తీసేసి, సెర్చ్ మ్యాచ్ అయ్యే వాళ్ళను చూపిస్తుంది)
                    var friends = snapshot.data!.docs.where((doc) {
                      var data = doc.data() as Map<String, dynamic>;
                      String uid = doc.id;
                      String username = (data['username'] ?? '')
                          .toString()
                          .toLowerCase();

                      bool isNotMe = uid != currentUid;
                      bool matchesSearch = username.contains(_searchQuery);

                      return isNotMe && matchesSearch;
                    }).toList();

                    if (friends.isEmpty) {
                      return Center(
                        child: Text(
                          _searchQuery.isEmpty
                              ? 'No friends found to share.'
                              : 'No matches found 🏜️',
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    return ListView.builder(
                      physics:
                          const BouncingScrollPhysics(), // 🌟 iOS Bounce Physics
                      itemCount: friends.length,
                      itemBuilder: (context, index) {
                        var userDoc = friends[index];
                        var userData = userDoc.data() as Map<String, dynamic>;
                        String uid = userDoc.id;
                        String username = userData['username'] ?? 'User';
                        String profilePic = userData['profilePic'] ?? '';

                        bool isSent = _sendingState[uid] ?? false;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade200,
                            backgroundImage: CachedNetworkImageProvider(
                              profilePic.isNotEmpty
                                  ? profilePic
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                          title: Text(
                            username,
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              color: textColor,
                              fontSize: 15,
                            ),
                          ),
                          trailing: SizedBox(
                            height: 32,
                            child: CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              color: isSent
                                  ? Colors.grey.shade400
                                  : Colors.blueAccent,
                              borderRadius: BorderRadius.circular(16),
                              onPressed: isSent
                                  ? null
                                  : () async {
                                      setState(() => _sendingState[uid] = true);

                                      // 🌟 పాత ఫైర్‌స్టోర్ లాజిక్ భద్రంగా ఉంచబడింది
                                      bool success = await FirestoreMethods()
                                          .shareMediaToChat(
                                            receiverId: uid,
                                            mediaId: widget.mediaId,
                                            mediaUrl: widget.mediaUrl,
                                            senderUsername: username,
                                            isReel: widget.isReel,
                                          );

                                      // 🌟 THE FIX: ఇది పెట్టడం వల్ల async తర్వాత BuildContext ఎర్రర్ రాదు బాస్
                                      if (!context.mounted) return;

                                      if (success) {
                                        setState(
                                          () => _sendingState[uid] = true,
                                        );

                                        // 🌟 క్యూట్ ఫీడ్‌బ్యాక్ టోస్ట్
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              "Sent to $username! 🚀",
                                              style: GoogleFonts.inter(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            duration: const Duration(
                                              seconds: 1,
                                            ),
                                            backgroundColor: Colors.green,
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        );
                                      } else {
                                        // ఫెయిల్ అయితే మళ్లీ సెండ్ బటన్ వస్తుంది
                                        setState(
                                          () => _sendingState[uid] = false,
                                        );
                                      }
                                    },
                              child: Text(
                                isSent ? 'Sent ✓' : 'Send',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
