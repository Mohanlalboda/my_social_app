// lib/screens/home/widgets/home_post_card.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:visibility_detector/visibility_detector.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../hashtag_feed_screen.dart';

import '../../../services/firestore_methods.dart';
import '../../../services/coin_economy_service.dart';
import '../../../services/fcm_sender_service.dart';
import '../../profile/profile_screen.dart';
import '../comments_screen.dart';
import '../../../widgets/universal_share_sheet.dart';

class HomePostCard extends StatefulWidget {
  final Map<String, dynamic> postData;
  final String postId;
  final bool isActive;

  const HomePostCard({
    super.key,
    required this.postData,
    required this.postId,
    this.isActive = false,
  });

  @override
  State<HomePostCard> createState() => _HomePostCardState();
}

class _HomePostCardState extends State<HomePostCard> {
  static final Set<String> _globalHiddenPosts = {};
  static final Set<String> _globalBlockedUsers = {};

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _isAudio = false;
  bool _showHeartAnimation = false;
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  bool _isFollowing = false;
  int _commentCount = 0;
  bool _isLiked = false;
  int _likeCount = 0;
  bool _isSaved = false;
  int _currentImageIndex = 0;
  bool _isCaptionExpanded = false;

  late final Key _visibilityKey;

  @override
  void initState() {
    super.initState();
    _visibilityKey = Key('post_${widget.postId}');
    String type = widget.postData['type'] ?? '';

    List<dynamic> mediaList =
        widget.postData['postUrls'] ?? widget.postData['postData'] ?? [];
    String postUrl = mediaList.isNotEmpty
        ? mediaList[0]
        : (widget.postData['postUrl'] ?? widget.postData['videoUrl'] ?? '');

    _isAudio =
        type == 'audio' ||
        postUrl.contains('.m4a') ||
        postUrl.contains('.mp3') ||
        postUrl.contains('.aac');
    _isLiked = (widget.postData['likes'] ?? []).contains(currentUid);
    _likeCount = (widget.postData['likes'] ?? []).length;
    _isSaved = (widget.postData['savedBy'] ?? widget.postData['saved'] ?? [])
        .contains(currentUid);

    _fetchCommentCount();
    _checkIfFollowing();

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
  }

