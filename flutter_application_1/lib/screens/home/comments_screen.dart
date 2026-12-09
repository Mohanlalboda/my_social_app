// lib/screens/home/comments_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';

import '../../services/ai_moderation_service.dart';
import '../../services/firestore_methods.dart';

class CommentsScreen extends StatefulWidget {
  final String postId;
  const CommentsScreen({super.key, required this.postId});

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final TextEditingController _commentController = TextEditingController();
  final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? "";
  bool _isPosting = false;
  String? _collectionPath;

  @override
  void initState() {
    super.initState();
    _findCollectionPath();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _findCollectionPath() async {
    try {
      var postDoc = await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .get();
      if (postDoc.exists) {
        if (mounted) setState(() => _collectionPath = 'posts');
        return;
      }
      var reelDoc = await FirebaseFirestore.instance
          .collection('reels')
          .doc(widget.postId)
          .get();
      if (reelDoc.exists) {
        if (mounted) setState(() => _collectionPath = 'reels');
        return;
      }
      var audioDoc = await FirebaseFirestore.instance
          .collection('audios')
          .doc(widget.postId)
          .get();
      if (audioDoc.exists) {
        if (mounted) setState(() => _collectionPath = 'audios');
      }
    } catch (e) {
      debugPrint("Error finding path: $e");
    }
  }

  // 🌟 AI సెన్సార్‌షిప్, వెరిఫైడ్ బ్యాడ్జ్ మరియు నోటిఫికేషన్ ట్రిగ్గర్‌తో కూడిన కామెంట్ లాజిక్
  Future<void> _postComment() async {
    String rawText = _commentController.text.trim();
    if (rawText.isEmpty || _collectionPath == null || _currentUid.isEmpty)
      return;

    setState(() => _isPosting = true);

    final messenger = ScaffoldMessenger.of(context);
    final currentFocus = FocusScope.of(context);

    try {
      String safeComment = AiModerationService.censorText(rawText);
      bool isToxic = AiModerationService.isContentToxic(safeComment);

      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .get();

      // 🌟 THE FIX: 'as Map<String, dynamic>?' అనేది unnecessary cast కాబట్టి తీసేశాం
      var userData = userDoc.data() ?? {};

      String commentId = const Uuid().v1();
      String userName = userData['username'] ?? 'Banjara User';
      String userPic = userData['profilePic'] ?? '';
      bool isVerified = userData['isVerified'] ?? false;

      if (isToxic) {
        try {
          await AiModerationService.autoReportContent(
            contentType: 'comment',
            contentId: widget.postId,
            text: rawText,
          );
        } catch (e) {
          debugPrint("Auto report failed safely: $e");
        }
      }

      // 1. కామెంట్ డాక్యుమెంట్ సేవ్ చేయడం
      await FirebaseFirestore.instance
          .collection(_collectionPath!)
          .doc(widget.postId)
          .collection('comments')
          .doc(commentId)
          .set({
            'profilePic': userPic,
            'name': userName,
            'isVerified': isVerified,
            'uid': _currentUid,
            'text': safeComment,
            'commentId': commentId,
            'datePublished': FieldValue.serverTimestamp(),
            'likes': [],
          });

      // 2. పోస్ట్ ఓనర్‌కు నోటిఫికేషన్ పంపడం
      var contentDoc = await FirebaseFirestore.instance
          .collection(_collectionPath!)
          .doc(widget.postId)
          .get();

      if (contentDoc.exists) {
        var contentData = contentDoc.data() ?? {};
        String ownerId = contentData['uid'] ?? contentData['ownerId'] ?? '';

        String postThumb =
            contentData['postUrl'] ??
            (contentData['postUrls'] != null &&
                    (contentData['postUrls'] as List).isNotEmpty
                ? contentData['postUrls'][0]
                : (contentData['thumbnailUrl'] ?? ''));

        String postType = _collectionPath == 'reels'
            ? 'reel'
            : (_collectionPath == 'audios' ? 'audio' : 'post');

        if (ownerId.isNotEmpty && ownerId != _currentUid) {
          await FirestoreMethods().sendNotification(
            receiverId: ownerId,
            senderId: _currentUid,
            senderName: userName,
            senderPic: userPic,
            type: _collectionPath == 'reels'
                ? 'reel_comment'
                : (_collectionPath == 'audios' ? 'audio_comment' : 'comment'),
            postId: widget.postId,
            postType: postType,
            postPic: postThumb,
            text: safeComment,
          );
        }
      }

      _commentController.clear();
      currentFocus.unfocus();
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to post comment: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _likeComment(String commentId, List likes) async {
    if (_collectionPath == null || _currentUid.isEmpty) return;

    try {
      if (likes.contains(_currentUid)) {
        await FirebaseFirestore.instance
            .collection(_collectionPath!)
            .doc(widget.postId)
            .collection('comments')
            .doc(commentId)
            .update({
              'likes': FieldValue.arrayRemove([_currentUid]),
            });
      } else {
        await FirebaseFirestore.instance
            .collection(_collectionPath!)
            .doc(widget.postId)
            .collection('comments')
            .doc(commentId)
            .update({
              'likes': FieldValue.arrayUnion([_currentUid]),
            });
      }
    } catch (e) {
      debugPrint("Error liking comment: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF000000) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          'Comments',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withValues(alpha: 0.1),
            height: 1.0,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _collectionPath == null
                ? const Center(child: CupertinoActivityIndicator())
                : StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection(_collectionPath!)
                        .doc(widget.postId)
                        .collection('comments')
                        .orderBy('datePublished', descending: false)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CupertinoActivityIndicator(),
                        );
                      }

                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.chat_bubble_text,
                                size: 50,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "No comments yet.",
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Start the conversation.",
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.only(top: 10, bottom: 20),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          var commentData =
                              snapshot.data!.docs[index].data()
                                  as Map<String, dynamic>;

                          String name = commentData['name'] ?? 'Banjara User';
                          bool isVerified = commentData['isVerified'] == true;
                          String profilePic = commentData['profilePic'] ?? '';
                          String text = commentData['text'] ?? '';
                          String commentId = commentData['commentId'] ?? '';
                          List likes = commentData['likes'] ?? [];
                          bool isLiked = likes.contains(_currentUid);

                          String timeAgo = 'Now';
                          if (commentData['datePublished'] != null) {
                            dynamic rawDate = commentData['datePublished'];
                            DateTime date = rawDate is Timestamp
                                ? rawDate.toDate()
                                : (rawDate is DateTime
                                      ? rawDate
                                      : DateTime.now());
                            Duration diff = DateTime.now().difference(date);
                            if (diff.inDays > 0) {
                              timeAgo = '${diff.inDays}d';
                            } else if (diff.inHours > 0) {
                              timeAgo = '${diff.inHours}h';
                            } else if (diff.inMinutes > 0) {
                              timeAgo = '${diff.inMinutes}m';
                            } else {
                              timeAgo = 'Now';
                            }
                          }

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: isDark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade200,
                                  backgroundImage: CachedNetworkImageProvider(
                                    profilePic.isNotEmpty
                                        ? profilePic
                                        : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              name,
                                              style: GoogleFonts.inter(
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                                fontSize: 13.5,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isVerified)
                                            const Padding(
                                              padding: EdgeInsets.only(left: 4),
                                              child: Icon(
                                                Icons.verified,
                                                color: Colors.blueAccent,
                                                size: 14,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        text,
                                        style: GoogleFonts.inter(
                                          color: textColor,
                                          fontSize: 13.5,
                                          height: 1.3,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            timeAgo,
                                            style: GoogleFonts.inter(
                                              color: Colors.grey.shade500,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          if (likes.isNotEmpty)
                                            Text(
                                              "${likes.length} likes",
                                              style: GoogleFonts.inter(
                                                color: Colors.grey.shade500,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _likeComment(commentId, likes),
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 10,
                                      top: 5,
                                    ),
                                    child: Icon(
                                      isLiked
                                          ? CupertinoIcons.heart_fill
                                          : CupertinoIcons.heart,
                                      color: isLiked
                                          ? Colors.redAccent
                                          : Colors.grey.shade400,
                                      size: 16,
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
          ),
          SafeArea(
            child: Container(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 10,
                bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 10 : 10,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: Colors.grey.withValues(alpha: 0.2),
                    width: 0.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  StreamBuilder<DocumentSnapshot>(
                    stream: _currentUid.isNotEmpty
                        ? FirebaseFirestore.instance
                              .collection('users')
                              .doc(_currentUid)
                              .snapshots()
                        : const Stream.empty(),
                    builder: (context, snapshot) {
                      String myPic = '';
                      if (snapshot.hasData && snapshot.data!.data() != null) {
                        var data =
                            snapshot.data!.data() as Map<String, dynamic>;
                        myPic = data['profilePic'] ?? '';
                      }
                      return CircleAvatar(
                        radius: 18,
                        backgroundColor: isDark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                        backgroundImage: CachedNetworkImageProvider(
                          myPic.isNotEmpty
                              ? myPic
                              : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      style: GoogleFonts.inter(
                        color: textColor,
                        fontSize: 14.5,
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _postComment(),
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        hintStyle: TextStyle(color: Colors.grey.shade500),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  _isPosting
                      ? const Padding(
                          padding: EdgeInsets.only(left: 8.0),
                          child: CupertinoActivityIndicator(radius: 10),
                        )
                      : CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: _postComment,
                          child: Text(
                            "Post",
                            style: GoogleFonts.inter(
                              color: Colors.blueAccent,
                              fontWeight: FontWeight.w600,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
