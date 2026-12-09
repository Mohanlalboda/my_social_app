// lib/widgets/create_group_sheet.dart
import 'dart:ui'; // 🌟 NEW: Glassmorphism కోసం
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 NEW: iOS Styles కోసం
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 NEW: Premium Fonts కోసం
import '../services/firestore_methods.dart';

class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({super.key});

  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final TextEditingController _groupNameController = TextEditingController();
  final List<String> _selectedUserIds = [];
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool _isLoading = false;

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  void _submitGroup() async {
    if (_groupNameController.text.trim().isEmpty || _selectedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please enter Group Name and select at least 1 friend! ⚠️",
          ),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    // 🌟 పాత లాజిక్ భద్రంగా ఉంచబడింది (మీ UID ని కూడా కలుపుతున్నాం)
    List<String> finalMembers = List.from(_selectedUserIds);
    if (!finalMembers.contains(currentUid)) {
      finalMembers.add(currentUid);
    }

    bool success = await FirestoreMethods().createGroupChat(
      groupName: _groupNameController.text.trim(),
      groupPic: '', // ఖాళీగా పంపుతున్నాం
      memberIds: finalMembers,
    );

    setState(() => _isLoading = false);

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Group Created Successfully! 🎉"),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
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
        filter: ImageFilter.blur(
          sigmaX: 15,
          sigmaY: 15,
        ), // 🌟 Glassmorphism Effect
        child: Container(
          height:
              MediaQuery.of(context).size.height * 0.75, // కొంచెం పెద్దగా చేశాం
          decoration: BoxDecoration(color: bgColor.withValues(alpha: 0.9)),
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

              // 🌟 Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'New Group',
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

              // 🌟 Group Name Input
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.2),
                    ),
                  ),
                  child: TextField(
                    controller: _groupNameController,
                    style: GoogleFonts.inter(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter Group Name',
                      hintStyle: GoogleFonts.inter(
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.normal,
                      ),
                      prefixIcon: const Icon(
                        CupertinoIcons.group_solid,
                        color: Colors.blueAccent,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ),

              // 🌟 Friends Selection Header
              Padding(
                padding: const EdgeInsets.only(left: 20, top: 10, bottom: 5),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'SUGGESTED FRIENDS',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),

              const Divider(height: 1, thickness: 0.5),

              // 🌟 User List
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
                          "No users found",
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    var users = snapshot.data!.docs
                        .where((doc) => doc.id != currentUid)
                        .toList();

                    return ListView.builder(
                      physics:
                          const BouncingScrollPhysics(), // 🌟 Bouncing Scroll
                      padding: const EdgeInsets.only(top: 8),
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        var userData =
                            users[index].data() as Map<String, dynamic>;
                        String uid = users[index].id;
                        bool isSelected = _selectedUserIds.contains(uid);

                        return ListTile(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedUserIds.remove(uid);
                              } else {
                                _selectedUserIds.add(uid);
                              }
                            });
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: Stack(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: isDark
                                    ? Colors.grey.shade800
                                    : Colors.grey.shade200,
                                backgroundImage: CachedNetworkImageProvider(
                                  userData['profilePic'] ??
                                      'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                ),
                              ),
                              // 🌟 iOS Checkmark over profile pic
                              if (isSelected)
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.checkmark_circle_fill,
                                      color: Colors.blueAccent,
                                      size: 20,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          title: Text(
                            userData['username'] ?? 'User',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 15.5,
                              color: textColor,
                            ),
                          ),
                          subtitle: Text(
                            userData['bio'] ?? 'Available',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: Colors.grey.shade500,
                              fontSize: 13,
                            ),
                          ),
                          trailing: Icon(
                            isSelected
                                ? CupertinoIcons.checkmark_circle_fill
                                : CupertinoIcons.circle,
                            color: isSelected
                                ? Colors.blueAccent
                                : Colors.grey.shade400,
                            size: 26,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              // 🌟 Create Group Button
              Container(
                padding: const EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 10,
                  bottom: 24,
                ), // iOS SafeArea bottom margin
                decoration: BoxDecoration(
                  color: bgColor.withValues(alpha: 0.95),
                  border: Border(
                    top: BorderSide(
                      color: Colors.grey.withValues(alpha: 0.2),
                      width: 0.5,
                    ),
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    color: Colors.blueAccent,
                    borderRadius: BorderRadius.circular(14),
                    onPressed: _isLoading ? null : _submitGroup,
                    child: _isLoading
                        ? const CupertinoActivityIndicator(color: Colors.white)
                        : Text(
                            'Create Group 🚀',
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
}