  void _fetchCommentCount() async {
    try {
      var snap = await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .collection('comments')
          .get();
      if (!mounted) return;
      setState(() => _commentCount = snap.docs.length);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  void _checkIfFollowing() async {
    String postUid = widget.postData['uid'] ?? widget.postData['ownerId'] ?? '';
    if (postUid.isNotEmpty && postUid != currentUid) {
      try {
        var snap = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .get();
        if (!mounted) return;
        List following = snap.data()?['following'] ?? [];
        setState(() => _isFollowing = following.contains(postUid));
      } catch (e) {
        debugPrint("Error: $e");
      }
    }
  }

  void _toggleFollow() async {
    setState(() => _isFollowing = !_isFollowing);
    String targetUid =
        widget.postData['uid'] ?? widget.postData['ownerId'] ?? '';

    if (targetUid.isEmpty) return;
    try {
      if (_isFollowing) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .update({
              'following': FieldValue.arrayUnion([targetUid]),
            });
        await FirebaseFirestore.instance
            .collection('users')
            .doc(targetUid)
            .update({
              'followers': FieldValue.arrayUnion([currentUid]),
            });
      } else {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .update({
              'following': FieldValue.arrayRemove([targetUid]),
            });
        await FirebaseFirestore.instance
            .collection('users')
            .doc(targetUid)
            .update({
              'followers': FieldValue.arrayRemove([currentUid]),
            });
      }
    } catch (e) {
      if (mounted) setState(() => _isFollowing = !_isFollowing);
    }
  }

  void _toggleLike() {
    setState(() {
      if (_isLiked) {
        _isLiked = false;
        _likeCount = (_likeCount > 0) ? _likeCount - 1 : 0;
      } else {
        _isLiked = true;
        _likeCount += 1;
        _showHeartAnimation = true;
        Timer(const Duration(milliseconds: 700), () {
          if (mounted) setState(() => _showHeartAnimation = false);
        });

        String ownerId =
            widget.postData['uid'] ?? widget.postData['ownerId'] ?? '';
        if (currentUid != ownerId && ownerId.isNotEmpty) {
          List<dynamic> postUrls =
              widget.postData['postUrls'] ?? widget.postData['postData'] ?? [];
          String postPic = postUrls.isNotEmpty ? postUrls[0] : '';

          FirebaseFirestore.instance
              .collection('users')
              .doc(ownerId)
              .collection('notifications')
              .add({
                'senderUid': currentUid,
                'username':
                    FirebaseAuth.instance.currentUser?.displayName ?? 'Someone',
                'profilePic': FirebaseAuth.instance.currentUser?.photoURL ?? '',
                'type': 'like',
                'postId': widget.postId,
                'postType': 'post',
                'postPic': postPic,
                'isSeen': false,
                'timestamp': FieldValue.serverTimestamp(),
              });

          FcmSenderService.sendNotification(
            receiverId: ownerId,
            title: "New Like! ❤️️",
            body: "Someone liked your post.",
          );
        }
      }
    });

    FirestoreMethods().likePost(
      widget.postId,
      currentUid,
      widget.postData['likes'] ?? [],
    );
  }

  void _toggleSave() {
    setState(() => _isSaved = !_isSaved);
    FirestoreMethods().savePost(
      widget.postId,
      currentUid,
      widget.postData['savedBy'] ?? widget.postData['saved'] ?? [],
    );
  }

  void _showTippingSheet(
    BuildContext context,
    String creatorUid,
    String creatorName,
  ) {
    TextEditingController customAmountController = TextEditingController();
    bool isSending = false;
    String currentUserName =
        FirebaseAuth.instance.currentUser?.displayName ?? 'A Fan';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              top: 20,
              left: 20,
              right: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Icon(
                  CupertinoIcons.gift_fill,
                  color: Colors.purpleAccent,
                  size: 50,
                ),
                const SizedBox(height: 10),
                Text(
                  "Support $creatorName",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const Text(
                  "Send coins to appreciate their content! 💖",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 25),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _quickCoinButton(
                      "🪙 5",
                      () => setModalState(
                        () => customAmountController.text = "5",
                      ),
                    ),
                    _quickCoinButton(
                      "🪙 10",
                      () => setModalState(
                        () => customAmountController.text = "10",
                      ),
                    ),
                    _quickCoinButton(
                      "🪙 50",
                      () => setModalState(
                        () => customAmountController.text = "50",
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                TextField(
                  controller: customAmountController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.black),
                  decoration: InputDecoration(
                    labelText: "Custom Coin Amount",
                    labelStyle: const TextStyle(color: Colors.grey),
                    prefixIcon: const Icon(
                      Icons.monetization_on,
                      color: Colors.amber,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
                const SizedBox(height: 25),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: isSending
                        ? null
                        : () async {
                            double amount =
                                double.tryParse(customAmountController.text) ??
                                0.0;
                            if (amount <= 0) return;

                            setModalState(() => isSending = true);

                            bool success = await CoinEconomyService.sendGift(
                              senderUid: currentUid,
                              receiverUid: creatorUid,
                              amount: amount,
                              senderName: currentUserName,
                              receiverName: creatorName,
                            );

                            if (!ctx.mounted) return;
                            setModalState(() => isSending = false);

                            if (success) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Gift Sent! 🎁"),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Insufficient balance!"),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          },
                    child: isSending
                        ? const CupertinoActivityIndicator(color: Colors.white)
                        : const Text(
                            "Send Gift 🎁",
                            style: TextStyle(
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
          );
        },
      ),
    );
  }

  Widget _quickCoinButton(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
      backgroundColor: Colors.amber.shade100,
      onPressed: onTap,
    );
  }

  void _openHashtagExplorer(String hashtag) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HashtagFeedScreen(hashtag: hashtag)),
    );
  }

  List<TextSpan> _buildCaptionSpans(String caption, Color defaultColor) {
    List<TextSpan> spans = [];
    List<String> words = caption.split(' ');
    for (var word in words) {
      if (word.startsWith('#')) {
        spans.add(
          TextSpan(
            text: '$word ',
            style: const TextStyle(
              color: Colors.blueAccent,
              fontWeight: FontWeight.w600,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => _openHashtagExplorer(word),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: '$word ',
            style: TextStyle(color: defaultColor),
          ),
        );
      }
    }
    return spans;
  }

  void _showReportReasonsSheet(String targetPostId, String postOwnerUid) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    List<String> reportReasons = [
      "Spam or Scam 🛑",
      "Nudity or Sexual Content 🔞",
      "Hate Speech or Abusive Language ⚠️",
      "Violence or Harmful Behavior ⚔️",
      "False Information ❌",
      "Other reasons",
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Text(
              "Report Post 🚨",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              "Why are you reporting this post?",
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 15),

            SizedBox(
              height: 250,
              child: ListView.builder(
                itemCount: reportReasons.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text(
                      reportReasons[index],
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 14,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: Colors.grey,
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      setState(() => _globalHiddenPosts.add(targetPostId));

                      await FirebaseFirestore.instance
                          .collection('reports')
                          .add({
                            'postId': targetPostId,
                            'type': 'post',
                            'reason': reportReasons[index],
                            'reportedUserUid': postOwnerUid,
                            'reportedByUid': currentUid,
                            'timestamp': FieldValue.serverTimestamp(),
                            'status': 'pending',
                          });

                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Report submitted! Post hidden from your feed. 🛡️",
                          ),
                          backgroundColor: Colors.green,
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
    );
  }

  Future<void> _blockUser(String targetUserUid) async {
    try {
      setState(() => _globalBlockedUsers.add(targetUserUid));

      await FirebaseFirestore.instance.collection('users').doc(currentUid).set({
        'blockedUsers': FieldValue.arrayUnion([targetUserUid]),
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("User blocked. You won't see their posts anymore. 🚫"),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (e) {
      debugPrint("Error blocking user: $e");
    }
  }

  void _showEditPostDialog(String currentCaption) {
    TextEditingController editController = TextEditingController(
      text: currentCaption,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Edit Post",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "You can update the caption below.",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: editController,
              maxLines: 4,
              style: GoogleFonts.inter(
                fontSize: 14.5,
                color: isDark ? Colors.white : Colors.black,
              ),
              decoration: InputDecoration(
                hintText: "Write a new caption...",
                hintStyle: TextStyle(color: Colors.grey.shade500),
                filled: true,
                fillColor: isDark ? Colors.black : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              "Cancel",
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blueAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 0,
            ),
            onPressed: () async {
              String newCaption = editController.text.trim();
              Navigator.pop(ctx);
              try {
                await FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.postId)
                    .update({'caption': newCaption, 'description': newCaption});

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Post updated successfully! ✅"),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                debugPrint("Error updating caption: $e");
              }
            },
            child: Text(
              "Save",
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMoreOptions(
    bool isMine,
    String postOwnerUid,
    String currentCaption,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 10),

          if (isMine) ...[
            ListTile(
              leading: const Icon(
                CupertinoIcons.pencil,
                color: Colors.blueAccent,
                size: 26,
              ),
              title: const Text(
                'Edit Post',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showEditPostDialog(currentCaption);
              },
            ),
            ListTile(
              leading: const Icon(
                CupertinoIcons.delete,
                color: Colors.redAccent,
                size: 26,
              ),
              title: const Text(
                'Delete Post',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.redAccent,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                setState(() => _globalHiddenPosts.add(widget.postId));
                await FirestoreMethods().deletePost(widget.postId);
              },
            ),
          ] else ...[
            ListTile(
              leading: const Icon(
                CupertinoIcons.flag,
                color: Colors.orangeAccent,
                size: 26,
              ),
              title: const Text(
                'Report Post',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showReportReasonsSheet(widget.postId, postOwnerUid);
              },
            ),
            ListTile(
              leading: const Icon(
                CupertinoIcons.eye_slash,
                color: Colors.blueAccent,
                size: 26,
              ),
              title: const Text(
                'Block This Post (Hide)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                setState(() => _globalHiddenPosts.add(widget.postId));

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Post hidden from your feed. 👁️‍🗨️️"),
                  ),
                );

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUid)
                    .set({
                      'hiddenPosts': FieldValue.arrayUnion([widget.postId]),
                    }, SetOptions(merge: true));
              },
            ),
            ListTile(
              leading: const Icon(
                CupertinoIcons.person_crop_circle_badge_xmark,
                color: Colors.redAccent,
                size: 26,
              ),
              title: const Text(
                'Block User',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.redAccent,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _blockUser(postOwnerUid);
              },
            ),
          ],
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String postUid = widget.postData['ownerId'] ?? widget.postData['uid'] ?? '';

    if (_globalHiddenPosts.contains(widget.postId) ||
        _globalBlockedUsers.contains(postUid)) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    String username = widget.postData['username'] ?? 'User';
    bool isVerified = widget.postData['isVerified'] == true;
    String profilePic = widget.postData['profilePic'] ?? '';
    String description =
        widget.postData['description'] ?? widget.postData['caption'] ?? '';

    List<dynamic> postUrls =
        widget.postData['postUrls'] ?? widget.postData['postData'] ?? [];
    String postUrl =
        widget.postData['postUrl'] ?? widget.postData['videoUrl'] ?? '';
    if (postUrls.isNotEmpty && postUrl.isEmpty) postUrl = postUrls[0];
    if (postUrls.isEmpty && postUrl.isNotEmpty) postUrls = [postUrl];

    bool isMine = currentUid == postUid;

    var timeData =
        widget.postData['datePublished'] ?? widget.postData['timestamp'];
    DateTime pubDate = DateTime.now();
    if (timeData is Timestamp) {
      pubDate = timeData.toDate();
    } else if (timeData is String) {
      pubDate = DateTime.tryParse(timeData) ?? DateTime.now();
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(postUid)
          .snapshots(),
      builder: (context, userSnap) {
        if (userSnap.hasData && userSnap.data!.exists) {
          var uData = userSnap.data!.data() as Map<String, dynamic>;
          isVerified = uData['isVerified'] == true;
          username = uData['username'] ?? username;
          profilePic = uData['profilePic'] ?? profilePic;
        }

        return VisibilityDetector(
          key: _visibilityKey,
          onVisibilityChanged: (info) {
            try {
              if (info.visibleFraction < 0.2) {
                if (_isAudio && _isPlaying) {
                  _audioPlayer.pause();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _isPlaying = false);
                  });
                }
              }
            } catch (e) {
              debugPrint("Error: $e");
            }
          },
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
            decoration: BoxDecoration(
              color: cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  // 🌟 THE FIX: ఇక్కడ Padding ని 12.0 నుండి 10.0 కి తగ్గించాను
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 10.0,
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (postUid.isNotEmpty)
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(userId: postUid),
                              ),
                            );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.grey.withValues(alpha: 0.2),
                              width: 1,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundImage: CachedNetworkImageProvider(
                              profilePic.isNotEmpty
                                  ? profilePic
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: GestureDetector(
                                    onTap: () {
                                      if (postUid.isNotEmpty)
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ProfileScreen(userId: postUid),
                                          ),
                                        );
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            username,
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14.5,
                                              color: textColor,
                                              letterSpacing: -0.3,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isVerified) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.verified,
                                            color: Colors.blueAccent,
                                            size: 15,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (!isMine)
                                  GestureDetector(
                                    onTap: _toggleFollow,
                                    child: Text(
                                      _isFollowing ? "• Following" : "• Follow",
                                      style: TextStyle(
                                        color: _isFollowing
                                            ? Colors.grey
                                            : Colors.blueAccent,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              timeago.format(pubDate),
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          CupertinoIcons.ellipsis,
                          color: textColor,
                          size: 20,
                        ),
                        onPressed: () =>
                            _showMoreOptions(isMine, postUid, description),
                      ),
                    ],
                  ),
                ),

                // పోస్ట్ కంటెంట్ (Media / Audio)
                GestureDetector(
                  onDoubleTap: _toggleLike,
                  child: Container(
                    width: double.infinity,
                    // 🌟 THE BIG FIX: ఇమేజ్ సైజు 65% (0.65) నుండి 50% (0.50) కి తగ్గించాను. దీనివల్ల Overflow ఎర్రర్ రాదు!
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.50,
                    ),
                    color: isDark ? Colors.black : Colors.grey.shade100,
                    child: _isAudio
                        ? Container(
                            height: 200,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF0F2027), Color(0xFF203A43)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircleAvatar(
                                  radius: 40,
                                  backgroundColor: Colors.white24,
                                  child: CircleAvatar(
                                    radius: 35,
                                    backgroundImage: CachedNetworkImageProvider(
                                      profilePic.isNotEmpty
                                          ? profilePic
                                          : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                GestureDetector(
                                  onTap: () async {
                                    if (_isPlaying) {
                                      await _audioPlayer.pause();
                                    } else {
                                      await _audioPlayer.play(
                                        UrlSource(postUrl),
                                      );
                                    }
                                    setState(() => _isPlaying = !_isPlaying);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _isPlaying
                                              ? CupertinoIcons.pause_fill
                                              : CupertinoIcons.play_arrow_solid,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          "Audio Post 🎙️",
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              PageView.builder(
                                itemCount: postUrls.length,
                                onPageChanged: (index) =>
                                    setState(() => _currentImageIndex = index),
                                itemBuilder: (context, index) {
                                  return InteractiveViewer(
                                    child: postUrls[index].isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: postUrls[index],
                                            fit: BoxFit.contain,
                                            width: double.infinity,
                                            placeholder: (context, url) =>
                                                const Center(
                                                  child:
                                                      CupertinoActivityIndicator(),
                                                ),
                                            errorWidget:
                                                (context, url, error) =>
                                                    const Icon(
                                                      CupertinoIcons.photo,
                                                      color: Colors.grey,
                                                      size: 50,
                                                    ),
                                          )
                                        : const Icon(
                                            CupertinoIcons.photo,
                                            color: Colors.grey,
                                            size: 50,
                                          ),
                                  );
                                },
                              ),
                              if (_showHeartAnimation)
                                AnimatedScale(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.elasticOut,
                                  scale: _showHeartAnimation ? 1.3 : 0.0,
                                  child: const Icon(
                                    CupertinoIcons.heart_fill,
                                    color: Colors.white,
                                    size: 100,
                                  ),
                                ),
                              if (postUrls.length > 1)
                                Positioned(
                                  bottom: 15,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List.generate(
                                        postUrls.length,
                                        (index) => AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          width: _currentImageIndex == index
                                              ? 6
                                              : 4,
                                          height: _currentImageIndex == index
                                              ? 6
                                              : 4,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _currentImageIndex == index
                                                ? Colors.white
                                                : Colors.white54,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),

                // యాక్షన్స్ మరియు క్యాప్షన్
                Padding(
                  // 🌟 THE FIX: ఇక్కడ కూడా Padding ని 6.0 నుండి 4.0 కి తగ్గించాను
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.0,
                    vertical: 4.0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _isLiked
                              ? CupertinoIcons.heart_fill
                              : CupertinoIcons.heart,
                          color: _isLiked ? const Color(0xFFE1306C) : textColor,
                          size: 28,
                        ),
                        onPressed: _toggleLike,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              CupertinoIcons.chat_bubble,
                              color: textColor,
                              size: 27,
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    CommentsScreen(postId: widget.postId),
                              ),
                            ),
                          ),
                          if (_commentCount > 0)
                            Text(
                              '$_commentCount',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: textColor,
                              ),
                            ),
                        ],
                      ),
                      IconButton(
                        icon: Icon(
                          CupertinoIcons.paperplane,
                          color: textColor,
                          size: 27,
                        ),
                        onPressed: () => showModalBottomSheet(
                          context: context,
                          backgroundColor: Colors.transparent,
                          isScrollControlled: true,
                          builder: (context) => UniversalShareSheet(
                            postId: widget.postId,
                            postType: _isAudio ? 'audio' : 'post',
                            mediaUrl: postUrl,
                            title: description,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.gift,
                          color: Colors.purpleAccent,
                          size: 27,
                        ),
                        onPressed: () =>
                            _showTippingSheet(context, postUid, username),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          _isSaved
                              ? CupertinoIcons.bookmark_solid
                              : CupertinoIcons.bookmark,
                          color: textColor,
                          size: 26,
                        ),
                        onPressed: _toggleSave,
                      ),
                    ],
                  ),
                ),

                Padding(
                  // 🌟 THE FIX: ఇక్కడ Bottom padding ని 16.0 నుండి 10.0 కి తగ్గించాను
                  padding: const EdgeInsets.only(
                    left: 16.0,
                    right: 16.0,
                    bottom: 10.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_likeCount > 0)
                        Text(
                          '$_likeCount likes',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: textColor,
                          ),
                        ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => setState(
                            () => _isCaptionExpanded = !_isCaptionExpanded,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RichText(
                                maxLines: _isCaptionExpanded ? null : 2,
                                overflow: _isCaptionExpanded
                                    ? TextOverflow.visible
                                    : TextOverflow.ellipsis,
                                text: TextSpan(
                                  style: GoogleFonts.inter(
                                    color: textColor,
                                    fontSize: 13.5,
                                    height: 1.3,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '$username ',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    ..._buildCaptionSpans(
                                      description,
                                      textColor,
                                    ),
                                  ],
                                ),
                              ),
                              if (!_isCaptionExpanded &&
                                  description.length > 50)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    "more",
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
