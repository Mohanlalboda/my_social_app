// lib/screens/home/notifications_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:google_fonts/google_fonts.dart';

import '../profile/profile_screen.dart';
import '../profile/follow_requests_screen.dart';
import 'post_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? "";
  bool _isSelectionMode = false;
  final Set<String> _selectedNotifIds = {};

  @override
  void initState() {
    super.initState();
    _markNotificationsAsRead();
  }

  void _markNotificationsAsRead() async {
    if (currentUid.isEmpty) return;
    try {
      var snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('notifications')
          .get();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in snap.docs) {
        var data = doc.data();
        if (data['isSeen'] == false || data['isRead'] == false) {
          batch.update(doc.reference, {'isSeen': true, 'isRead': true});
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint("Error marking notifications as seen/read: $e");
    }
  }

  Future<void> _deleteSingleNotification(String notifId) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('notifications')
          .doc(notifId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Notification deleted! 🗑️"),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error deleting notification: $e");
    }
  }

  Future<void> _deleteSelectedNotifications() async {
    if (_selectedNotifIds.isEmpty) return;
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var id in _selectedNotifIds) {
        var docRef = FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .collection('notifications')
            .doc(id);
        batch.delete(docRef);
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${_selectedNotifIds.length} Notifications deleted! 🗑️",
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        setState(() {
          _selectedNotifIds.clear();
          _isSelectionMode = false;
        });
      }
    } catch (e) {
      debugPrint("Error deleting selected notifications: $e");
    }
  }

  Future<void> _deleteAllNotifications(List<QueryDocumentSnapshot> docs) async {
    if (docs.isEmpty) return;
    bool? confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Delete All Notifications?"),
        content: const Text(
          "Are you sure you want to clear all your notifications?",
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text("Cancel"),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text("Delete All"),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("All Notifications Cleared! 🧹"),
            duration: Duration(seconds: 2),
          ),
        );
        setState(() {
          _selectedNotifIds.clear();
          _isSelectionMode = false;
        });
      }
    } catch (e) {
      debugPrint("Error deleting all notifications: $e");
    }
  }

  Future<void> _acceptRequest(String requesterUid, String notifId) async {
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
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .collection('notifications')
          .doc(notifId)
          .update({
            'type': 'follow_accepted_past',
            'isSeen': true,
            'isRead': true,
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Request Accepted! 🎉"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint("Error accepting request: $e");
    }
  }

  Widget _buildFollowRequestsBanner(bool isDark) {
    if (currentUid.isEmpty) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        var userData = snapshot.data!.data() as Map<String, dynamic>;
        List followRequests = userData['followRequests'] ?? [];

        if (followRequests.isEmpty) return const SizedBox.shrink();

        return InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FollowRequestsScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: Colors.grey.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.blueAccent.withValues(
                        alpha: 0.15,
                      ),
                      child: const Icon(
                        CupertinoIcons.person_badge_plus,
                        color: Colors.blueAccent,
                      ),
                    ),
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          "${followRequests.length}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Follow Requests",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      Text(
                        "Approve or ignore requests",
                        style: GoogleFonts.inter(
                          color: Colors.grey.shade500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.grey.shade400,
                  size: 16,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 🌟 Thumbnail Widget with Video/Audio Icons
  Widget _buildPostThumbnail(
    String postThumbnail,
    String postType,
    bool isDark,
  ) {
    if (postType == 'audio') {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.deepPurple.shade100,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(
          CupertinoIcons.music_note_2,
          color: Colors.deepPurple,
          size: 22,
        ),
      );
    }

    if (postThumbnail.isEmpty) return const SizedBox.shrink();

    return Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: CachedNetworkImage(
              imageUrl: postThumbnail,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  Container(color: Colors.grey.shade200),
              errorWidget: (context, url, error) =>
                  Container(color: Colors.grey.shade300),
            ),
          ),
        ),
        if (postType == 'reel')
          Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              color: Colors.black54,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              CupertinoIcons.play_arrow_solid,
              color: Colors.white,
              size: 12,
            ),
          ),
      ],
    );
  }

  Widget _buildTrailingAction(
    String type,
    String senderUid,
    String notifId,
    String postThumbnail,
    String postId,
    String postType,
    bool isDark,
  ) {
    if (_isSelectionMode) {
      bool isSelected = _selectedNotifIds.contains(notifId);
      return Checkbox(
        value: isSelected,
        activeColor: Colors.blueAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        onChanged: (val) {
          setState(() {
            if (val == true) {
              _selectedNotifIds.add(notifId);
            } else {
              _selectedNotifIds.remove(notifId);
            }
          });
        },
      );
    }

    if (type == 'follow_request') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 32,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => _acceptRequest(senderUid, notifId),
              child: const Text(
                "Confirm",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 32,
            width: 70,
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
              onPressed: () => _deleteSingleNotification(notifId),
              child: Text(
                "Delete",
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      );
    } else if (postThumbnail.isNotEmpty || postType == 'audio') {
      return GestureDetector(
        onTap: () {
          if (postId.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PostDetailScreen(
                  postId: postId,
                  type: postType.isNotEmpty ? postType : 'post',
                ),
              ),
            );
          }
        },
        child: _buildPostThumbnail(postThumbnail, postType, isDark),
      );
    }
    return IconButton(
      icon: const Icon(CupertinoIcons.xmark, size: 16, color: Colors.grey),
      onPressed: () => _deleteSingleNotification(notifId),
    );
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
          _isSelectionMode
              ? '${_selectedNotifIds.length} Selected'
              : 'Notifications',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            color: textColor,
          ),
        ),
        actions: [
          if (!_isSelectionMode)
            IconButton(
              icon: const Icon(CupertinoIcons.checkmark_circle),
              tooltip: "Select Mode",
              onPressed: () => setState(() => _isSelectionMode = true),
            )
          else ...[
            TextButton(
              onPressed: () => setState(() {
                _isSelectionMode = false;
                _selectedNotifIds.clear();
              }),
              child: const Text(
                "Cancel",
                style: TextStyle(color: Colors.blueAccent),
              ),
            ),
            if (_selectedNotifIds.isNotEmpty)
              IconButton(
                icon: const Icon(
                  CupertinoIcons.trash_fill,
                  color: Colors.redAccent,
                ),
                tooltip: "Delete Selected",
                onPressed: _deleteSelectedNotifications,
              ),
          ],
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withValues(alpha: 0.15),
            height: 0.5,
          ),
        ),
      ),
      body: Column(
        children: [
          _buildFollowRequestsBanner(isDark),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .collection('notifications')
                  .orderBy('timestamp', descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CupertinoActivityIndicator(radius: 12),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          CupertinoIcons.bell_slash,
                          size: 60,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "No notifications yet. 🔕",
                          style: GoogleFonts.inter(
                            color: Colors.grey,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                var docs = snapshot.data!.docs;

                return Column(
                  children: [
                    // 🌟 Select All / Delete All Bar
                    if (_isSelectionMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        color: isDark
                            ? Colors.grey.shade900
                            : Colors.grey.shade100,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              icon: const Icon(
                                CupertinoIcons.check_mark_circled_solid,
                                size: 18,
                              ),
                              label: Text(
                                _selectedNotifIds.length == docs.length
                                    ? "Deselect All"
                                    : "Select All",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () {
                                setState(() {
                                  if (_selectedNotifIds.length == docs.length) {
                                    _selectedNotifIds.clear();
                                  } else {
                                    _selectedNotifIds.addAll(
                                      docs.map((d) => d.id),
                                    );
                                  }
                                });
                              },
                            ),
                            TextButton.icon(
                              icon: const Icon(
                                CupertinoIcons.trash,
                                color: Colors.redAccent,
                                size: 18,
                              ),
                              label: const Text(
                                "Delete All",
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () => _deleteAllNotifications(docs),
                            ),
                          ],
                        ),
                      ),

                    Expanded(
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.only(top: 8, bottom: 20),
                        itemCount: docs.length,
                        separatorBuilder: (context, index) => const Divider(
                          height: 1,
                          thickness: 0.2,
                          color: Colors.grey,
                        ),
                        itemBuilder: (context, index) {
                          var data = docs[index].data() as Map<String, dynamic>;
                          String notifId = docs[index].id;

                          String type = data['type'] ?? 'general';
                          String senderUid =
                              data['senderUid'] ?? data['uid'] ?? '';
                          String username = data['username'] ?? 'Banjara User';
                          String profilePic = data['profilePic'] ?? '';
                          String postThumbnail = data['postPic'] ?? '';
                          String postId = data['postId'] ?? '';
                          String postType = data['postType'] ?? 'post';
                          String commentText = data['text'] ?? '';
                          Timestamp? ts = data['timestamp'] as Timestamp?;
                          DateTime time = ts != null
                              ? ts.toDate()
                              : DateTime.now();

                          String message = "interacted with you.";
                          IconData iconData = CupertinoIcons.bell_fill;
                          Color iconColor = Colors.blueAccent;

                          if (type == 'like' || type == 'post_like') {
                            message = "liked your post ❤️";
                            iconData = CupertinoIcons.heart_fill;
                            iconColor = Colors.redAccent;
                          } else if (type == 'comment' ||
                              type == 'post_comment') {
                            message = commentText.isNotEmpty
                                ? 'commented: "$commentText" 💬'
                                : "commented on your post 💬";
                            iconData = CupertinoIcons.chat_bubble_fill;
                            iconColor = Colors.blueAccent;
                          } else if (type == 'reel_like') {
                            message = "liked your reel 🎬❤️";
                            iconData = CupertinoIcons.heart_fill;
                            iconColor = Colors.redAccent;
                          } else if (type == 'reel_comment') {
                            message = commentText.isNotEmpty
                                ? 'commented on your reel: "$commentText" 💬'
                                : "commented on your reel 🎬💬";
                            iconData = CupertinoIcons.chat_bubble_fill;
                            iconColor = Colors.blueAccent;
                          } else if (type == 'audio_like') {
                            message = "liked your audio track 🎵❤️";
                            iconData = CupertinoIcons.heart_fill;
                            iconColor = Colors.redAccent;
                          } else if (type == 'audio_comment') {
                            message = commentText.isNotEmpty
                                ? 'commented on your audio: "$commentText" 💬'
                                : "commented on your audio 🎵💬";
                            iconData = CupertinoIcons.chat_bubble_fill;
                            iconColor = Colors.blueAccent;
                          } else if (type == 'story_like') {
                            message = "liked your story ✨❤️";
                            iconData = CupertinoIcons.heart_fill;
                            iconColor = Colors.pinkAccent;
                          } else if (type == 'follow') {
                            message = "started following you 👤";
                            iconData = CupertinoIcons.person_solid;
                            iconColor = Colors.green;
                          } else if (type == 'follow_request') {
                            message = "sent you a follow request 📩";
                            iconData = CupertinoIcons.person_badge_plus;
                            iconColor = Colors.orangeAccent;
                          } else if (type == 'follow_accepted_past' ||
                              type == 'follow_accept') {
                            message = "accepted your follow request ✅";
                            iconData = CupertinoIcons.check_mark_circled_solid;
                            iconColor = Colors.green;
                          }

                          // 🌟🌟 Swipe to Delete Wrapper (Dismissible)
                          return Dismissible(
                            key: Key(notifId),
                            direction: DismissDirection.horizontal,
                            background: Container(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 20),
                              color: Colors.redAccent,
                              child: const Icon(
                                CupertinoIcons.trash_fill,
                                color: Colors.white,
                              ),
                            ),
                            secondaryBackground: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              color: Colors.redAccent,
                              child: const Icon(
                                CupertinoIcons.trash_fill,
                                color: Colors.white,
                              ),
                            ),
                            onDismissed: (direction) {
                              _deleteSingleNotification(notifId);
                            },
                            child: ListTile(
                              onTap: () {
                                if (_isSelectionMode) {
                                  setState(() {
                                    if (_selectedNotifIds.contains(notifId)) {
                                      _selectedNotifIds.remove(notifId);
                                    } else {
                                      _selectedNotifIds.add(notifId);
                                    }
                                  });
                                  return;
                                }

                                if (postId.isNotEmpty) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PostDetailScreen(
                                        postId: postId,
                                        type: postType,
                                      ),
                                    ),
                                  );
                                } else if (senderUid.isNotEmpty) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ProfileScreen(userId: senderUid),
                                    ),
                                  );
                                }
                              },
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              leading: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: Colors.grey.shade300,
                                    backgroundImage: CachedNetworkImageProvider(
                                      profilePic.isNotEmpty
                                          ? profilePic
                                          : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                    ),
                                  ),
                                  Positioned(
                                    bottom: -2,
                                    right: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: iconColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: bgColor,
                                          width: 2,
                                        ),
                                      ),
                                      child: Icon(
                                        iconData,
                                        color: Colors.white,
                                        size: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              title: RichText(
                                text: TextSpan(
                                  style: GoogleFonts.inter(
                                    color: textColor,
                                    fontSize: 13.5,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: "$username ",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    TextSpan(text: message),
                                  ],
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  timeago.format(time, locale: 'en_short'),
                                  style: GoogleFonts.inter(
                                    color: Colors.grey.shade500,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              trailing: _buildTrailingAction(
                                type,
                                senderUid,
                                notifId,
                                postThumbnail,
                                postId,
                                postType,
                                isDark,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
