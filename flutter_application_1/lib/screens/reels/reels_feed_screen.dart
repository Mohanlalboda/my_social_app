// lib/screens/reels/reels_feed_screen.dart

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// 🌟 THE FIX: 'Config' ని google_fonts నుండి హైడ్ చేశాం. దీనివల్ల ఎర్రర్ రాదు!
import 'package:google_fonts/google_fonts.dart' hide Config;
import 'package:preload_page_view/preload_page_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart'; // 🌟 Caching Engine

import '../home/widgets/home_post_card.dart';
import '../home/widgets/home_reel_card.dart';
import '../../helpers/ad_helper.dart';
import '../../services/plan_entitlement_service.dart';

// 🌟 Smart Cache Manager (డేటా మరియు ఫోన్ స్టోరేజ్ సేవ్ చేయడానికి)
class CustomVideoCacheManager {
  static const key = 'customVideoCache';
  static CacheManager instance = CacheManager(
    Config(
      key,
      stalePeriod: const Duration(
        days: 1,
      ), // 1 రోజు తర్వాత ఆటోమేటిక్ గా డిలీట్ అవుతాయి
      maxNrOfCacheObjects: 15, // గరిష్టంగా 15 వీడియోలు మాత్రమే క్యాష్ లో ఉంటాయి
    ),
  );
}

class ReelsFeedScreen extends StatefulWidget {
  const ReelsFeedScreen({super.key});

  @override
  State<ReelsFeedScreen> createState() => _ReelsFeedScreenState();
}

