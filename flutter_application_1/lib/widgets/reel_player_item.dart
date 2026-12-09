// lib/widgets/reel_player_item.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 iOS Icons
import 'package:firebase_auth/firebase_auth.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_video_player_plus/cached_video_player_plus.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 Premium Fonts
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart'; // 🌟 Share కోసం

import '../models/reel_model.dart';
import '../services/firestore_methods.dart';
import '../screens/home/comments_screen.dart';

class ReelPlayerItem extends StatefulWidget {
  final ReelModel reel;
  const ReelPlayerItem({super.key, required this.reel});

  @override
  State<ReelPlayerItem> createState() => _ReelPlayerItemState();
}

class _ReelPlayerItemState extends State<ReelPlayerItem> {
  late CachedVideoPlayerPlus _videoPlayer;
  bool _isPlaying = true;
  bool _isInitialized = false;
  bool _isCaptionExpanded = false; // 🌟 క్యాప్షన్ More/Less కోసం

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  void _initializeVideo() {
    _videoPlayer =
        CachedVideoPlayerPlus.networkUrl(Uri.parse(widget.reel.videoUrl))
          ..initialize()
              .then((_) {
                if (mounted) {
                  setState(() {
                    _isInitialized = true;
                  });
                  _videoPlayer.controller.play();
                  _videoPlayer.controller.setLooping(true);
                }
              })
              .catchError((error) {
                debugPrint(
                  "🚨 Video Format Unsupported/Error in ReelPlayer: $error",
                );
              });
  }

  @override
  void dispose() {
    _videoPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final String currentUid = FirebaseAuth.instance.currentUser!.uid;
    final bool isLiked = widget.reel.likes.contains(currentUid);
    final bool isMe = currentUid == widget.reel.uid;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () {
          if (_videoPlayer.controller.value.isPlaying) {
            _videoPlayer.controller.pause();
            setState(() => _isPlaying = false);
          } else {
            _videoPlayer.controller.play();
            setState(() => _isPlaying = true);
          }
        },
        onDoubleTap: () => FirestoreMethods().likeReel(
          widget.reel.reelId,
          currentUid,
          widget.reel.likes,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 🌟 1. Fullscreen Immersive Video Player
            _isInitialized
                ? SizedBox(
                    width: size.width,
                    height: size.height,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _videoPlayer.controller.value.size.width,
                        height: _videoPlayer.controller.value.size.height,
                        child: VideoPlayer(_videoPlayer.controller),
                      ),
                    ),
                  )
                : const Center(
                    child: CupertinoActivityIndicator(
                      color: Colors.white,
                      radius: 14,
                    ),
                  ),

            // 🌟 Dark Gradient Overlay (క్యాప్షన్ క్లియర్ గా కనపడటానికి)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 250,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.8),
                        Colors.black.withValues(alpha: 0.4),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            if (!_isPlaying && _isInitialized)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.play_fill,
                  size: 44,
                  color: Colors.white,
                ),
              ),

            // 👉 2. RIGHT SIDE ACTION BUTTONS (Instagram Style)
            Positioned(
              bottom: 20, // నావిగేషన్ బార్ కి తగలకుండా
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ❤️ Like Button
                  IconButton(
                    icon: Icon(
                      isLiked
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.heart,
                      size: 32,
                      color: isLiked ? const Color(0xFFE1306C) : Colors.white,
                    ),
                    onPressed: () => FirestoreMethods().likeReel(
                      widget.reel.reelId,
                      currentUid,
                      widget.reel.likes,
                    ),
                  ),
                  Text(
                    '${widget.reel.likes.length}',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 💬 Comment Button
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.chat_bubble,
                      size: 30,
                      color: Colors.white,
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            CommentsScreen(postId: widget.reel.reelId),
                      ),
                    ),
                  ),
                  Text(
                    'Reply',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ✈️ Share Button (🌟 THE BUG IS FIXED HERE)
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.paperplane,
                      size: 30,
                      color: Colors.white,
                    ),
                    onPressed: () {
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              "Watch this awesome reel by @${widget.reel.username} on MyBanjara: \n${widget.reel.videoUrl}",
                        ),
                      );
                    },
                  ),
                  Text(
                    'Share',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ⚙️ Options Button
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.ellipsis_vertical,
                      size: 24,
                      color: Colors.white,
                    ),
                    onPressed: () {
                      // Options Dialog (e.g., Report, Save, etc.)
                    },
                  ),
                  const SizedBox(height: 10),

                  // 🎵 Audio Record Box
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 2),
                      borderRadius: BorderRadius.circular(8),
                      image: const DecorationImage(
                        image: CachedNetworkImageProvider(
                          'https://cdn-icons-png.flaticon.com/512/3844/3844616.png',
                        ), // Music placeholder
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 👉 3. BOTTOM LEFT USER DETAILS & CAPTION
            Positioned(
              bottom: 30,
              left: 16,
              right: 80,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      // 🌟 Dynamic Profile Picture
                      Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white30, width: 1.5),
                        ),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.grey.shade800,
                          backgroundImage: CachedNetworkImageProvider(
                            (widget.reel as dynamic).profilePic?.isNotEmpty ==
                                    true
                                ? (widget.reel as dynamic).profilePic
                                : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          widget.reel.username,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!isMe) ...[
                        const SizedBox(width: 10),
                        // 🌟 Follow Button
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "Follow",
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 🌟 Expandable Caption
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isCaptionExpanded = !_isCaptionExpanded;
                      });
                    },
                    child: Text(
                      widget.reel.caption,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.3,
                      ),
                      maxLines: _isCaptionExpanded ? null : 2,
                      overflow: _isCaptionExpanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                    ),
                  ),

                  const SizedBox(height: 10),
                  // 🎵 Original Audio Text
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.music_note,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "${widget.reel.username} • Original Audio",
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
