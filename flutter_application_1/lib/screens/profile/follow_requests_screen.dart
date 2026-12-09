// lib/screens/profile/follow_requests_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'profile_screen.dart';
import '../../services/firestore_methods.dart'; // 🌟 ఇంపోర్ట్ యాడ్ చేసాం

class FollowRequestsScreen extends StatefulWidget {
  const FollowRequestsScreen({super.key});

  @override
  State<FollowRequestsScreen> createState() => _FollowRequestsScreenState();
}

class _FollowRequestsScreenState extends State<FollowRequestsScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool _isProcessing = false;

  Future<void> _acceptRequest(String requesterUid, String username) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .update({
            'followers': FieldValue.arrayUnion([requesterUid]),
            'followRequests': FieldValue.arrayRemove([requesterUid]),
          });

      await FirebaseFirestore.instance
          .collection('users')
          .doc(requesterUid)
          .update({
            'following': FieldValue.arrayUnion([currentUid]),
          });

      // 🌟 పుష్ నోటిఫికేషన్ ట్రిగ్గర్ అవ్వడానికి Helper ని వాడాం
      await FirestoreMethods().sendNotification(
        receiverId: requesterUid,
        senderId: currentUid,
        senderName: FirebaseAuth.instance.currentUser?.displayName ?? 'User',
        senderPic: FirebaseAuth.instance.currentUser?.photoURL ?? '',
        type: 'follow_accept',
        postId: '',
        postType: 'profile',
      );

      messenger.showSnackBar(
        SnackBar(
          content: Text("Accepted @$username's follow request! 🎉"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint("Error accepting request: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _rejectRequest(String requesterUid, String username) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .update({
            'followRequests': FieldValue.arrayRemove([requesterUid]),
          });

      messenger.showSnackBar(
        SnackBar(
          content: Text("Deleted @$username's follow request."),
          backgroundColor: Colors.grey.shade800,
        ),
      );
    } catch (e) {
      debugPrint("Error deleting request: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          'Follow Requests',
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
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CupertinoActivityIndicator(radius: 12));
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("Error loading requests."));
          }

          var userData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          List requestsList = userData['followRequests'] ?? [];

          if (requestsList.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.person_badge_plus,
                    size: 50,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "No pending follow requests 🤝",
                    style: GoogleFonts.inter(color: Colors.grey, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            itemCount: requestsList.length,
            itemBuilder: (context, index) {
              String requesterUid = requestsList[index];

              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(requesterUid)
                    .get(),
                builder: (context, requesterSnap) {
                  if (!requesterSnap.hasData || !requesterSnap.data!.exists) {
                    return const SizedBox.shrink();
                  }

                  var rData =
                      requesterSnap.data!.data() as Map<String, dynamic>;
                  String username = rData['username'] ?? 'User';
                  String name = rData['name'] ?? 'Banjara Member';
                  String profilePic = rData['profilePic'] ?? '';

                  return ListTile(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(userId: requesterUid),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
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
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: textColor,
                      ),
                    ),
                    subtitle: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: Colors.grey.shade500,
                        fontSize: 12.5,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 32,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            onPressed: _isProcessing
                                ? null
                                : () => _acceptRequest(requesterUid, username),
                            child: Text(
                              "Confirm",
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 32,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey.shade400),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            onPressed: _isProcessing
                                ? null
                                : () => _rejectRequest(requesterUid, username),
                            child: Text(
                              "Delete",
                              style: GoogleFonts.inter(
                                color: textColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