class _ReelsFeedScreenState extends State<ReelsFeedScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<DocumentSnapshot> _reelsAndAudio = [];
  bool _isLoading = true;

  late PreloadPageController _pageController;
  int _currentPage = 0;
  int _reelsWatchedCount = 0;
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  bool _noAds = false;
  StreamSubscription? _entitlementSub;
  final Set<int> _preloadedIndices = {};
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _pageController = PreloadPageController(initialPage: 0);
    AdHelper.loadInterstitial();

    _entitlementSub = PlanEntitlementService.getUserEntitlements().listen((
      data,
    ) {
      if (mounted) {
        setState(() => _noAds = data['noBannerAds'] ?? false);
      }
    });

    _fetchReelsAndAudio();
  }

  @override
  void dispose() {
    _entitlementSub?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  double _calculateSmartScore(Map<String, dynamic> data) {
    int likes = (data['likes'] as List?)?.length ?? 0;
    int views = 0;

    if (data['seenBy'] is List)
      views = (data['seenBy'] as List).length;
    else if (data['viewers'] is List)
      views = (data['viewers'] as List).length;
    else if (data['views'] != null)
      views = int.tryParse(data['views'].toString()) ?? 0;

    double score = (likes * 3.0) + (views * 1.0);

    var timestamp = data['timestamp'] ?? data['datePublished'];
    if (timestamp != null) {
      DateTime postTime = (timestamp as Timestamp).toDate();
      Duration diff = DateTime.now().difference(postTime);

      if (diff.inHours < 2)
        score += 100.0;
      else if (diff.inHours < 24)
        score += 50.0;
      else if (diff.inDays < 3)
        score += 20.0;
    }

    bool isBoosted = data['isProfileBoosted'] == true;
    String vipPlan = (data['vipPlan'] ?? 'none').toString().toLowerCase();

    if (isBoosted) score += 1000.0;
    if (vipPlan == 'platinum')
      score += 200.0;
    else if (vipPlan == 'gold')
      score += 100.0;
    else if (vipPlan == 'silver')
      score += 50.0;
    else if (vipPlan == 'bronze')
      score += 20.0;

    score += _random.nextDouble() * 10.0;
    return score;
  }

  void _markReelAsSeen(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    List viewers = data['viewers'] ?? data['seenBy'] ?? [];

    if (!viewers.contains(_currentUid)) {
      viewers.add(_currentUid);

      doc.reference
          .update({
            'seenBy': FieldValue.arrayUnion([_currentUid]),
            'viewers': FieldValue.arrayUnion([_currentUid]),
          })
          .catchError((_) {
            debugPrint("Error updating reel seen status");
          });
    }
  }

  Future<void> _fetchReelsAndAudio() async {
    if (mounted && !_isLoading) {
      setState(() {
        _isLoading = true;
        _preloadedIndices.clear();
      });
    }

    try {
      // 🌟 Limit reduced to save massive initial data load
      var reelsSnap = await FirebaseFirestore.instance
          .collection('reels')
          .orderBy('timestamp', descending: true)
          .limit(15)
          .get();
      var postsSnap = await FirebaseFirestore.instance
          .collection('posts')
          .orderBy('timestamp', descending: true)
          .limit(15)
          .get();

      var filteredPosts = postsSnap.docs.where((doc) {
        var data = doc.data() as Map<String, dynamic>? ?? {};
        return data['type'] == 'audio' ||
            data['type'] == 'video' ||
            data['isReel'] == true;
      }).toList();

      List<DocumentSnapshot> combined = [...reelsSnap.docs, ...filteredPosts];
      final uniqueIds = <String>{};
      combined.retainWhere((x) => uniqueIds.add(x.id));

      List<DocumentSnapshot> unseenDocs = [];
      List<DocumentSnapshot> seenDocs = [];

      for (var doc in combined) {
        var data = doc.data() as Map<String, dynamic>;
        List viewers = data['viewers'] ?? data['seenBy'] ?? [];
        if (viewers.contains(_currentUid))
          seenDocs.add(doc);
        else
          unseenDocs.add(doc);
      }

      unseenDocs.sort((a, b) {
        double scoreA = _calculateSmartScore(a.data() as Map<String, dynamic>);
        double scoreB = _calculateSmartScore(b.data() as Map<String, dynamic>);
        return scoreB.compareTo(scoreA);
      });

      seenDocs.shuffle();

      if (mounted) {
        setState(() {
          _reelsAndAudio = [...unseenDocs, ...seenDocs];
          _isLoading = false;
        });
        if (_pageController.hasClients) _pageController.jumpToPage(0);

        // 🌟 Preload only 1 next video
        _preloadNextVideos(0, 1);

        if (_reelsAndAudio.isNotEmpty) {
          _markReelAsSeen(_reelsAndAudio[0]);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _preloadNextVideos(int currentIndex, int limit) {
    if (_reelsAndAudio.isEmpty) return;

    for (int i = 1; i <= limit; i++) {
      int preloadIndex = (currentIndex + i) % _reelsAndAudio.length;

      if (!_preloadedIndices.contains(preloadIndex)) {
        _preloadedIndices.add(preloadIndex);
        var data = _reelsAndAudio[preloadIndex].data() as Map<String, dynamic>;

        String videoUrl = data['videoUrl'] ?? data['postUrl'] ?? '';
        if (videoUrl.isEmpty &&
            (data['postUrls'] as List?)?.isNotEmpty == true) {
          videoUrl = data['postUrls'][0];
        }

        if (videoUrl.isNotEmpty && videoUrl.startsWith('http')) {
          // 🌟 Caching mechanism handles limits
          CustomVideoCacheManager.instance
              .downloadFile(videoUrl)
              .then((_) {})
              .catchError((e) {
                debugPrint("Cache preload error: $e");
              });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text(
          "Reels",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            shadows: [const Shadow(color: Colors.black54, blurRadius: 10)],
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CupertinoActivityIndicator(
                radius: 15,
                color: Colors.white,
              ),
            )
          : _reelsAndAudio.isEmpty
          ? Center(
              child: Text(
                "No Reels found! 🎬",
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchReelsAndAudio,
              color: const Color(0xFFE1306C),
              child: PreloadPageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                preloadPagesCount: 1, // Huge Data Saver
                onPageChanged: (index) {
                  setState(() => _currentPage = index);

                  int safeIndex = index % _reelsAndAudio.length;
                  _markReelAsSeen(_reelsAndAudio[safeIndex]);

                  // Preload strictly 1 video ahead
                  _preloadNextVideos(index, 1);

                  if (!_noAds) {
                    _reelsWatchedCount++;
                    if (_reelsWatchedCount >= 10) {
                      AdHelper.showInterstitial();
                      _reelsWatchedCount = 0;
                    }
                  }
                },
                itemBuilder: (context, index) {
                  int safeIndex = index % _reelsAndAudio.length;
                  var doc = _reelsAndAudio[safeIndex];
                  var data = doc.data() as Map<String, dynamic>;

                  bool isVideo =
                      data['type'] == 'video' ||
                      data['isReel'] == true ||
                      data.containsKey('videoUrl');

                  if (isVideo) {
                    return Container(
                      height: MediaQuery.of(context).size.height,
                      color: Colors.black,
                      child: HomeReelCard(
                        reelData: data,
                        reelId: doc.id,
                        isActive: index == _currentPage,
                      ),
                    );
                  } else {
                    return Center(
                      child: Wrap(
                        children: [
                          HomePostCard(postData: data, postId: doc.id),
                        ],
                      ),
                    );
                  }
                },
              ),
            ),
    );
  }
}
