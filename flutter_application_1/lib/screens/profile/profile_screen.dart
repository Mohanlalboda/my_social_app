// lib/screens/profile/profile_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // 🌟 For Clipboard
import 'package:share_plus/share_plus.dart'; // 🌟 For Sharing
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/cupertino.dart';

import '../../services/firestore_methods.dart';
import 'add_highlight_sheet.dart';
import 'edit_profile_screen.dart';
import 'follow_list_screen.dart';
import '../chat/chat_room_screen.dart';
import 'settings_screen.dart';
import '../wallet/wallet_screen.dart';

import 'widgets/profile_sub_screens.dart';
import 'widgets/profile_components.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  const ProfileScreen({super.key, this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late String targetUid;
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  late TabController _tabController;
  bool _isBioExpanded = false;

  @override
  void initState() {
    super.initState();
    targetUid = widget.userId ?? currentUid;
    _tabController = TabController(length: 3, vsync: this);
  }

  Map<String, dynamic> _getRankDetails(int points) {
    if (points >= 500) {
      return {"name": "Banjara Legend 👑", "color": Colors.amber, "next": 500};
    }
    if (points >= 100) {
      return {
        "name": "Banjara Warrior ⚔️",
        "color": Colors.orangeAccent,
        "next": 500,
      };
    }
    if (points >= 30) {
      return {
        "name": "Rising Banjara 🌟",
        "color": Colors.blueAccent,
        "next": 100,
      };
    }
    return {"name": "Banjara Explorer 🏕️", "color": Colors.green, "next": 30};
  }

  int _getViewsCount(Map<String, dynamic> data) {
    int count = 0;
    if (data['seenBy'] is List) {
      count = (data['seenBy'] as List).length;
    } else if (data['viewedBy'] is List) {
      count = (data['viewedBy'] as List).length;
    } else if (data['viewers'] is List) {
      count = (data['viewers'] as List).length;
    }
    if (count == 0) {
      if (data['views'] != null) {
        count = int.tryParse(data['views'].toString()) ?? 0;
      } else if (data['viewCount'] != null) {
        count = int.tryParse(data['viewCount'].toString()) ?? 0;
      }
    }
    if (count == 0) count = (data['likes'] as List?)?.length ?? 0;
    return count;
  }

  void _showDeleteHighlightDialog(String highlightId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Highlight? 🗑️',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: const Text(
          'Are you sure you want to permanently delete this highlight?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection('highlights')
                  .doc(highlightId)
                  .delete();

              if (!mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Highlight deleted! 🎉"),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightsSection(bool isMe, bool isDark) {
    return Container(
      height: 85,
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('highlights')
            .where(
              Filter.or(
                Filter('uid', isEqualTo: targetUid),
                Filter('ownerId', isEqualTo: targetUid),
              ),
            )
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox();
          var highlights = snapshot.data!.docs;
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: isMe ? highlights.length + 1 : highlights.length,
            itemBuilder: (context, index) {
              if (index == 0 && isMe) {
                return _buildHighlightCircle(
                  true,
                  "New",
                  isDark,
                  null,
                  [],
                  null,
                );
              }
              var hDoc = highlights[isMe ? index - 1 : index];
              var hData = hDoc.data() as Map<String, dynamic>;
              return _buildHighlightCircle(
                false,
                hData['name'] ?? '',
                isDark,
                hData['coverUrl'] ?? '',
                hData['mediaUrls'] ?? [],
                hDoc.id,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHighlightCircle(
    bool isAdd,
    String title,
    bool isDark,
    String? imgUrl,
    List<dynamic> mediaUrls,
    String? highlightId,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: GestureDetector(
        onTap: () {
          if (isAdd) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useRootNavigator: true,
              backgroundColor: isDark ? Colors.grey[900] : Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (_) => const AddHighlightSheet(),
            );
          } else if (mediaUrls.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => HighlightViewerScreen(mediaUrls: mediaUrls),
              ),
            );
          }
        },
        onLongPress: () {
          if (!isAdd && highlightId != null && targetUid == currentUid) {
            _showDeleteHighlightDialog(highlightId);
          }
        },
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey[400]!, width: 1),
                color: isDark ? Colors.grey[900] : Colors.grey[200],
              ),
              child: isAdd
                  ? Icon(Icons.add, color: isDark ? Colors.white : Colors.black)
                  : ClipOval(
                      child: imgUrl != null && imgUrl.isNotEmpty
                          ? Image.network(imgUrl, fit: BoxFit.cover)
                          : const Icon(Icons.image, color: Colors.grey),
                    ),
            ),
            const SizedBox(height: 4),
            Text(title, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }

  void _showDeleteReelDialog(String reelId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Reel? 🗑️',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: const Text(
          'Are you sure you want to permanently delete this reel video?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              String res = await FirestoreMethods().deleteReel(reelId);

              if (!mounted) return;

              if (res == "success") {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Reel deleted! 🎉"),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    bool isMe = targetUid == currentUid;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(targetUid)
              .snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Text('Profile');
            var uData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (uData['isPrivate'] == true)
                  const Icon(Icons.lock_outline_rounded, size: 18),
                if (uData['isPrivate'] == true) const SizedBox(width: 5),
                Text(
                  uData['username'] ?? 'Profile',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          if (isMe)
            IconButton(
              icon: Icon(Icons.menu_rounded, color: textColor, size: 28),
              tooltip: 'Settings',
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                if (result == 'saved') _tabController.animateTo(2);
              },
            ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(targetUid)
            .snapshots(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
            return const Center(child: Text('User not found.'));
          }

          var userData =
              userSnapshot.data!.data() as Map<String, dynamic>? ?? {};
          String username = userData['username'] ?? 'User';
          String profilePic = userData['profilePic'] ?? '';
          String bio = userData['bio'] ?? 'No bio yet.';
          List followers = userData['followers'] ?? [];
          List following = userData['following'] ?? [];
          List followRequests = userData['followRequests'] ?? [];

          bool isFollowing = followers.contains(currentUid);
          bool hasRequested = followRequests.contains(currentUid);
          bool isPrivate = userData['isPrivate'] ?? false;

          bool isVerified = userData['isVerified'] == true;
          bool isVIP = userData['isVIP'] == true;
          bool isPremium =
              userData['isPremium'] == true ||
              (userData['active_packages'] != null &&
                  (userData['active_packages'] as List).isNotEmpty);

          double userCoins = (userData['coins'] ?? 0.0).toDouble();

          // 🌟 Security Verification Logic
          bool needsVerification =
              (userData['phone'] == null ||
                  userData['phone'].toString().trim().isEmpty) ||
              (userData['email'] == null ||
                  userData['email'].toString().trim().isEmpty) ||
              !(FirebaseAuth.instance.currentUser?.emailVerified ?? false);

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('posts')
                .where(
                  Filter.or(
                    Filter('uid', isEqualTo: targetUid),
                    Filter('ownerId', isEqualTo: targetUid),
                  ),
                )
                .snapshots(),
            builder: (context, postsSnapshot) {
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('reels')
                    .where(
                      Filter.or(
                        Filter('uid', isEqualTo: targetUid),
                        Filter('ownerId', isEqualTo: targetUid),
                      ),
                    )
                    .snapshots(),
                builder: (context, reelsSnapshot) {
                  var allPostsDocs = postsSnapshot.hasData
                      ? postsSnapshot.data!.docs
                      : <DocumentSnapshot>[];
                  var nativeReelsDocs = reelsSnapshot.hasData
                      ? reelsSnapshot.data!.docs
                      : <DocumentSnapshot>[];

                  var purePostsDocs = allPostsDocs.where((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    return !(data['isReel'] == true ||
                        data['type'] == 'video' ||
                        data['type'] == 'reel' ||
                        data.containsKey('videoUrl'));
                  }).toList();

                  var oldReelsDocs = allPostsDocs.where((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    return data['isReel'] == true ||
                        data['type'] == 'video' ||
                        data['type'] == 'reel' ||
                        data.containsKey('videoUrl');
                  }).toList();

                  int totalContentCount =
                      allPostsDocs.length + nativeReelsDocs.length;

                  int totalPoints = (totalContentCount * 2) + followers.length;
                  var rankInfo = _getRankDetails(totalPoints);
                  Color rankColor = rankInfo['color'];

                  return NestedScrollView(
                    headerSliverBuilder: (context, innerBoxIsScrolled) {
                      return [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          colors: [
                                            rankColor,
                                            rankColor.withAlpha(100),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: rankColor.withAlpha(80),
                                            blurRadius: 15,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                      child: CircleAvatar(
                                        radius: 36,
                                        backgroundColor: isDark
                                            ? Colors.black
                                            : Colors.white,
                                        child: CircleAvatar(
                                          radius: 34,
                                          backgroundImage:
                                              CachedNetworkImageProvider(
                                                profilePic.isNotEmpty
                                                    ? profilePic
                                                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                              ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          ProfileStatColumn(
                                            label: 'Posts',
                                            count: totalContentCount.toString(),
                                            textColor: textColor,
                                          ),
                                          ProfileStatColumn(
                                            label: 'Followers',
                                            count: followers.length.toString(),
                                            textColor: textColor,
                                            onTap: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    FollowListScreen(
                                                      uidsList: followers,
                                                      titleType: "Followers",
                                                    ),
                                              ),
                                            ),
                                          ),
                                          ProfileStatColumn(
                                            label: 'Following',
                                            count: following.length.toString(),
                                            textColor: textColor,
                                            onTap: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    FollowListScreen(
                                                      uidsList: following,
                                                      titleType: "Following",
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      username,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: textColor,
                                      ),
                                    ),
                                    if (isVIP || isPremium || isVerified)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 5),
                                        child: Icon(
                                          Icons.verified,
                                          color: Colors.blueAccent,
                                          size: 18,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bio,
                                      maxLines: _isBioExpanded ? null : 2,
                                      overflow: _isBioExpanded
                                          ? TextOverflow.visible
                                          : TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                        fontSize: 14,
                                      ),
                                    ),
                                    if (bio.length > 50 && !_isBioExpanded)
                                      GestureDetector(
                                        onTap: () => setState(
                                          () => _isBioExpanded = true,
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.only(top: 2),
                                          child: Text(
                                            "more",
                                            style: TextStyle(
                                              color: Colors.blueAccent,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                // 🌟 VERIFICATION BANNER (Fix applied)
                                if (isMe && needsVerification)
                                  GestureDetector(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => EditProfileScreen(
                                          userData: userData,
                                        ),
                                      ),
                                    ),
                                    child: Container(
                                      margin: const EdgeInsets.only(top: 15),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.orangeAccent.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.orangeAccent.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            CupertinoIcons
                                                .exclamationmark_triangle_fill,
                                            color: Colors.orange,
                                            size: 24,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              "Please verify your Phone Number and Gmail ID to secure your account. Tap to verify.",
                                              style: GoogleFonts.inter(
                                                color: isDark
                                                    ? Colors.white
                                                    : Colors.black87,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            CupertinoIcons.chevron_right,
                                            color: Colors.orange,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                // 🌟 NEW: REFERRAL CODE SHARE/COPY BANNER
                                if (isMe &&
                                    userData['referralCode'] != null &&
                                    userData['referralCode']
                                        .toString()
                                        .isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(top: 15),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.grey[900]
                                          : Colors.grey[100],
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.blueAccent.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons.gift_fill,
                                          color: Colors.blueAccent,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Your Referral Code",
                                                style: GoogleFonts.inter(
                                                  color: Colors.grey,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                userData['referralCode'],
                                                style: GoogleFonts.inter(
                                                  color: isDark
                                                      ? Colors.white
                                                      : Colors.black,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 1.0,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            CupertinoIcons.doc_on_doc,
                                            color: Colors.blueAccent,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            Clipboard.setData(
                                              ClipboardData(
                                                text: userData['referralCode'],
                                              ),
                                            );
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  "Code Copied! 📋",
                                                ),
                                                backgroundColor: Colors.green,
                                              ),
                                            );
                                          },
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            CupertinoIcons.share,
                                            color: Colors.green,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            Share.share(
                                              "Hey! Join the MyBanjara app 🌟.\n\nUse my Referral Code: *${userData['referralCode']}* while signing up to get a 50 Coins Welcome Bonus! 🎁\n\nDownload here: https://play.google.com/store/apps/details?id=com.mybanjara.app",
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),

                                const SizedBox(height: 14),

                                Row(
                                  children: [
                                    Expanded(
                                      child: BanjaraBadgeWidget(
                                        totalPoints: totalPoints,
                                        isDark: isDark,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FamilyTreeSection(
                                        targetUid: targetUid,
                                        isDark: isDark,
                                      ),
                                    ),
                                  ],
                                ),
                                _buildHighlightsSection(isMe, isDark),
                                const SizedBox(height: 8),

                                SizedBox(
                                  width: double.infinity,
                                  height: 38,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: isMe
                                            ? ElevatedButton(
                                                onPressed: () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        EditProfileScreen(
                                                          userData: userData,
                                                        ),
                                                  ),
                                                ),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: isDark
                                                      ? Colors.grey[900]
                                                      : Colors.grey[200],
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                ),
                                                child: Text(
                                                  'Edit Profile',
                                                  style: TextStyle(
                                                    color: textColor,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              )
                                            : Row(
                                                children: [
                                                  Expanded(
                                                    child: ElevatedButton(
                                                      onPressed: () async {
                                                        final messenger =
                                                            ScaffoldMessenger.of(
                                                              context,
                                                            );
                                                        if (isPrivate &&
                                                            !isFollowing &&
                                                            !hasRequested) {
                                                          await FirebaseFirestore
                                                              .instance
                                                              .collection(
                                                                'users',
                                                              )
                                                              .doc(targetUid)
                                                              .update({
                                                                'followRequests':
                                                                    FieldValue.arrayUnion([
                                                                      currentUid,
                                                                    ]),
                                                              });

                                                          messenger.showSnackBar(
                                                            const SnackBar(
                                                              content: Text(
                                                                "Follow Request Sent! 📨",
                                                              ),
                                                            ),
                                                          );
                                                        } else {
                                                          await FirestoreMethods()
                                                              .followUser(
                                                                currentUid,
                                                                targetUid,
                                                              );
                                                        }
                                                      },
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            isFollowing ||
                                                                hasRequested
                                                            ? (isDark
                                                                  ? Colors
                                                                        .grey[900]
                                                                  : Colors
                                                                        .grey[200])
                                                            : Colors.blueAccent,
                                                        elevation: 0,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        isFollowing
                                                            ? 'Following'
                                                            : (hasRequested
                                                                  ? 'Requested'
                                                                  : 'Follow'),
                                                        style: TextStyle(
                                                          color:
                                                              isFollowing ||
                                                                  hasRequested
                                                              ? textColor
                                                              : Colors.white,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: ElevatedButton(
                                                      onPressed: () => Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              ChatRoomScreen(
                                                                receiverUid:
                                                                    targetUid,
                                                                receiverUsername:
                                                                    username,
                                                              ),
                                                        ),
                                                      ),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: isDark
                                                            ? Colors.grey[900]
                                                            : Colors.grey[200],
                                                        elevation: 0,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        'Message',
                                                        style: TextStyle(
                                                          color: textColor,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 10),
                                        GestureDetector(
                                          onTap: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const WalletScreen(),
                                            ),
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.amber.withAlpha(35),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: Colors.amber.withAlpha(
                                                  128,
                                                ),
                                              ),
                                            ),
                                            child: Center(
                                              child: Row(
                                                children: [
                                                  const Text(
                                                    "🪙",
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    userCoins.toStringAsFixed(
                                                      1,
                                                    ),
                                                    style: GoogleFonts.inter(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: isDark
                                                          ? Colors
                                                                .amber
                                                                .shade400
                                                          : Colors
                                                                .amber
                                                                .shade700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 15),
                              ],
                            ),
                          ),
                        ),
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: SliverAppBarDelegate(
                            TabBar(
                              controller: _tabController,
                              indicatorColor: textColor,
                              labelColor: textColor,
                              unselectedLabelColor: Colors.grey,
                              tabs: const [
                                Tab(icon: Icon(Icons.grid_on_rounded)),
                                Tab(icon: Icon(Icons.movie_creation_outlined)),
                                Tab(icon: Icon(Icons.bookmark_border_rounded)),
                              ],
                            ),
                            isDark ? Colors.black : Colors.white,
                          ),
                        ),
                      ];
                    },
                    body: (!isMe && isPrivate && !isFollowing)
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 60,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'This Account is Private',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Follow to see their photos and videos.',
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              purePostsDocs.isEmpty
                                  ? const Center(
                                      child: Text(
                                        "No Posts Yet 📸",
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    )
                                  : GridView.builder(
                                      padding: const EdgeInsets.all(2),
                                      itemCount: purePostsDocs.length,
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 3,
                                            crossAxisSpacing: 2,
                                            mainAxisSpacing: 2,
                                          ),
                                      itemBuilder: (context, index) {
                                        var data =
                                            purePostsDocs[index].data()
                                                as Map<String, dynamic>;
                                        String postUrl =
                                            (data['postUrls'] ??
                                                    data['postData'] ??
                                                    [])
                                                .isNotEmpty
                                            ? (data['postUrls'] ??
                                                  data['postData'])[0]
                                            : data['postUrl'] ?? '';
                                        bool isAudio =
                                            data['type'] == 'audio' ||
                                            postUrl.contains('.mp3') ||
                                            postUrl.contains('.m4a');
                                        return GestureDetector(
                                          onTap: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ScrollableFeedScreen(
                                                    docs: purePostsDocs,
                                                    initialIndex: index,
                                                    title: 'Posts',
                                                    isReel: false,
                                                  ),
                                            ),
                                          ),
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              isAudio
                                                  ? Container(
                                                      color: Colors.grey[850],
                                                      child: const Center(
                                                        child: Icon(
                                                          Icons.music_note,
                                                          color: Colors.white,
                                                          size: 40,
                                                        ),
                                                      ),
                                                    )
                                                  : (postUrl.isNotEmpty
                                                        ? Image.network(
                                                            postUrl,
                                                            fit: BoxFit.cover,
                                                            errorBuilder:
                                                                (
                                                                  c,
                                                                  e,
                                                                  s,
                                                                ) => const Icon(
                                                                  Icons
                                                                      .broken_image,
                                                                  color: Colors
                                                                      .grey,
                                                                ),
                                                          )
                                                        : const Icon(
                                                            Icons.image,
                                                            color: Colors.grey,
                                                          )),
                                              Positioned(
                                                bottom: 5,
                                                left: 5,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withAlpha(150),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        Icons.remove_red_eye,
                                                        color: Colors.white,
                                                        size: 14,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        "${_getViewsCount(data)}",
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                              Builder(
                                builder: (context) {
                                  List<DocumentSnapshot> allCombinedReelsDocs =
                                      [
                                        ...nativeReelsDocs,
                                        ...oldReelsDocs,
                                      ]..sort(
                                        (a, b) =>
                                            ((b.data() as Map)['timestamp'] ??
                                                    (b.data()
                                                            as Map)['datePublished']
                                                        as Timestamp? ??
                                                    Timestamp.now())
                                                .compareTo(
                                                  (a.data()
                                                          as Map)['timestamp'] ??
                                                      (a.data()
                                                              as Map)['datePublished']
                                                          as Timestamp? ??
                                                      Timestamp.now(),
                                                ),
                                      );
                                  if (allCombinedReelsDocs.isEmpty) {
                                    return const Center(
                                      child: Text(
                                        'No Reels Yet 🎬',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    );
                                  }
                                  return GridView.builder(
                                    padding: const EdgeInsets.all(2),
                                    itemCount: allCombinedReelsDocs.length,
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          crossAxisSpacing: 2,
                                          mainAxisSpacing: 2,
                                          childAspectRatio: 0.7,
                                        ),
                                    itemBuilder: (context, index) {
                                      var reelDoc = allCombinedReelsDocs[index];
                                      var rData =
                                          reelDoc.data()
                                              as Map<String, dynamic>;
                                      String thumbUrl =
                                          rData['thumbnailUrl'] ??
                                          rData['coverUrl'] ??
                                          '';
                                      return GestureDetector(
                                        onLongPress: isMe
                                            ? () => _showDeleteReelDialog(
                                                reelDoc.id,
                                              )
                                            : null,
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ScrollableFeedScreen(
                                                  docs: allCombinedReelsDocs,
                                                  initialIndex: index,
                                                  title: 'Reels 🎬',
                                                  isReel: true,
                                                ),
                                          ),
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Container(
                                              color: isDark
                                                  ? Colors.grey[900]
                                                  : Colors.grey[200],
                                              child: thumbUrl.isNotEmpty
                                                  ? Image.network(
                                                      thumbUrl,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (c, e, s) =>
                                                          const Center(
                                                            child: Icon(
                                                              Icons
                                                                  .play_circle_outline,
                                                              color:
                                                                  Colors.white,
                                                              size: 32,
                                                            ),
                                                          ),
                                                    )
                                                  : const Center(
                                                      child: Icon(
                                                        Icons
                                                            .play_circle_outline,
                                                        color: Colors.white,
                                                        size: 32,
                                                      ),
                                                    ),
                                            ),
                                            const Positioned(
                                              top: 4,
                                              right: 4,
                                              child: Icon(
                                                Icons.play_arrow_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                            ),
                                            Positioned(
                                              bottom: 5,
                                              left: 5,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withAlpha(
                                                    150,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.play_arrow_rounded,
                                                      color: Colors.white,
                                                      size: 14,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      "${_getViewsCount(rData)}",
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                              (!isMe)
                                  ? const Center(
                                      child: Text(
                                        '🔒 Saved items are private',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    )
                                  : StreamBuilder<QuerySnapshot>(
                                      stream: FirebaseFirestore.instance
                                          .collection('posts')
                                          .where(
                                            'savedBy',
                                            arrayContains: currentUid,
                                          )
                                          .snapshots(),
                                      builder: (context, postsSnap) {
                                        return StreamBuilder<QuerySnapshot>(
                                          stream: FirebaseFirestore.instance
                                              .collection('reels')
                                              .where(
                                                'savedBy',
                                                arrayContains: currentUid,
                                              )
                                              .snapshots(),
                                          builder: (context, reelsSnap) {
                                            if (!postsSnap.hasData ||
                                                !reelsSnap.hasData) {
                                              return const Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              );
                                            }
                                            var allSavedDocs =
                                                <DocumentSnapshot>[
                                                  ...postsSnap.data!.docs,
                                                  ...reelsSnap.data!.docs,
                                                ]..sort(
                                                  (a, b) =>
                                                      ((b.data() as Map)['timestamp'] ??
                                                              (b.data()
                                                                      as Map)['datePublished']
                                                                  as Timestamp? ??
                                                              Timestamp.now())
                                                          .compareTo(
                                                            (a.data()
                                                                    as Map)['timestamp'] ??
                                                                (a.data()
                                                                        as Map)['datePublished']
                                                                    as Timestamp? ??
                                                                Timestamp.now(),
                                                          ),
                                                );
                                            if (allSavedDocs.isEmpty) {
                                              return const Center(
                                                child: Text(
                                                  'No Saved Collections Yet 📥',
                                                  style: TextStyle(
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              );
                                            }
                                            return GridView.builder(
                                              padding: const EdgeInsets.all(2),
                                              itemCount: allSavedDocs.length,
                                              gridDelegate:
                                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                                    crossAxisCount: 3,
                                                    crossAxisSpacing: 2,
                                                    mainAxisSpacing: 2,
                                                  ),
                                              itemBuilder: (context, index) {
                                                var data =
                                                    allSavedDocs[index].data()
                                                        as Map<String, dynamic>;
                                                bool isReel =
                                                    data.containsKey(
                                                      'videoUrl',
                                                    ) ||
                                                    data['type'] == 'video' ||
                                                    data['type'] == 'reel' ||
                                                    data['isReel'] == true;
                                                String thumbUrl =
                                                    data['thumbnailUrl'] ??
                                                    data['coverUrl'] ??
                                                    '';
                                                String postUrl =
                                                    (data['postUrls'] ??
                                                            data['postData'] ??
                                                            [])
                                                        .isNotEmpty
                                                    ? (data['postUrls'] ??
                                                          data['postData'])[0]
                                                    : data['postUrl'] ??
                                                          data['videoUrl'] ??
                                                          '';
                                                return GestureDetector(
                                                  onTap: () => Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          ScrollableFeedScreen(
                                                            docs: allSavedDocs,
                                                            initialIndex: index,
                                                            title:
                                                                'Saved Collection',
                                                            isReel: isReel,
                                                          ),
                                                    ),
                                                  ),
                                                  child: Stack(
                                                    fit: StackFit.expand,
                                                    children: [
                                                      isReel
                                                          ? (thumbUrl.isNotEmpty
                                                                ? Image.network(
                                                                    thumbUrl,
                                                                    fit: BoxFit
                                                                        .cover,
                                                                    errorBuilder: (c, e, s) => Container(
                                                                      color: Colors
                                                                          .grey[900],
                                                                      child: const Center(
                                                                        child: Icon(
                                                                          Icons
                                                                              .play_circle_outline,
                                                                          color:
                                                                              Colors.white,
                                                                          size:
                                                                              32,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  )
                                                                : Container(
                                                                    color: Colors
                                                                        .grey[900],
                                                                    child: const Center(
                                                                      child: Icon(
                                                                        Icons
                                                                            .play_circle_outline,
                                                                        color: Colors
                                                                            .white,
                                                                        size:
                                                                            32,
                                                                      ),
                                                                    ),
                                                                  ))
                                                          : (postUrl.isNotEmpty
                                                                ? Image.network(
                                                                    postUrl,
                                                                    fit: BoxFit
                                                                        .cover,
                                                                    errorBuilder:
                                                                        (
                                                                          c,
                                                                          e,
                                                                          s,
                                                                        ) => const Icon(
                                                                          Icons
                                                                              .broken_image,
                                                                          color:
                                                                              Colors.grey,
                                                                        ),
                                                                  )
                                                                : const Icon(
                                                                    Icons.image,
                                                                    color: Colors
                                                                        .grey,
                                                                  )),
                                                      Positioned(
                                                        top: 4,
                                                        right: 4,
                                                        child: Icon(
                                                          isReel
                                                              ? Icons
                                                                    .play_arrow_rounded
                                                              : Icons
                                                                    .photo_library_rounded,
                                                          color: Colors.white,
                                                          size: 16,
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
