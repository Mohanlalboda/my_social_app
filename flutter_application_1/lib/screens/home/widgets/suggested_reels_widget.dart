// lib/screens/home/widgets/suggested_reels_widget.dart

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import 'home_reel_card.dart';
import '../../../helpers/ad_helper.dart'; // 🌟 THE FIX: యాడ్స్ కోసం

class SuggestedReelsWidget extends StatefulWidget {
  final bool isDark;
  const SuggestedReelsWidget({super.key, required this.isDark});

  @override
  State<SuggestedReelsWidget> createState() => _SuggestedReelsWidgetState();
}

class _SuggestedReelsWidgetState extends State<SuggestedReelsWidget> {
  Future<List<Map<String, dynamic>>> _fetchSuggestedReels() async {
    List<Map<String, dynamic>> allReels = [];
    try {
      var reelsSnap = await FirebaseFirestore.instance
          .collection('reels')
          .orderBy('timestamp', descending: true)
          .limit(30)
          .get();
      for (var doc in reelsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        data['id'] = doc.id;
        allReels.add(data);
      }

      var postsSnap = await FirebaseFirestore.instance
          .collection('posts')
          .orderBy('timestamp', descending: true)
          .limit(30)
          .get();
      for (var doc in postsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        bool isVideo =
            data['isReel'] == true ||
            data['type'] == 'video' ||
            data['type'] == 'reel' ||
            data.containsKey('videoUrl');

        if (isVideo) {
          data['id'] = doc.id;
          allReels.add(data);
        }
      }

      allReels.sort((a, b) {
        int aScore = (a['likes']?.length ?? 0) + (a['seenBy']?.length ?? 0);
        int bScore = (b['likes']?.length ?? 0) + (b['seenBy']?.length ?? 0);
        return bScore.compareTo(aScore);
      });

      final uniqueIds = <String>{};
      allReels.retainWhere((x) => uniqueIds.add(x['id']));

      var topReels = allReels.take(20).toList();
      topReels.shuffle(Random());
      return topReels.take(10).toList();
    } catch (e) {
      debugPrint("Error fetching suggested reels: $e");
    }

    return allReels.take(10).toList();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isDark ? Colors.white : Colors.black;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: widget.isDark ? Colors.black : Colors.grey.shade50,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05),
            width: 0.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.play_rectangle_fill,
                  color: Color(0xFFE1306C),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  "Suggested Reels",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 250,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _fetchSuggestedReels(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CupertinoActivityIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const SizedBox();
                }

                var reels = snapshot.data!;

