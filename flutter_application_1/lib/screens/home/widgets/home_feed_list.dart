// lib/screens/home/widgets/home_feed_list.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'home_post_card.dart';
import 'suggested_friends_widget.dart';
import 'suggested_reels_widget.dart';
import '../../../helpers/ad_helper.dart';
import '../../../widgets/my_native_ad_widget.dart';
import '../../../services/plan_entitlement_service.dart';

class UnifiedFeedList extends StatefulWidget {
  final int selectedFeedTab;
  final String myVillageName;
  final int refreshKey;

  const UnifiedFeedList({
    super.key,
    required this.selectedFeedTab,
    required this.myVillageName,
    required this.refreshKey,
  });

  @override
  State<UnifiedFeedList> createState() => _UnifiedFeedListState();
}

class _UnifiedFeedListState extends State<UnifiedFeedList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<DocumentSnapshot> _allFeedItems = [];
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = true;
  bool _isIndexError = false;
  final Set<int> _interstitialTriggered = {};
  final Set<int> _preloadedIndices = {};

  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;
  List<dynamic> _myFollowingList = []; // 🌟 యూజర్ ఫాలో అవుతున్న వాళ్ళ లిస్ట్

  bool _noAds = false;
  StreamSubscription? _entitlementSub;

  @override
  void initState() {
    super.initState();
    AdHelper.loadInterstitial();

    _entitlementSub = PlanEntitlementService.getUserEntitlements().listen((
      data,
    ) {
      if (mounted) {
        setState(() => _noAds = data['noBannerAds'] ?? false);
      }
    });

    _fetchFreshFeed();
  }

  @override
  void didUpdateWidget(covariant UnifiedFeedList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey ||
        oldWidget.myVillageName != widget.myVillageName) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      _fetchFreshFeed();
    }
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

    return score;
  }

  Future<void> _fetchFreshFeed() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _isIndexError = false;
        _interstitialTriggered.clear();
        _preloadedIndices.clear();
      });
    }

    try {
      // 1. ముందుగా కరెంట్ యూజర్ ఫాలో అవుతున్న లిస్ట్ తెచ్చుకుందాం
      var myUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .get();
      if (myUserDoc.exists) {
        var myData = myUserDoc.data() as Map<String, dynamic>;
        _myFollowingList = myData['following'] ?? [];
      }

      Query postsQuery = FirebaseFirestore.instance.collection('posts');

      if (widget.myVillageName.isNotEmpty && widget.selectedFeedTab == 1) {
        postsQuery = postsQuery
            .where('village', isEqualTo: widget.myVillageName)
            .orderBy('timestamp', descending: true)
            .limit(100);
      } else {
        postsQuery = postsQuery
            .orderBy('timestamp', descending: true)
            .limit(100);
      }

      final postsSnap = await postsQuery.get();

      // 2. పోస్ట్ ఓనర్స్ యొక్క ప్రైవసి స్టేటస్ చెక్ చేయడానికి ఒక కాష్ (Cache) తయారు చేద్దాం
      Map<String, bool> userPrivateStatusCache = {};

      var validDocs = <DocumentSnapshot>[];

      for (var doc in postsSnap.docs) {
        var data = doc.data() as Map<String, dynamic>;

        // ఆడియో లేదా రీల్స్ కాకుండా కేవలం నార్మల్ పోస్ట్స్ మాత్రమే
        if (data['type'] == 'audio' ||
            data['type'] == 'video' ||
            data['isReel'] == true) {
          continue;
        }

        String ownerUid = data['ownerId'] ?? data['uid'] ?? '';

        // సొంత పోస్ట్ అయితే డైరెక్ట్ గా ఉంచవచ్చు
        if (ownerUid == _currentUid || ownerUid.isEmpty) {
          validDocs.add(doc);
          continue;
        }

        // ఓనర్ ప్రైవేట్ అకౌంటా కాదా అని చెక్ చేయడం
        if (!userPrivateStatusCache.containsKey(ownerUid)) {
          var ownerDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(ownerUid)
              .get();
          if (ownerDoc.exists) {
            var ownerData = ownerDoc.data() as Map<String, dynamic>;
            bool isPrivate = ownerData['isPrivate'] ?? false;
            userPrivateStatusCache[ownerUid] = isPrivate;
          } else {
            userPrivateStatusCache[ownerUid] = false;
          }
        }

        bool isOwnerPrivate = userPrivateStatusCache[ownerUid] ?? false;

        // ఒకవేళ అకౌంట్ ప్రైవేట్ అయి, కరెంట్ యూజర్ గనుక వారిని ఫాలో కాకపోతే ఆ పోస్ట్ ఫీడ్‌లో చూపించకూడదు
        if (isOwnerPrivate && !_myFollowingList.contains(ownerUid)) {
          continue;
        }

        validDocs.add(doc);
      }

      List<DocumentSnapshot> unseenDocs = [];
      List<DocumentSnapshot> seenDocs = [];

      for (var doc in validDocs) {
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
          _allFeedItems = [...unseenDocs, ...seenDocs];
          _isLoading = false;
        });
        _preloadNextBatch(0, 10);
      }
    } catch (e) {
      String errStr = e.toString().toLowerCase();
      if (errStr.contains("failed-precondition") || errStr.contains("index")) {
        if (mounted)
          setState(() {
            _isIndexError = true;
            _isLoading = false;
          });
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _preloadNextBatch(int currentIndex, int limit) {
    if (_allFeedItems.isEmpty) return;

    for (int i = 1; i <= limit; i++) {
      int preloadIndex = (currentIndex + i) % _allFeedItems.length;

      if (!_preloadedIndices.contains(preloadIndex)) {
        _preloadedIndices.add(preloadIndex);
        var data = _allFeedItems[preloadIndex].data() as Map<String, dynamic>;

        String url = data['videoUrl'] ?? data['postUrl'] ?? '';
        if (url.isEmpty && (data['postUrls'] as List?)?.isNotEmpty == true) {
          url = data['postUrls'][0];
        }

        if (url.isNotEmpty && url.startsWith('http')) {
          DefaultCacheManager().downloadFile(url).then((_) {}).catchError((e) {
            debugPrint("Cache preload error: $e");
          });
        }
      }
    }
  }

  void _markPostAsSeen(String postId, Map<String, dynamic> data) {
    List viewers = data['viewers'] ?? data['seenBy'] ?? [];
    if (!viewers.contains(_currentUid)) {
      viewers.add(_currentUid);
      data['seenBy'] = viewers;

      FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .update({
            'seenBy': FieldValue.arrayUnion([_currentUid]),
            'viewers': FieldValue.arrayUnion([_currentUid]),
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _entitlementSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isIndexError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.orange,
              size: 60,
            ),
            const SizedBox(height: 15),
            const Text(
              "Firebase Index Required! ⚠️",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            ElevatedButton.icon(
              onPressed: _fetchFreshFeed,
              icon: const Icon(Icons.refresh),
              label: const Text("Refresh Now"),
            ),
          ],
        ),
      );
    }

    return _isLoading
        ? const Center(child: CupertinoActivityIndicator(radius: 15))
        : _allFeedItems.isEmpty
        ? const Center(child: Text('No posts found. 📸'))
        : RefreshIndicator(
            onRefresh: _fetchFreshFeed,
            color: Colors.blueAccent,
            backgroundColor: isDark ? Colors.grey[900] : Colors.white,
            strokeWidth: 3,
            child: ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                int safeIndex = index % _allFeedItems.length;
                var doc = _allFeedItems[safeIndex];
                var data = doc.data() as Map<String, dynamic>;

                if (index % 2 == 0) _preloadNextBatch(safeIndex, 5);

                Widget feedContentWidget = VisibilityDetector(
                  key: Key('feed_post_${doc.id}_$index'),
                  onVisibilityChanged: (info) {
                    if (info.visibleFraction > 0.6)
                      _markPostAsSeen(doc.id, data);
                  },
                  child: HomePostCard(postData: data, postId: doc.id),
                );

                List<Widget> columnChildren = [];
                if (index == 0) columnChildren.add(const SizedBox(height: 5));
                columnChildren.add(feedContentWidget);

                if (!_noAds && (index + 1) % 5 == 0) {
                  columnChildren.add(const MyNativeAdWidget());
                }

                if (index > 0 && index % 12 == 0) {
                  int adCount = index ~/ 12;
                  Widget suggestedBlock = adCount % 2 != 0
                      ? SuggestedFriendsWidget(isDark: isDark)
                      : SuggestedReelsWidget(isDark: isDark);

                  columnChildren.add(
                    VisibilityDetector(
                      key: Key('suggested_block_$index'),
                      onVisibilityChanged: (info) {
                        if (!_noAds &&
                            info.visibleFraction > 0.4 &&
                            !_interstitialTriggered.contains(index)) {
                          _interstitialTriggered.add(index);
                          AdHelper.showInterstitial();
                        }
                      },
                      child: suggestedBlock,
                    ),
                  );
                }

                return Column(children: columnChildren);
              },
            ),
          );
  }
}
