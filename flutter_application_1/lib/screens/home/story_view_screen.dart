// lib/screens/home/story_view_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/firestore_methods.dart';

import '../matrimony/matrimony_screen.dart';

class StoryViewScreen extends StatefulWidget {
  final List<List<Map<String, dynamic>>> allUsersStories;
  final int initialUserIndex;

  const StoryViewScreen({
    super.key,
    required this.allUsersStories,
    required this.initialUserIndex,
  });

  @override
  State<StoryViewScreen> createState() => _StoryViewScreenState();
}

class _StoryViewScreenState extends State<StoryViewScreen> {
  late int _currentUserIndex;
  int _currentStoryIndex = 0;

  double _progressValue = 0.0;
  Timer? _storyTimer;
  VideoPlayerController? _mediaPlayer;
  bool _isPlayerInitialized = false;
  bool _isLiked = false;
  bool _isMuted = false;

  DateTime _tapStartTime = DateTime.now();

  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _currentUserIndex = widget.initialUserIndex;
    _startFromUnseenStory();
  }

  void _startFromUnseenStory() {
    int unseenIndex = 0;
    for (int s = 0; s < widget.allUsersStories[_currentUserIndex].length; s++) {
      List viewers =
          widget.allUsersStories[_currentUserIndex][s]['viewers'] ?? [];
      if (!viewers.contains(currentUid)) {
        unseenIndex = s;
        break;
      }
    }
    _currentStoryIndex = unseenIndex;
    _setupCurrentStory();
  }

  void _setupCurrentStory() {
    _storyTimer?.cancel();
    _mediaPlayer?.dispose();
    _mediaPlayer = null;
    _progressValue = 0.0;
    _isPlayerInitialized = false;

    if (widget.allUsersStories.isEmpty) return;

    var currentStory =
        widget.allUsersStories[_currentUserIndex][_currentStoryIndex];
    String storyType = currentStory['type'] ?? 'image';
    String storyUrl = currentStory['storyUrl'] ?? '';
    String storyId = currentStory['storyId'] ?? '';

    _awardCoinForStoryView(currentStory);

    if (storyId.isNotEmpty) {
      FirebaseFirestore.instance
          .collection('stories')
          .doc(storyId)
          .update({
            'viewers': FieldValue.arrayUnion([currentUid]),
          })
          .catchError((e) => debugPrint("Error updating story views: $e"));
    }

    setState(() {
      _isLiked = (currentStory['likes'] ?? []).contains(currentUid);
    });

    if ((storyType == "video" || storyType == "voice") &&
        storyUrl.isNotEmpty &&
        storyUrl.startsWith('http')) {
      _mediaPlayer = VideoPlayerController.networkUrl(Uri.parse(storyUrl))
        ..initialize()
            .then((_) {
              if (mounted) {
                setState(() => _isPlayerInitialized = true);
                _mediaPlayer?.setVolume(_isMuted ? 0.0 : 1.0);
                _mediaPlayer?.play();
                int duration = _mediaPlayer!.value.duration.inSeconds;
                _startStoryTimer(duration > 5 ? duration : 5);
              }
            })
            .catchError((e) {
              debugPrint("🚨 Media Playback Error: $e");
              _startStoryTimer(5);
            });
    } else {
      setState(() => _isPlayerInitialized = true);
      _startStoryTimer(5);
    }
  }

  Future<void> _awardCoinForStoryView(Map<String, dynamic> story) async {
    List viewers = story['viewers'] ?? [];
    if (!viewers.contains(currentUid) && story['uid'] != currentUid) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .set({'coins': FieldValue.increment(1.0)}, SetOptions(merge: true));
      } catch (e) {
        debugPrint("Reward Error: $e");
      }
    }
  }

  void _launchCommerceLink(String link, String type) async {
    _storyTimer?.cancel();
    _mediaPlayer?.pause();

    if (type == 'matrimony') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MatrimonyScreen()),
      ).then((_) => _resumeStory());
      return;
    }

    Uri url;
    if (type == "call") {
      url = Uri.parse("tel:$link");
    } else if (type == "whatsapp") {
      url = Uri.parse("https://wa.me/$link");
    } else {
      url = Uri.parse(link);
    }

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the link!')),
        );
    }

    _resumeStory();
  }

  void _startStoryTimer(int duration) {
    _storyTimer?.cancel();
    const int updateIntervalMs = 50;
    double step = updateIntervalMs / (duration * 1000);
    _storyTimer = Timer.periodic(
      const Duration(milliseconds: updateIntervalMs),
      (timer) {
        if (!mounted) return;
        setState(() {
          if (_progressValue >= 1.0) {
            timer.cancel();
            _nextStory();
          } else {
            _progressValue += step;
          }
        });
      },
    );
  }

  void _nextStory() {
    if (_currentStoryIndex <
        widget.allUsersStories[_currentUserIndex].length - 1) {
      setState(() => _currentStoryIndex++);
      _setupCurrentStory();
    } else {
      _nextUser();
    }
  }

  void _previousStory() {
    if (_currentStoryIndex > 0) {
      setState(() => _currentStoryIndex--);
      _setupCurrentStory();
    } else {
      _previousUser();
    }
  }

  void _nextUser() {
    int nextIndex = -1;
    for (
      int i = _currentUserIndex + 1;
      i < widget.allUsersStories.length;
      i++
    ) {
      bool hasUnseen = false;
      for (var story in widget.allUsersStories[i]) {
        List viewers = story['viewers'] ?? [];
        if (!viewers.contains(currentUid)) {
          hasUnseen = true;
          break;
        }
      }
      if (hasUnseen) {
        nextIndex = i;
        break;
      }
    }

    if (nextIndex != -1) {
      setState(() => _currentUserIndex = nextIndex);
      _startFromUnseenStory();
    } else {
      _cleanupAndPop();
    }
  }

  void _previousUser() {
    if (_currentUserIndex > 0) {
      setState(() {
        _currentUserIndex--;
        _currentStoryIndex = 0;
      });
      _setupCurrentStory();
    } else {
      _setupCurrentStory();
    }
  }

  void _cleanupAndPop() {
    _storyTimer?.cancel();
    _mediaPlayer?.dispose();
    if (mounted) Navigator.pop(context);
  }

  String _getTimeAgo(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final diff = DateTime.now().difference(timestamp.toDate());
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    return 'now';
  }

  void _resumeStory() {
    if (!mounted) return;
    int duration = 5;
    if (_mediaPlayer != null) {
      _mediaPlayer!.play();
      duration = _mediaPlayer!.value.duration.inSeconds;
    }
    double remainingProgress = 1.0 - _progressValue;
    if (remainingProgress <= 0) {
      _nextStory();
      return;
    }
    _startStoryTimer(duration);
  }

  void _pauseStory() {
    _storyTimer?.cancel();
    if (_mediaPlayer != null && _mediaPlayer!.value.isPlaying) {
      _mediaPlayer!.pause();
    }
  }

  Future<void> _voteOnPoll(
    String storyId,
    int selectedOptionIndex,
    int totalOptionsCount,
  ) async {
    try {
      Map<String, dynamic> updates = {};

      for (int i = 0; i < totalOptionsCount; i++) {
        updates['poll_votes.$i'] = FieldValue.arrayRemove([currentUid]);
      }
      updates['poll_votes.$selectedOptionIndex'] = FieldValue.arrayUnion([
        currentUid,
      ]);

      await FirebaseFirestore.instance
          .collection('stories')
          .doc(storyId)
          .update(updates);

      if (!mounted) return;
      setState(() {
        Map<String, dynamic> currentVotes = Map.from(
          widget.allUsersStories[_currentUserIndex][_currentStoryIndex]['poll_votes'] ??
              {},
        );
        for (int i = 0; i < totalOptionsCount; i++) {
          List v = List.from(currentVotes[i.toString()] ?? []);
          v.remove(currentUid);
          currentVotes[i.toString()] = v;
        }
        List selectedV = List.from(
          currentVotes[selectedOptionIndex.toString()] ?? [],
        );
        selectedV.add(currentUid);
        currentVotes[selectedOptionIndex.toString()] = selectedV;

        widget.allUsersStories[_currentUserIndex][_currentStoryIndex]['poll_votes'] =
            currentVotes;
      });
    } catch (e) {
      debugPrint("Error voting: $e");
    }
  }

  void _showViewersSheet(List viewers) {
    _storyTimer?.cancel();
    _mediaPlayer?.pause();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black.withValues(alpha: 0.7),
      barrierColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.5,
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),
              Text(
                '👁️ Viewed by ${viewers.length}',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const Divider(color: Colors.white24, height: 30),
              Expanded(
                child: viewers.isEmpty
                    ? const Center(
                        child: Text(
                          "No views yet 🏜️",
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        itemCount: viewers.length,
                        itemBuilder: (listCtx, index) {
                          return FutureBuilder<DocumentSnapshot>(
                            future: FirebaseFirestore.instance
                                .collection('users')
                                .doc(viewers[index])
                                .get(),
                            builder: (futureCtx, snapshot) {
                              if (!snapshot.hasData || !snapshot.data!.exists)
                                return const SizedBox();
                              var data =
                                  snapshot.data!.data() as Map<String, dynamic>;
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundImage: CachedNetworkImageProvider(
                                    data['profilePic']?.toString().isNotEmpty ==
                                            true
                                        ? data['profilePic']
                                        : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                                ),
                                title: Text(
                                  data['username'] ?? 'User',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ).then((_) => _resumeStory());
  }

  void _showReplySheet(String targetUid) {
    _storyTimer?.cancel();
    _mediaPlayer?.pause();
    final TextEditingController replyController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black.withValues(alpha: 0.8),
      barrierColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['😂', '😮', '😍', '😢', '👏', '🔥', '❤️', '💯']
                      .map(
                        (emoji) => GestureDetector(
                          onTap: () async {
                            Navigator.pop(ctx);
                            await FirestoreMethods().sendMessage(
                              targetUid,
                              "Reacted to your story: $emoji",
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 32),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 25),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: replyController,
                      style: const TextStyle(color: Colors.white),
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Send message...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.white12,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () async {
                      if (replyController.text.trim().isNotEmpty) {
                        Navigator.pop(ctx);
                        await FirestoreMethods().sendMessage(
                          targetUid,
                          "Replied to your story: ${replyController.text.trim()}",
                        );
                      }
                    },
                    child: const Text(
                      "Send",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    ).then((_) => _resumeStory());
  }

  void _showShareSheet(String storyUrl) {
    _storyTimer?.cancel();
    _mediaPlayer?.pause();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black.withValues(alpha: 0.8),
      barrierColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                alignment: Alignment.center,
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                "Share to...",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .snapshots(),
                  builder: (streamCtx, snapshot) {
                    if (!snapshot.hasData)
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    var users = snapshot.data!.docs
                        .where((doc) => doc.id != currentUid)
                        .toList();

                    return ListView.builder(
                      itemCount: users.length,
                      itemBuilder: (listCtx, index) {
                        var user = users[index].data() as Map<String, dynamic>;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: CachedNetworkImageProvider(
                              user['profilePic']?.toString().isNotEmpty == true
                                  ? user['profilePic']
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                          title: Text(
                            user['username'] ?? '',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: () async {
                              final scaffoldMessenger = ScaffoldMessenger.of(
                                context,
                              );
                              Navigator.pop(ctx);
                              String uId = users[index].id;
                              await FirestoreMethods().sendMessage(
                                uId,
                                "Shared a Story: $storyUrl",
                              );
                              scaffoldMessenger.showSnackBar(
                                const SnackBar(
                                  content: Text("Story Shared! 🚀"),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            },
                            child: const Text(
                              "Send",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      _resumeStory();
    });
  }

  void _showMenuOptions(
    bool isMyStory,
    String storyId,
    String targetUid,
    String currentCaption,
  ) {
    _storyTimer?.cancel();
    _mediaPlayer?.pause();
    bool shouldResume = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black.withValues(alpha: 0.8),
      barrierColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: isMyStory
            ? [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    "Delete Story",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () async {
                    shouldResume = false;
                    final navigator = Navigator.of(context);
                    Navigator.pop(ctx);
                    await FirebaseFirestore.instance
                        .collection('stories')
                        .doc(storyId)
                        .delete();
                    _storyTimer?.cancel();
                    _mediaPlayer?.dispose();
                    navigator.pop();
                  },
                ),
                const SizedBox(height: 20),
              ]
            : [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(
                    Icons.flag_rounded,
                    color: Colors.orangeAccent,
                  ),
                  title: const Text(
                    "Report Story",
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Story reported. 🛑")),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.block_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    "Block User",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("User blocked. 🚫")),
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
      ),
    ).then((_) {
      if (shouldResume) {
        _resumeStory();
      }
    });
  }

  TextStyle _getFontStyle(int index) {
    switch (index) {
      case 1:
        return GoogleFonts.lobster(fontSize: 32, color: Colors.white);
      case 2:
        return GoogleFonts.dancingScript(
          fontSize: 36,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        );
      case 3:
        return GoogleFonts.bungee(fontSize: 26, color: Colors.white);
      default:
        return GoogleFonts.poppins(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.allUsersStories.isEmpty) return const Scaffold();

    var currentStoryList = widget.allUsersStories[_currentUserIndex];
    var currentStory = currentStoryList[_currentStoryIndex];

    String username =
        currentStory['username'] ?? currentStory['name'] ?? 'User';
    String profilePic = currentStory['profilePic'] ?? '';
    String storyUrl = currentStory['storyUrl'] ?? '';
    String thumbnailUrl = currentStory['thumbnailUrl'] ?? '';
    String textContent = currentStory['textContent'] ?? '';
    String storyType = currentStory['type'] ?? 'image';
    String storyCaption = (storyType == 'image' || storyType == 'video')
        ? textContent
        : '';
    List viewers = currentStory['viewers'] ?? [];
    bool isMyStory = currentUid == currentStory['uid'];
    String timeAgo = _getTimeAgo(currentStory['timestamp']);

    String commerceLink = currentStory['commerceLink'] ?? '';
    String commerceType = currentStory['commerceType'] ?? 'link';
    String commerceTitle = currentStory['commerceTitle'] ?? 'View Offer';
    String offerTag = currentStory['offerTag'] ?? '';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerDown: (event) {
              _pauseStory();
              _tapStartTime = DateTime.now();
            },
            onPointerUp: (event) {
              final duration = DateTime.now().difference(_tapStartTime);
              if (duration.inMilliseconds < 250) {
                double width = MediaQuery.of(context).size.width;
                if (event.position.dy >
                    MediaQuery.of(context).size.height - 120) {
                  _resumeStory();
                  return;
                }
                if (event.position.dx < width / 3)
                  _previousStory();
                else
                  _nextStory();
              } else {
                _resumeStory();
              }
            },
            child: GestureDetector(
              onVerticalDragUpdate: (details) {
                if (isMyStory && details.primaryDelta! < -10)
                  _showViewersSheet(viewers);
                else if (details.primaryDelta! > 10)
                  _cleanupAndPop();
              },
              child: Center(
                child: storyType == "text" && textContent.isNotEmpty
                    ? _buildTextStoryView(currentStory)
                    : storyType == "voice"
                    ? _buildVoiceStoryView(textContent, profilePic)
                    : storyType == "video"
                    ? _buildVideoStoryView()
                    : CachedNetworkImage(
                        imageUrl: storyUrl,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                        errorWidget: (context, url, error) => const Icon(
                          Icons.broken_image_rounded,
                          color: Colors.white38,
                          size: 60,
                        ),
                        placeholder: (context, url) => const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: List.generate(currentStoryList.length, (index) {
                      double viewValue = index < _currentStoryIndex
                          ? 1.0
                          : (index == _currentStoryIndex
                                ? _progressValue
                                : 0.0);
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.0),
                          child: LinearProgressIndicator(
                            value: viewValue,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  // 🌟 స్టోరీ వ్యూ స్క్రీన్ హెడర్ రో (StreamBuilder తో బ్లూ టిక్ యాడ్ చేయబడింది)
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(currentStory['uid'])
                        .snapshots(),
                    builder: (context, userSnap) {
                      bool isVerified = false;
                      String dispUsername = username;
                      if (userSnap.hasData && userSnap.data!.exists) {
                        var uData =
                            userSnap.data!.data() as Map<String, dynamic>;
                        isVerified = uData['isVerified'] == true;
                        dispUsername = uData['username'] ?? dispUsername;
                      }

                      return Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundImage: CachedNetworkImageProvider(
                              profilePic.isNotEmpty
                                  ? profilePic
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    dispUsername,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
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
                          const SizedBox(width: 8),
                          Text(
                            timeAgo,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),

                          if (storyType == 'video')
                            IconButton(
                              icon: Icon(
                                _isMuted ? Icons.volume_off : Icons.volume_up,
                                color: Colors.white,
                                size: 26,
                              ),
                              onPressed: () {
                                setState(() {
                                  _isMuted = !_isMuted;
                                  _mediaPlayer?.setVolume(_isMuted ? 0.0 : 1.0);
                                });
                              },
                            ),
                          IconButton(
                            icon: const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                            onPressed: () => _showShareSheet(storyUrl),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.white,
                              size: 26,
                            ),
                            onPressed: () => _showMenuOptions(
                              isMyStory,
                              currentStory['storyId'] ?? '',
                              currentStory['uid'] ?? '',
                              storyCaption,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 26,
                            ),
                            onPressed: _cleanupAndPop,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          if (offerTag.isNotEmpty)
            Positioned(
              top: 100,
              right: 15,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.withValues(alpha: 0.5),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.tag_fill,
                      color: Colors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      offerTag.toUpperCase(),
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if ((storyType == "image" || storyType == "video") &&
              storyCaption.isNotEmpty)
            Positioned(
              bottom: commerceLink.isNotEmpty ? 135 : 85,
              left: 15,
              right: isMyStory ? 80 : 15,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  storyCaption,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),

          if (commerceLink.isNotEmpty)
            Positioned(
              bottom: 85,
              left: 15,
              right: isMyStory ? 80 : 15,
              child: GestureDetector(
                onTap: () => _launchCommerceLink(commerceLink, commerceType),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: commerceType == 'whatsapp'
                        ? Colors.green.shade600
                        : (commerceType == 'call'
                              ? Colors.blueAccent
                              : (commerceType == 'matrimony'
                                    ? Colors.pinkAccent
                                    : Colors.orangeAccent)),
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (commerceType == 'whatsapp'
                                    ? Colors.green
                                    : Colors.blue)
                                .withValues(alpha: 0.5),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        commerceType == 'whatsapp'
                            ? CupertinoIcons.chat_bubble_text_fill
                            : (commerceType == 'call'
                                  ? CupertinoIcons.phone_fill
                                  : (commerceType == 'matrimony'
                                        ? CupertinoIcons.heart_fill
                                        : CupertinoIcons.cart_fill)),
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        commerceTitle.toUpperCase(),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (isMyStory)
            Positioned(
              bottom: 85,
              right: 15,
              child: GestureDetector(
                onTap: () {
                  _storyTimer?.cancel();
                  if (_mediaPlayer != null && _mediaPlayer!.value.isPlaying) {
                    _mediaPlayer!.pause();
                  }
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    builder: (ctx) => SaveToHighlightSheet(
                      storyUrl: storyUrl,
                      storyType: storyType,
                      thumbnailUrl: thumbnailUrl,
                    ),
                  ).then((_) => _resumeStory());
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.red,
                    size: 28,
                  ),
                ),
              ),
            ),

          if (isMyStory)
            Positioned(
              bottom: 25,
              left: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => _showViewersSheet(viewers),
                child: const Center(
                  child: Text(
                    "Viewers",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            )
          else
            Positioned(
              bottom: 20,
              left: 15,
              right: 15,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _showReplySheet(currentStory['uid']),
                      child: Container(
                        height: 45,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white70, width: 1.2),
                          borderRadius: BorderRadius.circular(30),
                          color: Colors.black45,
                        ),
                        alignment: Alignment.centerLeft,
                        child: const Text(
                          "Send message...",
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      _isLiked ? Icons.favorite : Icons.favorite_border,
                      color: _isLiked ? Colors.red : Colors.white,
                      size: 32,
                    ),
                    onPressed: () async {
                      setState(() => _isLiked = !_isLiked);
                      await FirestoreMethods().likeStory(
                        currentStory['storyId'] ?? '',
                        currentUid,
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTextStoryView(Map<String, dynamic> currentStory) {
    String combinedTextData = currentStory['textContent'] ?? '';
    List<String> parts = combinedTextData.split('|');

    String mainText = parts.isNotEmpty ? parts[0] : '';
    List<Color> bgColors = [Colors.purple, Colors.deepPurple];
    int fontIndex = 0;

    bool hasPoll = false;
    String pollQuestion = "";
    List<String> pollOptions = [];

    if (parts.length > 1 && parts[1].isNotEmpty) {
      try {
        bgColors = parts[1]
            .split(',')
            .map((hex) => Color(int.parse(hex, radix: 16)))
            .toList();
      } catch (e) {
        debugPrint("Error: $e");
      }
    }
    if (parts.length > 2) {
      fontIndex = int.tryParse(parts[2]) ?? 0;
    }

    for (var p in parts) {
      if (p.startsWith("POLL:")) {
        hasPoll = true;
        List<String> pollParts = p.substring(5).split('_#_');
        if (pollParts.isNotEmpty) {
          pollQuestion = pollParts[0];
          if (pollParts.length > 1) {
            pollOptions = pollParts.sublist(1);
          }
        }
      }
    }

    Map<String, dynamic> pollVotes = currentStory['poll_votes'] ?? {};
    int totalVotes = 0;
    bool hasVoted = false;

    pollVotes.forEach((key, value) {
      List votes = value as List;
      totalVotes += votes.length;
      if (votes.contains(currentUid)) hasVoted = true;
    });

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: bgColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 30),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            mainText,
            textAlign: TextAlign.center,
            style: _getFontStyle(fontIndex),
          ),

          if (hasPoll && pollOptions.isNotEmpty) ...[
            const SizedBox(height: 30),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    pollQuestion,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 20),

                  ...List.generate(pollOptions.length, (index) {
                    List votesForThisOption = pollVotes[index.toString()] ?? [];
                    double percent = totalVotes == 0
                        ? 0
                        : (votesForThisOption.length / totalVotes);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10.0),
                      child: !hasVoted
                          ? GestureDetector(
                              onTap: () => _voteOnPoll(
                                currentStory['storyId'],
                                index,
                                pollOptions.length,
                              ),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blueAccent.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blueAccent.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    pollOptions[index],
                                    style: GoogleFonts.inter(
                                      color: Colors.blueAccent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Stack(
                              children: [
                                Container(
                                  height: 45,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                FractionallySizedBox(
                                  widthFactor: percent,
                                  child: Container(
                                    height: 45,
                                    decoration: BoxDecoration(
                                      color: Colors.blueAccent.withValues(
                                        alpha: 0.8,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16.0,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            pollOptions[index],
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.bold,
                                              color: percent > 0.5
                                                  ? Colors.white
                                                  : Colors.black87,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          "${(percent * 100).toInt()}%",
                                          style: GoogleFonts.inter(
                                            fontWeight: FontWeight.bold,
                                            color: percent > 0.5
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    );
                  }),

                  if (hasVoted) ...[
                    const SizedBox(height: 5),
                    Text(
                      "$totalVotes votes",
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVideoStoryView() {
    if (_isPlayerInitialized && _mediaPlayer != null) {
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: _mediaPlayer!.value.size.width,
            height: _mediaPlayer!.value.size.height,
            child: VideoPlayer(_mediaPlayer!),
          ),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator(color: Colors.white));
  }

  Widget _buildVoiceStoryView(String textContent, String profilePic) {
    bool isPlaying = (_isPlayerInitialized && _mediaPlayer != null)
        ? _mediaPlayer!.value.isPlaying
        : false;
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 55,
            backgroundColor: Colors.white24,
            child: CircleAvatar(
              radius: 51,
              backgroundImage: CachedNetworkImageProvider(
                profilePic.isNotEmpty
                    ? profilePic
                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
              ),
            ),
          ),
          const SizedBox(height: 35),
          Icon(
            Icons.mic_rounded,
            color: isPlaying ? Colors.greenAccent : Colors.white38,
            size: 70,
          ),
        ],
      ),
    );
  }
}

class SaveToHighlightSheet extends StatefulWidget {
  final String storyUrl;
  final String storyType;
  final String thumbnailUrl;
  const SaveToHighlightSheet({
    super.key,
    required this.storyUrl,
    required this.storyType,
    required this.thumbnailUrl,
  });

  @override
  State<SaveToHighlightSheet> createState() => _SaveToHighlightSheetState();
}

class _SaveToHighlightSheetState extends State<SaveToHighlightSheet> {
  final TextEditingController _titleController = TextEditingController();
  bool _isCreatingNew = false;
  bool _isLoading = false;

  void _addToExisting(String highlightId) async {
    setState(() => _isLoading = true);
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      await FirebaseFirestore.instance
          .collection('highlights')
          .doc(highlightId)
          .update({
            'mediaUrls': FieldValue.arrayUnion([widget.storyUrl]),
          });
      navigator.pop();
      scaffoldMessenger.showSnackBar(
        const SnackBar(
          content: Text("Added to Highlight! 🌟"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _createNew() async {
    if (_titleController.text.trim().isEmpty) return;
    setState(() => _isLoading = true);

    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      String uid = FirebaseAuth.instance.currentUser!.uid;
      String newId = DateTime.now().millisecondsSinceEpoch.toString();
      String cover = widget.storyType == 'video'
          ? widget.thumbnailUrl
          : (widget.storyType == 'image' ? widget.storyUrl : '');

      await FirebaseFirestore.instance.collection('highlights').doc(newId).set({
        'highlightId': newId,
        'uid': uid,
        'name': _titleController.text.trim(),
        'coverUrl': cover,
        'mediaUrls': [widget.storyUrl],
        'timestamp': FieldValue.serverTimestamp(),
      });

      navigator.pop();
      scaffoldMessenger.showSnackBar(
        const SnackBar(
          content: Text("New Highlight Created! 🎉"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser!.uid;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            "Add to Highlights 🌟",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),

          if (_isCreatingNew) ...[
            TextField(
              controller: _titleController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: "Highlight Name",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _isLoading
                ? const CircularProgressIndicator()
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                      ),
                      onPressed: _createNew,
                      child: const Text(
                        "Save",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
          ] else ...[
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.blueAccent,
                child: Icon(Icons.add, color: Colors.white),
              ),
              title: const Text(
                "Create New Highlight",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () => setState(() => _isCreatingNew = true),
            ),
            const Divider(),
            SizedBox(
              height: 250,
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('highlights')
                    .where('uid', isEqualTo: currentUid)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData)
                    return const Center(child: CircularProgressIndicator());
                  var docs = snapshot.data!.docs;
                  if (docs.isEmpty)
                    return const Center(
                      child: Text(
                        "No existing highlights. Create one! 👇",
                        style: TextStyle(color: Colors.grey),
                      ),
                    );

                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      var data = docs[index].data() as Map<String, dynamic>;
                      String cover = data['coverUrl'] ?? '';
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.grey[800],
                          backgroundImage: cover.isNotEmpty
                              ? CachedNetworkImageProvider(cover)
                              : null,
                          child: cover.isEmpty
                              ? const Icon(
                                  Icons.movie_creation,
                                  color: Colors.white54,
                                )
                              : null,
                        ),
                        title: Text(
                          data['name'] ?? 'Highlight',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        trailing: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.add_circle_outline,
                                color: Colors.blueAccent,
                              ),
                        onTap: () => _addToExisting(docs[index].id),
                      );
                    },
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 15),
        ],
      ),
    );
  }
}
