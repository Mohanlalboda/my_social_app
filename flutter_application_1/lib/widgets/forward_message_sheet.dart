// lib/widgets/forward_message_sheet.dart

import 'dart:ui'; // 🌟 NEW: Glassmorphism కోసం
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 NEW: iOS Styles కోసం
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 NEW: Premium Fonts

import '../services/firestore_methods.dart';

class ForwardMessageSheet extends StatefulWidget {
  final String messageText;
  final String messageType;

  const ForwardMessageSheet({
    super.key,
    required this.messageText,
    required this.messageType,
  });

  @override
  State<ForwardMessageSheet> createState() => _ForwardMessageSheetState();
}

class _ForwardMessageSheetState extends State<ForwardMessageSheet> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  final Map<String, bool> _forwardedStatus = {};

  // 🌟 NEW: సెర్చ్ చేయడానికి కంట్రోలర్
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _forwardMessage(String roomId, bool isGroup, String receiverId) async {
    setState(() => _forwardedStatus[roomId] = true);

    if (isGroup) {
      await FirestoreMethods().sendGroupMessage(roomId, widget.messageText);
    } else {
      await FirestoreMethods().sendMessage(receiverId, widget.messageText);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Message Forwarded! 🚀",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        duration: const Duration(seconds: 1),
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
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), // 🌟 Glassmorphism
        child: Container(
          height:
              MediaQuery.of(context).size.height * 0.75, // కాస్త పెద్దగా చేశాం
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
                      'Forward To...',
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
                  placeholder: "Search chats or groups...",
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

              // 🌟 Chat Rooms List
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('chat_rooms')
                      .where('users', arrayContains: currentUid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CupertinoActivityIndicator(radius: 14),
                      );
                    }
                    var rooms = snapshot.data?.docs ?? [];

                    if (rooms.isEmpty) {
                      return Center(
                        child: Text(
                          'No active chats to forward.',
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    return ListView.builder(
                      physics:
                          const BouncingScrollPhysics(), // 🌟 Bouncing Scroll
                      itemCount: rooms.length,
                      itemBuilder: (context, index) {
                        var roomData =
                            rooms[index].data() as Map<String, dynamic>;
                        String roomId = rooms[index].id;
                        bool isGroup = roomData['isGroup'] == true;

                        if (isGroup) {
                          String groupName = roomData['groupName'] ?? 'Group';
                          String groupPic = roomData['groupPic'] ?? '';
                          bool isSent = _forwardedStatus[roomId] == true;

                          // 🌟 Search Filter (Groups)
                          if (_searchQuery.isNotEmpty &&
                              !groupName.toLowerCase().contains(_searchQuery)) {
                            return const SizedBox.shrink();
                          }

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
                                groupPic.isNotEmpty
                                    ? groupPic
                                    : 'https://cdn-icons-png.flaticon.com/512/1256/1256073.png',
                              ),
                            ),
                            title: Text(
                              groupName,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: textColor,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              'Group Chat 👥',
                              style: GoogleFonts.inter(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                            trailing: _buildSendButton(
                              isSent,
                              () => _forwardMessage(roomId, true, ''),
                            ),
                          );
                        } else {
                          List users = roomData['users'] ?? [];
                          String otherUid = users
                              .firstWhere(
                                (id) => id != currentUid,
                                orElse: () => '',
                              )
                              .toString();

                          return FutureBuilder<DocumentSnapshot>(
                            future: FirebaseFirestore.instance
                                .collection('users')
                                .doc(otherUid)
                                .get(),
                            builder: (context, userSnap) {
                              if (!userSnap.hasData || !userSnap.data!.exists) {
                                return const SizedBox.shrink();
                              }
                              var userData =
                                  userSnap.data!.data() as Map<String, dynamic>;
                              String username = userData['username'] ?? 'User';
                              String profilePic = userData['profilePic'] ?? '';
                              bool isSent = _forwardedStatus[roomId] == true;

                              // 🌟 Search Filter (Personal Chats)
                              if (_searchQuery.isNotEmpty &&
                                  !username.toLowerCase().contains(
                                    _searchQuery,
                                  )) {
                                return const SizedBox.shrink();
                              }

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
                                subtitle: Text(
                                  'Personal Chat 💬',
                                  style: GoogleFonts.inter(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: _buildSendButton(
                                  isSent,
                                  () =>
                                      _forwardMessage(roomId, false, otherUid),
                                ),
                              );
                            },
                          );
                        }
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

  // 🌟 Premium Send Button UI
  Widget _buildSendButton(bool isSent, VoidCallback onPressed) {
    return SizedBox(
      height: 32,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        color: isSent ? Colors.grey.shade400 : Colors.blueAccent,
        borderRadius: BorderRadius.circular(16),
        onPressed: isSent ? null : onPressed,
        child: Text(
          isSent ? 'Sent ✓' : 'Send',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
