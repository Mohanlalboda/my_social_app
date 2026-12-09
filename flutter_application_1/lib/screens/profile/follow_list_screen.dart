// lib/screens/profile/follow_list_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'profile_screen.dart';
import '../../services/firestore_methods.dart';

class FollowListScreen extends StatefulWidget {
  final List<dynamic> uidsList;
  final String titleType;

  const FollowListScreen({
    super.key,
    required this.uidsList,
    required this.titleType,
  });

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  late List<dynamic> _localUidsList;

  @override
  void initState() {
    super.initState();
    _localUidsList = List.from(widget.uidsList);
  }

  // 🌟 Instagram Style Unfollow Confirmation Bottom Sheet
  void _showUnfollowSheet(
    BuildContext context,
    String targetUid,
    String username,
    String profilePic,
    Color textColor,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.grey.shade300,
              backgroundImage: CachedNetworkImageProvider(
                profilePic.isNotEmpty
                    ? profilePic
                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "Unfollow @$username?",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: textColor,
              ),
            ),
          ],
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              await FirestoreMethods().followUser(currentUid, targetUid);
            },
            child: Text("Unfollow", style: GoogleFonts.inter()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            "Cancel",
            style: GoogleFonts.inter(color: Colors.blueAccent),
          ),
        ),
      ),
    );
  }

  // 🌟 న్యూ ఫీచర్: Remove Follower Confirmation Bottom Sheet (Step 4)
  void _showRemoveFollowerSheet(
    BuildContext context,
    String targetUid,
    String username,
    String profilePic,
    Color textColor,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.grey.shade300,
              backgroundImage: CachedNetworkImageProvider(
                profilePic.isNotEmpty
                    ? profilePic
                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "Remove Follower?",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                "MyBanjara won't tell @$username that they were removed from your followers.",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: Colors.grey.shade500,
                ),
              ),
            ),
          ],
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);

              // ఓనర్ ఫాలోవర్స్ నుండి తొలగించడం
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .update({
                    'followers': FieldValue.arrayRemove([targetUid]),
                  });

              // అవతలి వ్యక్తి ఫాలోయింగ్ లిస్ట్ నుండి తొలగించడం
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(targetUid)
                  .update({
                    'following': FieldValue.arrayRemove([currentUid]),
                  });

              setState(() {
                _localUidsList.remove(targetUid);
              });

              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("Removed @$username from followers. 👤"),
                  backgroundColor: Colors.redAccent,
                ),
              );
            },
            child: Text("Remove", style: GoogleFonts.inter()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            "Cancel",
            style: GoogleFonts.inter(color: Colors.blueAccent),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          widget.titleType,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withValues(alpha: 0.15),
            height: 0.5,
          ),
        ),
      ),
      body: _localUidsList.isEmpty
          ? Center(
              child: Text(
                "No users found 🏜️",
                style: GoogleFonts.inter(color: Colors.grey, fontSize: 14),
              ),
            )
          : ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(top: 8),
              itemCount: _localUidsList.length,
              itemBuilder: (context, index) {
                String targetUid = _localUidsList[index];

                return StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(targetUid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData || !snapshot.data!.exists) {
                      return const SizedBox.shrink();
                    }

                    var userData =
                        snapshot.data!.data() as Map<String, dynamic>;
                    String username = userData['username'] ?? 'Banjara User';
                    String name = userData['name'] ?? '';
                    String profilePic = userData['profilePic'] ?? '';

                    return ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProfileScreen(userId: targetUid),
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundColor: isDark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                        backgroundImage: profilePic.isNotEmpty
                            ? CachedNetworkImageProvider(profilePic)
                            : const CachedNetworkImageProvider(
                                'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                              ),
                      ),
                      title: Text(
                        username,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                          color: textColor,
                        ),
                      ),
                      subtitle: Text(
                        name.isNotEmpty ? name : "MyBanjara User",
                        style: GoogleFonts.inter(
                          color: Colors.grey.shade500,
                          fontSize: 12.5,
                        ),
                      ),
                      trailing: StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(currentUid)
                            .snapshots(),
                        builder: (context, mySnapshot) {
                          if (!mySnapshot.hasData) return const SizedBox();
                          var myData =
                              mySnapshot.data!.data()
                                  as Map<String, dynamic>? ??
                              {};
                          List myFollowing = myData['following'] ?? [];
                          bool isFollowingTarget = myFollowing.contains(
                            targetUid,
                          );

                          return SizedBox(
                            height: 32,
                            child: widget.titleType == "Followers"
                                ? OutlinedButton(
                                    // 🌟 మన సొంత ఫాలోవర్స్ అయితే "Remove" బటన్ చూపిస్తుంది
                                    onPressed: () => _showRemoveFollowerSheet(
                                      context,
                                      targetUid,
                                      username,
                                      profilePic,
                                      textColor,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: Colors.grey.shade400,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                    ),
                                    child: Text(
                                      'Remove',
                                      style: GoogleFonts.inter(
                                        color: textColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  )
                                : OutlinedButton(
                                    // 🌟 ఫాలోయింగ్ లిస్ట్ అయితే ఎప్పటిలాగే అన్‌ఫాలో ఆప్షన్ ఉంటుంది
                                    onPressed: () {
                                      if (isFollowingTarget) {
                                        _showUnfollowSheet(
                                          context,
                                          targetUid,
                                          username,
                                          profilePic,
                                          textColor,
                                        );
                                      } else {
                                        FirestoreMethods().followUser(
                                          currentUid,
                                          targetUid,
                                        );
                                      }
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: isFollowingTarget
                                          ? Colors.transparent
                                          : Colors.blueAccent,
                                      side: BorderSide(
                                        color: isFollowingTarget
                                            ? Colors.grey.shade400
                                            : Colors.blueAccent,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                    ),
                                    child: Text(
                                      isFollowingTarget
                                          ? 'Following'
                                          : 'Follow',
                                      style: GoogleFonts.inter(
                                        color: isFollowingTarget
                                            ? textColor
                                            : Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
