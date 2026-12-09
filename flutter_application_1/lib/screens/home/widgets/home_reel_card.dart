// lib/screens/home/widgets/home_reel_card.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_video_player_plus/cached_video_player_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/firestore_methods.dart';
import '../../../services/coin_economy_service.dart';
import '../comments_screen.dart';
import '../../../widgets/universal_share_sheet.dart';
import '../hashtag_feed_screen.dart';
import '../../profile/profile_screen.dart';

class HomeReelCard extends StatefulWidget {
  final Map<String, dynamic> reelData;
  final String reelId;
  final bool isActive;

  const HomeReelCard({
    super.key,
    required this.reelData,
    required this.reelId,
    this.isActive = false,
  });

  @override
  State<HomeReelCard> createState() => _HomeReelCardState();
}

class _HomeReelCardState extends State<HomeReelCard>
    with WidgetsBindingObserver {
  static final Set<String> _globalHiddenReels = {};
  static final Set<String> _globalBlockedUsers = {};

  CachedVideoPlayerPlus? _videoPlayer;
  bool _isInitialized = false;
  bool _wasPlayingBeforePause = false;

  static final ValueNotifier<bool> _globalMuteNotifier = ValueNotifier<bool>(
    false,
  );

  bool _showHeartAnimation = false;
  bool _isCaptionExpanded = false;
  bool _isPausedByTap = false;

  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool _isLiked = false;
  int _likeCount = 0;
  bool _isSaved = false;
  bool _isFollowing = false;
  int _commentCount = 0;

  late final Key _visibilityKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _visibilityKey = Key('reel_${widget.reelId}_$hashCode');

    _isLiked = (widget.reelData['likes'] ?? []).contains(currentUid);
    _likeCount = (widget.reelData['likes'] ?? []).length;
    _isSaved = (widget.reelData['savedBy'] ?? widget.reelData['saved'] ?? [])
        .contains(currentUid);

    _fetchCommentCount();
    _checkIfFollowing();
    _initializeVideo();
    _globalMuteNotifier.addListener(_onMuteChanged);
  }

  @override
  void didUpdateWidget(covariant HomeReelCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        if (_isInitialized &&
            _videoPlayer != null &&
            _videoPlayer!.controller.value.isInitialized &&
            !_isPausedByTap) {
          _videoPlayer!.controller.play();
        }
      } else {
        if (_isInitialized &&
            _videoPlayer != null &&
            _videoPlayer!.controller.value.isInitialized) {
          _videoPlayer!.controller.pause();
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_isInitialized &&
          _videoPlayer != null &&
          _videoPlayer!.controller.value.isInitialized) {
        _wasPlayingBeforePause = _videoPlayer!.controller.value.isPlaying;
        _videoPlayer!.controller.pause();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_wasPlayingBeforePause && widget.isActive && !_isPausedByTap) {
        _videoPlayer!.controller.play();
        _wasPlayingBeforePause = false;
      }
    }
  }

  void _onMuteChanged() {
    if (_isInitialized &&
        _videoPlayer != null &&
        _videoPlayer!.controller.value.isInitialized) {
      _videoPlayer!.controller.setVolume(_globalMuteNotifier.value ? 0.0 : 1.0);
    }
  }

  void _fetchCommentCount() async {
    try {
      var snap = await FirebaseFirestore.instance
          .collection('reels')
          .doc(widget.reelId)
          .collection('comments')
          .get();
      if (mounted) setState(() => _commentCount = snap.docs.length);
    } catch (e) {
      debugPrint("Error fetching comments: $e");
    }
  }

  void _checkIfFollowing() async {
    String postUid = widget.reelData['uid'] ?? widget.reelData['ownerId'] ?? '';
    if (postUid.isNotEmpty && postUid != currentUid) {
      try {
        var snap = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .get();
        List following = snap.data()?['following'] ?? [];
        if (mounted) setState(() => _isFollowing = following.contains(postUid));
      } catch (e) {
        debugPrint("Error checking follow status: $e");
      }
    }
  }

  void _toggleFollow() async {
    setState(() => _isFollowing = !_isFollowing);
    String targetUid =
        widget.reelData['uid'] ?? widget.reelData['ownerId'] ?? '';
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
      debugPrint("Error toggling follow: $e");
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
      }
    });
    FirestoreMethods().likeReel(
      widget.reelId,
      currentUid,
      widget.reelData['likes'] ?? [],
    );
  }

  void _toggleSave() {
    setState(() => _isSaved = !_isSaved);
    FirestoreMethods().saveReel(
      widget.reelId,
      currentUid,
      widget.reelData['savedBy'] ?? widget.reelData['saved'] ?? [],
    );
  }

  void _initializeVideo() {
    List mediaList = widget.reelData['postData'] ?? [];
    String videoUrl = mediaList.isNotEmpty
        ? mediaList[0]
        : (widget.reelData['videoUrl'] ?? '');

    if (videoUrl.isNotEmpty) {
      _videoPlayer =
          CachedVideoPlayerPlus.networkUrl(
              Uri.parse(videoUrl),
              invalidateCacheIfOlderThan: const Duration(days: 7),
            )
            ..initialize()
                .then((_) {
                  if (mounted) {
                    setState(() => _isInitialized = true);
                    _videoPlayer?.controller.setLooping(true);
                    _videoPlayer?.controller.setVolume(
                      _globalMuteNotifier.value ? 0.0 : 1.0,
                    );
                    if (widget.isActive && !_isPausedByTap) {
                      _videoPlayer?.controller.play();
                    }
                  }
                })
                .catchError((e) {
                  debugPrint("Video init error: $e");
                });
    }
  }

  void _handleVideoTap() {
    if (_isInitialized &&
        _videoPlayer != null &&
        _videoPlayer!.controller.value.isInitialized) {
      setState(() {
        if (_videoPlayer!.controller.value.isPlaying) {
          _videoPlayer!.controller.pause();
          _isPausedByTap = true;
        } else {
          _videoPlayer!.controller.play();
          _isPausedByTap = false;
        }
      });
    }
  }

  void _navigateToScreenAndPause(Widget screen) {
    if (_isInitialized && _videoPlayer != null) {
      _videoPlayer!.controller.pause();
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => screen)).then((
      _,
    ) {
      if (mounted && widget.isActive && !_isPausedByTap && _isInitialized) {
        _videoPlayer?.controller.play();
      }
    });
  }

  void _openBottomSheetAndPause(Widget sheet) {
    if (_isInitialized && _videoPlayer != null) {
      _videoPlayer!.controller.pause();
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent, // Background controlled by child now
      builder: (context) => sheet,
    ).then((_) {
      if (mounted && widget.isActive && !_isPausedByTap && _isInitialized) {
        _videoPlayer?.controller.play();
      }
    });
  }

  void _showTippingSheet(
    BuildContext context,
    String creatorUid,
    String creatorName,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    TextEditingController customAmountController = TextEditingController();
    bool isSending = false;
    String currentUserName =
        FirebaseAuth.instance.currentUser?.displayName ?? 'A Fan';

    _openBottomSheetAndPause(
      StatefulBuilder(
        builder: (sheetCtx, setModalState) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(25),
              ),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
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
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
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
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: "Custom Coin Amount",
                    labelStyle: const TextStyle(color: Colors.grey),
                    prefixIcon: const Icon(
                      Icons.monetization_on,
                      color: Colors.amber,
                    ),
                    filled: true,
                    fillColor: isDark ? Colors.grey.shade800 : Colors.white,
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

                            final messenger = ScaffoldMessenger.of(context);
                            final navigator = Navigator.of(sheetCtx);

                            bool success = await CoinEconomyService.sendGift(
                              senderUid: currentUid,
                              receiverUid: creatorUid,
                              amount: amount,
                              senderName: currentUserName,
                              receiverName: creatorName,
                            );

                            if (!sheetCtx.mounted) return;
                            setModalState(() => isSending = false);

                            if (success) {
                              navigator.pop();
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text("Gift Sent! 🎁"),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              messenger.showSnackBar(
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
    _navigateToScreenAndPause(HashtagFeedScreen(hashtag: hashtag));
  }

  List<TextSpan> _buildCaptionSpans(String caption) {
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
              fontSize: 13.5,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => _openHashtagExplorer(word),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: '$word ',
            style: const TextStyle(color: Colors.white, fontSize: 13.5),
          ),
        );
      }
    }
    return spans;
  }

  void _showEditCaptionDialog(String currentCaption) {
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
          "Edit Caption",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        content: TextField(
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

              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(ctx);

              navigator.pop();
              try {
                await FirebaseFirestore.instance
                    .collection('reels')
                    .doc(widget.reelId)
                    .update({'caption': newCaption, 'description': newCaption});
                await FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.reelId)
                    .update({'caption': newCaption, 'description': newCaption});
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text("Caption updated successfully! ✅"),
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

  // 🌟 FIX: Added Background Color Container for Report Sheet
  void _showReportReasonsSheet(String targetReelId, String reelOwnerUid) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    List<String> reportReasons = [
      "Spam or Scam 🛑",
      "Nudity or Sexual Content 🔞",
      "Hate Speech or Abusive Language ⚠️",
      "Violence or Harmful Behavior ⚔️",
      "False Information ❌",
      "Other reasons",
    ];

    _openBottomSheetAndPause(
      Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Padding(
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
                  "Report Reel 🚨",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  "Why are you reporting this reel?",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 15),

                SizedBox(
                  height: 250,
                  child: ListView.builder(
                    itemCount: reportReasons.length,
                    itemBuilder: (listCtx, index) {
                      return ListTile(
                        title: Text(
                          reportReasons[index],
                          style: TextStyle(color: textColor, fontSize: 14),
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: Colors.grey,
                        ),
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final navigator = Navigator.of(listCtx);

                          navigator.pop();
                          setState(() => _globalHiddenReels.add(targetReelId));

                          await FirebaseFirestore.instance
                              .collection('reports')
                              .add({
                                'postId': targetReelId,
                                'type': 'reel',
                                'reason': reportReasons[index],
                                'reportedUserUid': reelOwnerUid,
                                'reportedByUid': currentUid,
                                'timestamp': FieldValue.serverTimestamp(),
                                'status': 'pending',
                              });

                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Report submitted! Reel hidden from your feed. 🛡️",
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
        ),
      ),
    );
  }

  Future<void> _blockUser(String targetUserUid) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      setState(() => _globalBlockedUsers.add(targetUserUid));
      await FirebaseFirestore.instance.collection('users').doc(currentUid).set({
        'blockedUsers': FieldValue.arrayUnion([targetUserUid]),
      }, SetOptions(merge: true));

      messenger.showSnackBar(
        const SnackBar(
          content: Text("User blocked. You won't see their reels anymore. 🚫"),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (e) {
      debugPrint("Error blocking user: $e");
    }
  }

  // 🌟 FIX: Added Background Color Container for More Options Sheet
  void _showMoreOptions(
    bool isMine,
    String shareVideoUrl,
    String caption,
    String reelOwnerUid,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;

    _openBottomSheetAndPause(
      Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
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
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildLargeOptionBtn(
                      icon: _isSaved
                          ? CupertinoIcons.bookmark_fill
                          : CupertinoIcons.bookmark,
                      label: _isSaved ? "Saved" : "Save",
                      isDark: isDark,
                      onTap: () {
                        Navigator.pop(context);
                        _toggleSave();
                      },
                    ),
                    _buildLargeOptionBtn(
                      icon: CupertinoIcons.arrow_turn_up_right,
                      label: "Share",
                      isDark: isDark,
                      onTap: () {
                        Navigator.pop(context);
                        _openBottomSheetAndPause(
                          UniversalShareSheet(
                            postId: widget.reelId,
                            postType: 'reel',
                            mediaUrl: shareVideoUrl,
                            title: caption,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(
                  color: Colors.grey.withValues(alpha: 0.2),
                  thickness: 1,
                ),
                const SizedBox(height: 8),

                if (isMine) ...[
                  ListTile(
                    leading: Icon(
                      CupertinoIcons.pencil,
                      size: 24,
                      color: textColor,
                    ),
                    title: Text(
                      'Edit Caption',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showEditCaptionDialog(caption);
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      CupertinoIcons.delete,
                      color: Colors.redAccent,
                      size: 24,
                    ),
                    title: const Text(
                      'Delete Reel',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.redAccent,
                        fontSize: 15,
                      ),
                    ),
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      setState(() => _globalHiddenReels.add(widget.reelId));
                      await FirestoreMethods().deleteReel(widget.reelId);
                    },
                  ),
                ] else ...[
                  ListTile(
                    leading: const Icon(
                      CupertinoIcons.flag,
                      color: Colors.orangeAccent,
                      size: 24,
                    ),
                    title: Text(
                      'Report Reel',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showReportReasonsSheet(widget.reelId, reelOwnerUid);
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      CupertinoIcons.eye_slash,
                      color: Colors.blueAccent,
                      size: 24,
                    ),
                    title: Text(
                      'Block This Reel (Hide)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(context);

                      navigator.pop();
                      setState(() => _globalHiddenReels.add(widget.reelId));
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text("Reel hidden from your feed. 👁️‍🗨️"),
                        ),
                      );

                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(currentUid)
                          .set({
                            'hiddenReels': FieldValue.arrayUnion([
                              widget.reelId,
                            ]),
                          }, SetOptions(merge: true));
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      CupertinoIcons.person_crop_circle_badge_xmark,
                      color: Colors.redAccent,
                      size: 24,
                    ),
                    title: const Text(
                      'Block User',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.redAccent,
                        fontSize: 15,
                      ),
                    ),
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      await _blockUser(reelOwnerUid);
                    },
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLargeOptionBtn({
    required IconData icon,
    required String label,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              size: 32,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _globalMuteNotifier.removeListener(_onMuteChanged);
    if (_videoPlayer != null) {
      if (_isInitialized && _videoPlayer!.controller.value.isInitialized) {
        _videoPlayer!.controller.pause();
      }
      _videoPlayer!.dispose();
      _videoPlayer = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String reelUid = widget.reelData['ownerId'] ?? widget.reelData['uid'] ?? '';

    if (_globalHiddenReels.contains(widget.reelId) ||
        _globalBlockedUsers.contains(reelUid)) {
      return const SizedBox.shrink();
    }

    String caption =
        widget.reelData['caption'] ?? widget.reelData['description'] ?? '';
    bool isMine = currentUid == reelUid;

    List mediaListBuild = widget.reelData['postData'] ?? [];
    String shareVideoUrl = mediaListBuild.isNotEmpty
        ? mediaListBuild[0]
        : (widget.reelData['videoUrl'] ?? '');

    return VisibilityDetector(
      key: _visibilityKey,
      onVisibilityChanged: (info) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          try {
            if (_isInitialized &&
                _videoPlayer != null &&
                _videoPlayer!.controller.value.isInitialized) {
              if (info.visibleFraction > 0.6) {
                if (widget.isActive &&
                    !_videoPlayer!.controller.value.isPlaying &&
                    !_isPausedByTap) {
                  _videoPlayer!.controller.play();
                }
              } else {
                if (_videoPlayer!.controller.value.isPlaying) {
                  _videoPlayer!.controller.pause();
                }
              }
            }
          } catch (e) {
            debugPrint("Visibility detector error: $e");
          }
        });
      },
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: _handleVideoTap,
              onDoubleTap: _toggleLike,
              child: SizedBox.expand(
                child:
                    _isInitialized &&
                        _videoPlayer != null &&
                        _videoPlayer!.controller.value.isInitialized
                    ? Center(
                        child: AspectRatio(
                          aspectRatio:
                              _videoPlayer!.controller.value.aspectRatio,
                          child: VideoPlayer(_videoPlayer!.controller),
                        ),
                      )
                    : const Center(
                        child: CupertinoActivityIndicator(color: Colors.white),
                      ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 350,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.8),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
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
            if (_isPausedByTap)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.play_fill,
                  color: Colors.white,
                  size: 45,
                ),
              ),

            // ACTION BUTTONS COLUMN
            Positioned(
              right: 12,
              bottom: 120,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: _globalMuteNotifier,
                    builder: (context, isMuted, child) {
                      return IconButton(
                        icon: Icon(
                          isMuted
                              ? CupertinoIcons.volume_mute
                              : CupertinoIcons.volume_up,
                          color: Colors.white,
                          size: 30,
                        ),
                        onPressed: () => _globalMuteNotifier.value = !isMuted,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    icon: Icon(
                      _isLiked
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.heart,
                      color: _isLiked ? const Color(0xFFE1306C) : Colors.white,
                      size: 32,
                    ),
                    onPressed: _toggleLike,
                  ),
                  Text(
                    '$_likeCount',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.chat_bubble,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => _navigateToScreenAndPause(
                      CommentsScreen(postId: widget.reelId),
                    ),
                  ),
                  Text(
                    '$_commentCount',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.paperplane,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => _openBottomSheetAndPause(
                      UniversalShareSheet(
                        postId: widget.reelId,
                        postType: 'reel',
                        mediaUrl: shareVideoUrl,
                        title: caption,
                      ),
                    ),
                  ),
                  Text(
                    'Share',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.gift,
                      color: Colors.purpleAccent,
                      size: 30,
                    ),
                    onPressed: () {
                      String rName = widget.reelData['username'] ?? 'Creator';
                      _showTippingSheet(context, reelUid, rName);
                    },
                  ),
                  Text(
                    'Gift',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.ellipsis,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => _showMoreOptions(
                      isMine,
                      shareVideoUrl,
                      caption,
                      reelUid,
                    ),
                  ),
                ],
              ),
            ),

            Positioned(
              left: 16,
              bottom: 120,
              right: 76,
              child: StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(reelUid)
                    .snapshots(),
                builder: (context, userSnap) {
                  String rProfilePic = widget.reelData['profilePic'] ?? '';
                  String username = widget.reelData['username'] ?? 'User';
                  bool isVerified = false;

                  if (userSnap.hasData && userSnap.data!.exists) {
                    var uData = userSnap.data!.data() as Map<String, dynamic>;
                    rProfilePic = uData['profilePic'] ?? rProfilePic;
                    username = uData['username'] ?? username;
                    isVerified =
                        uData['isVerified'] == true; // 🌟 బ్లూ టిక్ చెక్
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _navigateToScreenAndPause(
                              ProfileScreen(userId: reelUid),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white30,
                                  width: 1.5,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 18,
                                backgroundColor: Colors.grey.shade800,
                                backgroundImage: CachedNetworkImageProvider(
                                  rProfilePic.isNotEmpty
                                      ? rProfilePic
                                      : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: GestureDetector(
                              onTap: () => _navigateToScreenAndPause(
                                ProfileScreen(userId: reelUid),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      username,
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontSize: 15,
                                        letterSpacing: -0.2,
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
                          const SizedBox(width: 12),
                          if (!isMine)
                            GestureDetector(
                              onTap: _toggleFollow,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  color: _isFollowing
                                      ? Colors.white.withValues(alpha: 0.2)
                                      : Colors.transparent,
                                ),
                                child: Text(
                                  _isFollowing ? 'Following' : 'Follow',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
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
                                children: _buildCaptionSpans(caption),
                              ),
                            ),
                            if (!_isCaptionExpanded && caption.length > 60)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  "more",
                                  style: GoogleFonts.inter(
                                    color: Colors.grey.shade400,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            CupertinoIcons.music_note,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "${widget.reelData['username'] ?? 'User'} • Original Audio",
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
