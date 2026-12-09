// lib/widgets/post_card.dart

import 'dart:ui'; // 🌟 NEW: Glassmorphism Blur
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 NEW: iOS Styles & Icons
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:share_plus/share_plus.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 NEW: Premium Fonts

import '../models/post_model.dart';
import '../services/firestore_methods.dart';
import '../screens/home/comments_screen.dart';
import '../screens/home/hashtag_feed_screen.dart';
import 'share_media_sheet.dart';

class PostCard extends StatefulWidget {
  final PostModel post;
  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool isFollowing = false;

  @override
  void initState() {
    super.initState();
    _checkIfFollowing();
  }

  void _checkIfFollowing() async {
    DocumentSnapshot snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    if (snap.exists && snap.data() != null) {
      List following = (snap.data() as Map<String, dynamic>)['following'] ?? [];
      if (mounted) {
        setState(() {
          isFollowing = following.contains(widget.post.uid);
        });
      }
    }
  }

  // 📝 Hashtags Spans
  List<TextSpan> _buildCaptionSpans(
    String description,
    BuildContext context,
    Color defaultTextColor,
  ) {
    List<TextSpan> spans = [];
    RegExp exp = RegExp(r"(\#\w+)|([^\#]+)");
    Iterable<RegExpMatch> matches = exp.allMatches(description);

    for (var match in matches) {
      String matchText = match.group(0)!;
      if (matchText.startsWith('#')) {
        spans.add(
          TextSpan(
            text: matchText,
            style: GoogleFonts.inter(
              color: Colors.blueAccent,
              fontWeight: FontWeight.bold,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HashtagFeedScreen(hashtag: matchText),
                  ),
                );
              },
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: matchText,
            style: GoogleFonts.inter(color: defaultTextColor),
          ),
        );
      }
    }
    return spans;
  }

  // 🌟 THE FIX: iOS Style Options Action Sheet
  // 🌟 THE FIX: iOS Style Options Action Sheet (ShareParams Error Fixed)
  void _showOptionsDialog(BuildContext context, String currentUid) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(
          "Post Options",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              // 🌟 THE FIX: ShareParams మళ్ళీ యాడ్ చేశాను
              SharePlus.instance.share(
                ShareParams(
                  text:
                      "Check out this post by @${widget.post.username} on MyBanjara: \n${widget.post.postUrl}",
                ),
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.share, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Text(
                  'Share Link',
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
          if (widget.post.uid == currentUid)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.pop(ctx);
                String res = await FirestoreMethods().deletePost(
                  widget.post.postId,
                );
                if (!context.mounted) return;
                if (res == "success") {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Post deleted successfully! 🗑️"),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.trash,
                    color: CupertinoColors.destructiveRed,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Delete Post',
                    style: GoogleFonts.inter(
                      color: CupertinoColors.destructiveRed,
                    ),
                  ),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            "Cancel",
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;
    bool isMe = currentUid == widget.post.uid;
    bool isLiked = widget.post.likes.contains(currentUid);

    final bool isAudio =
        widget.post.postUrl.contains('post_audios') ||
        widget.post.postUrl.contains('.m4a') ||
        widget.post.postUrl.contains('.mp3');

    // 🌟 THE FIX: Instagram Style Edge-to-Edge Design
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.withValues(alpha: 0.15),
            width: 0.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 👤 HEADER SECTION
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 8.0,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: isDark
                      ? Colors.grey.shade900
                      : Colors.grey.shade200,
                  backgroundImage: CachedNetworkImageProvider(
                    widget.post.profilePic.isNotEmpty
                        ? widget.post.profilePic
                        : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.post.username,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!isMe) ...[
                            const SizedBox(width: 6),
                            const Text(
                              "•",
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () async {
                                await FirestoreMethods().followUser(
                                  currentUid,
                                  widget.post.uid,
                                );
                                setState(() => isFollowing = !isFollowing);
                              },
                              child: Text(
                                isFollowing ? "Following" : "Follow",
                                style: GoogleFonts.inter(
                                  color: isFollowing
                                      ? Colors.grey
                                      : Colors.blueAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        timeago.format(widget.post.datePublished),
                        style: GoogleFonts.inter(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    CupertinoIcons.ellipsis_vertical,
                    color: textColor,
                    size: 20,
                  ),
                  onPressed: () => _showOptionsDialog(context, currentUid),
                ),
              ],
            ),
          ),

          // 📸 IMAGE / MEDIA SECTION (Edge-to-Edge)
          GestureDetector(
            onDoubleTap: () => FirestoreMethods().likePost(
              widget.post.postId,
              currentUid,
              widget.post.likes,
            ),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.width * 1.25,
              ), // 🌟 Insta aspect ratio
              color: isDark ? const Color(0xFF1C1C1E) : Colors.grey.shade100,
              child: isAudio
                  ? AudioFeedPlayer(audioUrl: widget.post.postUrl)
                  : (widget.post.postUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: widget.post.postUrl,
                            fit: BoxFit.cover, // 🌟 Edge-to-Edge Cover
                            width: double.infinity,
                            placeholder: (context, url) => Center(
                              child: CupertinoActivityIndicator(
                                radius: 14,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          )
                        : const SizedBox.shrink()),
            ),
          ),

          // ❤️ ICONS SECTION (iOS Style)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    isLiked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                    color: isLiked ? CupertinoColors.destructiveRed : textColor,
                    size: 28,
                  ),
                  onPressed: () => FirestoreMethods().likePost(
                    widget.post.postId,
                    currentUid,
                    widget.post.likes,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    CupertinoIcons.chat_bubble,
                    color: textColor,
                    size: 26,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          CommentsScreen(postId: widget.post.postId),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    CupertinoIcons.paperplane,
                    color: textColor,
                    size: 26,
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                        ),
                      ),
                      builder: (context) => ShareMediaSheet(
                        mediaId: widget.post.postId,
                        mediaUrl: widget.post.postUrl,
                        isReel: false,
                      ),
                    );
                  },
                ),
                const Spacer(),
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('posts')
                      .doc(widget.post.postId)
                      .snapshots(),
                  builder: (context, snapshot) {
                    List savedBy = [];
                    if (snapshot.hasData && snapshot.data!.exists) {
                      Map<String, dynamic>? postData =
                          snapshot.data!.data() as Map<String, dynamic>?;
                      if (postData != null && postData['savedBy'] != null)
                        savedBy = postData['savedBy'];
                    }
                    bool isSaved = savedBy.contains(currentUid);

                    return IconButton(
                      icon: Icon(
                        isSaved
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                        color: textColor,
                        size: 26,
                      ),
                      onPressed: () => FirestoreMethods().savePost(
                        widget.post.postId,
                        currentUid,
                        savedBy,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // 📝 DESCRIPTION & LIKES COUNT
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.post.likes.isNotEmpty)
                  Text(
                    '${widget.post.likes.length} likes',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: textColor,
                    ),
                  ),

                if (widget.post.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.inter(
                        color: textColor,
                        fontSize: 13.5,
                      ),
                      children: [
                        TextSpan(
                          text: '${widget.post.username} ',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        ..._buildCaptionSpans(
                          widget.post.description,
                          context,
                          textColor,
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          CommentsScreen(postId: widget.post.postId),
                    ),
                  ),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('posts')
                        .doc(widget.post.postId)
                        .collection('comments')
                        .snapshots(),
                    builder: (context, commentSnap) {
                      int count = commentSnap.hasData
                          ? commentSnap.data!.docs.length
                          : 0;
                      if (count == 0) return const SizedBox.shrink();
                      return Text(
                        'View all $count comments',
                        style: GoogleFonts.inter(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// 🎙️ Premium Audio Player (Apple Music Style)
class AudioFeedPlayer extends StatefulWidget {
  final String audioUrl;
  const AudioFeedPlayer({super.key, required this.audioUrl});

  @override
  State<AudioFeedPlayer> createState() => _AudioFeedPlayerState();
}

class _AudioFeedPlayerState extends State<AudioFeedPlayer> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (mounted) setState(() => _duration = newDuration);
    });
    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (mounted) setState(() => _position = newPosition);
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [Colors.purple.shade900, Colors.blue.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white.withValues(alpha: 0.1),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.waveform,
                  color: Colors.white,
                  size: 40,
                ),
                const SizedBox(height: 15),
                Text(
                  "Voice Note",
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (_isPlaying)
                          _audioPlayer.pause();
                        else
                          _audioPlayer.play(UrlSource(widget.audioUrl));
                      },
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white,
                        child: Icon(
                          _isPlaying
                              ? CupertinoIcons.pause_fill
                              : CupertinoIcons.play_fill,
                          color: Colors.blue.shade900,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12,
                              ),
                              trackHeight: 4,
                            ),
                            child: Slider(
                              min: 0,
                              max: _duration.inSeconds.toDouble() > 0
                                  ? _duration.inSeconds.toDouble()
                                  : 1,
                              value: _position.inSeconds.toDouble().clamp(
                                0,
                                _duration.inSeconds.toDouble() > 0
                                    ? _duration.inSeconds.toDouble()
                                    : 1,
                              ),
                              activeColor: Colors.white,
                              inactiveColor: Colors.white38,
                              onChanged: (val) => _audioPlayer.seek(
                                Duration(seconds: val.toInt()),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(_position),
                                  style: GoogleFonts.inter(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  _formatDuration(_duration),
                                  style: GoogleFonts.inter(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