                return ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: reels.length + 1,
                  itemBuilder: (context, index) {
                    if (index == reels.length) {
                      return GestureDetector(
                        onTap: () {
                          // : Connect this to your Main Reels Tab logic
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Going to Reels Screen! 🚀"),
                            ),
                          );
                        },
                        child: Container(
                          width: 140,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.isDark
                                ? Colors.grey.shade900
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.pinkAccent.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.pinkAccent.withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.pinkAccent.withValues(
                                    alpha: 0.15,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  CupertinoIcons.arrow_right,
                                  color: Colors.pinkAccent,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "More Reels",
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    var reelData = reels[index];
                    String ownerId =
                        reelData['ownerId'] ?? reelData['uid'] ?? '';
                    if (ownerId.isEmpty) return const SizedBox.shrink();

                    String thumb =
                        reelData['thumbnailUrl'] ?? reelData['coverUrl'] ?? '';
                    if (thumb.isEmpty) {
                      List mediaList =
                          reelData['postUrls'] ?? reelData['postData'] ?? [];
                      if (mediaList.isNotEmpty &&
                          mediaList[0].toString().contains('.jpg')) {
                        thumb = mediaList[0];
                      }
                    }

                    int viewsCount =
                        (reelData['seenBy'] as List?)?.length ??
                        (reelData['viewedBy'] as List?)?.length ??
                        (reelData['likes'] as List?)?.length ??
                        0;

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SuggestedReelsFeedScreen(
                              tappedReel: reelData,
                              suggestedReels: reels,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        width: 140,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: widget.isDark ? 0.3 : 0.08,
                              ),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              thumb.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: thumb,
                                      fit: BoxFit.cover,
                                      errorWidget: (c, e, s) => Container(
                                        color: widget.isDark
                                            ? Colors.black
                                            : Colors.grey.shade300,
                                        child: const Icon(
                                          CupertinoIcons.video_camera,
                                          color: Colors.grey,
                                          size: 40,
                                        ),
                                      ),
                                    )
                                  : Container(
                                      color: widget.isDark
                                          ? Colors.black
                                          : Colors.grey.shade300,
                                      child: const Icon(
                                        CupertinoIcons.video_camera,
                                        color: Colors.grey,
                                        size: 40,
                                      ),
                                    ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 60,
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
                              const Center(
                                child: Icon(
                                  CupertinoIcons.play_circle_fill,
                                  color: Colors.white,
                                  size: 40,
                                ),
                              ),
                              Positioned(
                                bottom: 10,
                                left: 10,
                                child: Row(
                                  children: [
                                    const Icon(
                                      CupertinoIcons.play_arrow_solid,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "$viewsCount",
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
  }
}

class SuggestedReelsFeedScreen extends StatefulWidget {
  final Map<String, dynamic> tappedReel;
  final List<Map<String, dynamic>> suggestedReels;

  const SuggestedReelsFeedScreen({
    super.key,
    required this.tappedReel,
    required this.suggestedReels,
  });

  @override
  State<SuggestedReelsFeedScreen> createState() =>
      _SuggestedReelsFeedScreenState();
}

class _SuggestedReelsFeedScreenState extends State<SuggestedReelsFeedScreen> {
  // 🌟 THE FIX: final కీవర్డ్ తో పెట్టకండి, లేదంటే యాడ్ చేయలేరు.
  final List<Map<String, dynamic>> _feedList = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  int _reelsWatchedCount = 0; // 🌟 THE FIX: యాడ్స్ కోసం కౌంటర్

  @override
  void initState() {
    super.initState();
    AdHelper.loadInterstitial(); // 🌟 యాడ్స్ ముందుగానే లోడ్ చేస్తున్నాం
    _buildCustomFeed();
  }

  Future<void> _buildCustomFeed() async {
    _feedList.add(widget.tappedReel);
    String ownerId =
        widget.tappedReel['ownerId'] ?? widget.tappedReel['uid'] ?? '';

    if (ownerId.isNotEmpty) {
      try {
        var userReelsSnap = await FirebaseFirestore.instance
            .collection('reels')
            .where('uid', isEqualTo: ownerId)
            .get();

        for (var doc in userReelsSnap.docs) {
          if (doc.id != widget.tappedReel['id']) {
            var data = doc.data();
            data['id'] = doc.id;
            _feedList.add(data);
          }
        }
      } catch (e) {
        debugPrint("Error fetching user reels: $e");
      }
    }

    for (var r in widget.suggestedReels) {
      if (r['id'] != widget.tappedReel['id'] &&
          (r['ownerId'] ?? r['uid']) != ownerId) {
        _feedList.add(r);
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CupertinoActivityIndicator(color: Colors.white)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        itemCount: _feedList.length,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);

          // 🌟 THE FIX: ప్రతి 10 రీల్స్ తర్వాత (10, 20, 30..) AdMob Interstitial యాడ్ వస్తుంది!
          _reelsWatchedCount++;
          if (_reelsWatchedCount >= 10) {
            AdHelper.showInterstitial();
            _reelsWatchedCount =
                0; // యాడ్ వచ్చాక మళ్ళీ సున్నా నుండి లెక్కపెడతాం
          }
        },
        itemBuilder: (context, index) {
          return HomeReelCard(
            reelData: _feedList[index],
            reelId: _feedList[index]['id'],
            isActive: _currentIndex == index,
          );
        },
      ),
    );
  }
}
