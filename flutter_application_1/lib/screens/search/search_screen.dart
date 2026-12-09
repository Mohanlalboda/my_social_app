// lib/screens/search/search_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../profile/profile_screen.dart';
import 'explore_feed_screen.dart';

class TrendingCache {
  static List<Map<String, dynamic>> cachedTrendingContent = [];
  static DateTime? lastFetchTime;
  static DocumentSnapshot? lastPostDoc;
  static DocumentSnapshot? lastReelDoc;
  static bool hasMoreData = true;
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _searchQuery = "";
  bool _isSearching = false;
  List<Map<String, dynamic>> _trendingContent = [];
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;

  final int _initialLimit = 100;
  final int _moreLimit = 30;
  final ScrollController _scrollController = ScrollController();
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _checkAndFetchData();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !_isLoadingMore &&
          TrendingCache.hasMoreData) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _fetchMoreData();
        });
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _checkAndFetchData({bool forceRefresh = false}) {
    if (!forceRefresh &&
        TrendingCache.cachedTrendingContent.isNotEmpty &&
        TrendingCache.lastFetchTime != null) {
      if (DateTime.now().difference(TrendingCache.lastFetchTime!).inHours < 1) {
        if (mounted) {
          setState(() {
            _trendingContent = List.from(TrendingCache.cachedTrendingContent);
            _isInitialLoading = false;
          });
        }
        return;
      }
    }
    _fetchInitialData();
  }

  double _calculateTrendingScore(Map<String, dynamic> data) {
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
      if (diff.inHours < 24)
        score += 100.0;
      else if (diff.inDays < 3)
        score += 50.0;
      else if (diff.inDays < 7)
        score += 20.0;
    }

    List viewers = data['viewers'] ?? data['seenBy'] ?? [];
    if (viewers.contains(_currentUid)) {
      score -= 500.0;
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

  void _sortContent(List<Map<String, dynamic>> content) {
    content.sort((a, b) {
      double scoreA = _calculateTrendingScore(a);
      double scoreB = _calculateTrendingScore(b);
      return scoreB.compareTo(scoreA);
    });
  }

  Future<void> _fetchInitialData() async {
    if (!mounted) return;
    setState(() => _isInitialLoading = true);
    TrendingCache.cachedTrendingContent.clear();
    TrendingCache.lastPostDoc = null;
    TrendingCache.lastReelDoc = null;
    TrendingCache.hasMoreData = true;

    try {
      var postsSnap = await FirebaseFirestore.instance
          .collection('posts')
          .orderBy('timestamp', descending: true)
          .limit(_initialLimit)
          .get();
      var reelsSnap = await FirebaseFirestore.instance
          .collection('reels')
          .orderBy('timestamp', descending: true)
          .limit(_initialLimit)
          .get();

      if (postsSnap.docs.isNotEmpty)
        TrendingCache.lastPostDoc = postsSnap.docs.last;
      if (reelsSnap.docs.isNotEmpty)
        TrendingCache.lastReelDoc = reelsSnap.docs.last;

      List<Map<String, dynamic>> allContent = [];
      for (var doc in postsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        data['id'] = doc.id;
        data['collectionType'] = 'post';
        if (!data.containsKey('postUrls') &&
            !data.containsKey('postUrl') &&
            !data.containsKey('postData'))
          continue;
        allContent.add(data);
      }
      for (var doc in reelsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        data['id'] = doc.id;
        data['collectionType'] = 'reel';
        allContent.add(data);
      }

      _sortContent(allContent);
      TrendingCache.cachedTrendingContent = allContent;
      TrendingCache.lastFetchTime = DateTime.now();

      if (mounted) {
        setState(() {
          _trendingContent = List.from(TrendingCache.cachedTrendingContent);
          _isInitialLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isInitialLoading = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchMoreData() async {
    if (_isLoadingMore || !TrendingCache.hasMoreData || !mounted) return [];
    setState(() => _isLoadingMore = true);
    try {
      var postsQuery = FirebaseFirestore.instance
          .collection('posts')
          .orderBy('timestamp', descending: true)
          .limit(_moreLimit);
      if (TrendingCache.lastPostDoc != null)
        postsQuery = postsQuery.startAfterDocument(TrendingCache.lastPostDoc!);

      var reelsQuery = FirebaseFirestore.instance
          .collection('reels')
          .orderBy('timestamp', descending: true)
          .limit(_moreLimit);
      if (TrendingCache.lastReelDoc != null)
        reelsQuery = reelsQuery.startAfterDocument(TrendingCache.lastReelDoc!);

      var postsSnap = await postsQuery.get();
      var reelsSnap = await reelsQuery.get();

      if (postsSnap.docs.isEmpty && reelsSnap.docs.isEmpty) {
        TrendingCache.hasMoreData = false;
        if (mounted) setState(() => _isLoadingMore = false);
        return [];
      }
      if (postsSnap.docs.isNotEmpty)
        TrendingCache.lastPostDoc = postsSnap.docs.last;
      if (reelsSnap.docs.isNotEmpty)
        TrendingCache.lastReelDoc = reelsSnap.docs.last;

      List<Map<String, dynamic>> newContent = [];
      for (var doc in postsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        data['id'] = doc.id;
        data['collectionType'] = 'post';
        if (!data.containsKey('postUrls') &&
            !data.containsKey('postUrl') &&
            !data.containsKey('postData'))
          continue;
        newContent.add(data);
      }
      for (var doc in reelsSnap.docs) {
        var data = Map<String, dynamic>.from(doc.data() as dynamic);
        data['id'] = doc.id;
        data['collectionType'] = 'reel';
        newContent.add(data);
      }
      _sortContent(newContent);

      for (var item in newContent) {
        if (!TrendingCache.cachedTrendingContent.any(
          (existing) => existing['id'] == item['id'],
        )) {
          TrendingCache.cachedTrendingContent.add(item);
        }
      }
      if (mounted) {
        setState(() {
          _trendingContent = List.from(TrendingCache.cachedTrendingContent);
          _isLoadingMore = false;
        });
      }
      return newContent;
    } catch (e) {
      if (mounted) setState(() => _isLoadingMore = false);
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.grey.shade200;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        titleSpacing: 0,
        title: Container(
          height: 38,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TextField(
            style: GoogleFonts.inter(color: textColor, fontSize: 15),
            onChanged: (value) {
              setState(() {
                _searchQuery = value.toLowerCase();
                _isSearching = value.isNotEmpty;
              });
            },
            decoration: InputDecoration(
              hintText: "Search",
              hintStyle: GoogleFonts.inter(
                color: Colors.grey.shade500,
                fontSize: 15,
              ),
              border: InputBorder.none,
              prefixIcon: Icon(
                CupertinoIcons.search,
                color: Colors.grey.shade500,
                size: 20,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
      ),
      body: _isSearching
          ? _buildUserSearchResults(isDark)
          : _buildTrendingGrid(isDark),
    );
  }

  Widget _buildUserSearchResults(bool isDark) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CupertinoActivityIndicator());
        var filteredUsers = snapshot.data!.docs.where((doc) {
          var data = doc.data() as Map<String, dynamic>;
          String name = (data['username'] ?? "").toLowerCase();
          return name.contains(_searchQuery);
        }).toList();
        if (filteredUsers.isEmpty)
          return Center(
            child: Text(
              "No users found",
              style: GoogleFonts.inter(color: Colors.grey),
            ),
          );
        return ListView.builder(
          itemCount: filteredUsers.length,
          itemBuilder: (context, index) {
            var user = filteredUsers[index].data() as Map<String, dynamic>;
            String username = user['username'] ?? "User";
            bool isVerified = user['isVerified'] == true; // 🌟 బ్లూ టిక్ చెక్

            return ListTile(
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: Colors.grey.shade200,
                backgroundImage: CachedNetworkImageProvider(
                  user['profilePic'] ??
                      'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                ),
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      username,
                      style: GoogleFonts.inter(
                        color: isDark ? Colors.white : Colors.black,
                        fontWeight: FontWeight.w600,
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
              subtitle: Text(
                user['gothra'] ?? "",
                style: GoogleFonts.inter(color: Colors.grey, fontSize: 13),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ProfileScreen(userId: filteredUsers[index].id),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTrendingGrid(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _isInitialLoading
              ? const Center(
                  child: CupertinoActivityIndicator(color: Colors.blueAccent),
                )
              : _trendingContent.isEmpty
              ? Center(
                  child: Text(
                    "No trending content yet.",
                    style: GoogleFonts.inter(color: Colors.grey),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () async => _checkAndFetchData(forceRefresh: true),
                  color: Colors.blueAccent,
                  backgroundColor: isDark
                      ? const Color(0xFF1C1C1E)
                      : Colors.white,
                  child: GridView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 2),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 1.5,
                          mainAxisSpacing: 1.5,
                          childAspectRatio: 1,
                        ),
                    itemCount: _trendingContent.length,
                    itemBuilder: (context, index) {
                      var data = _trendingContent[index];
                      bool isVideo =
                          data['isReel'] == true ||
                          data['type'] == 'video' ||
                          data['type'] == 'reel' ||
                          data.containsKey('videoUrl');
                      String type = data['type'] ?? (isVideo ? 'reel' : 'post');
                      String postUrl = '';
                      List mediaList =
                          data['postUrls'] ?? data['postData'] ?? [];
                      if (mediaList.isNotEmpty) {
                        postUrl = mediaList[0];
                      } else {
                        postUrl = data['postUrl'] ?? data['videoUrl'] ?? '';
                      }
                      String profilePic =
                          data['profilePic'] ??
                          'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png';
                      bool isAudio =
                          type == 'audio' ||
                          postUrl.contains('.m4a') ||
                          postUrl.contains('.mp3');

                      int totalScore =
                          ((data['likes'] as List?)?.length ?? 0) +
                          ((data['viewers'] as List?)?.length ?? 0);
                      String thumbUrl =
                          data['thumbnailUrl'] ?? data['coverUrl'] ?? '';

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExploreFeedScreen(
                                allDocs: _trendingContent,
                                initialIndex: index,
                                onLoadMore: () async => await _fetchMoreData(),
                              ),
                            ),
                          );
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              color: isDark
                                  ? Colors.grey[900]
                                  : Colors.grey[300],
                              child: isVideo
                                  ? GridVideoItem(
                                      videoUrl: postUrl,
                                      thumbnailUrl: thumbUrl,
                                    )
                                  : isAudio
                                  ? GridAudioItem(
                                      audioUrl: postUrl,
                                      profilePic: profilePic,
                                    )
                                  : (postUrl.isNotEmpty)
                                  ? CachedNetworkImage(
                                      imageUrl: postUrl,
                                      fit: BoxFit.cover,
                                      errorWidget: (context, url, error) =>
                                          const Icon(
                                            CupertinoIcons
                                                .exclamationmark_triangle,
                                            color: Colors.grey,
                                          ),
                                      placeholder: (context, url) => Container(
                                        color: isDark
                                            ? Colors.grey.shade900
                                            : Colors.grey.shade200,
                                      ),
                                    )
                                  : const Icon(
                                      CupertinoIcons.photo,
                                      color: Colors.grey,
                                    ),
                            ),
                            if (!isVideo &&
                                !isAudio &&
                                data['postUrls'] != null &&
                                (data['postUrls'] as List).length > 1)
                              const Positioned(
                                top: 8,
                                right: 8,
                                child: Icon(
                                  CupertinoIcons.square_on_square,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),

                            Positioned(
                              bottom: 8,
                              left: 8,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 5,
                                    sigmaY: 5,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          CupertinoIcons.play_arrow_solid,
                                          color: Colors.white,
                                          size: 12,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "$totalScore",
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
        if (_isLoadingMore)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(child: CupertinoActivityIndicator()),
          ),
      ],
    );
  }
}

class GridVideoItem extends StatefulWidget {
  final String videoUrl;
  final String thumbnailUrl;
  const GridVideoItem({
    super.key,
    required this.videoUrl,
    required this.thumbnailUrl,
  });
  @override
  State<GridVideoItem> createState() => _GridVideoItemState();
}

class _GridVideoItemState extends State<GridVideoItem> {
  VideoPlayerController? _controller;
  @override
  void initState() {
    super.initState();
    if (widget.videoUrl.isNotEmpty) {
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
        ..initialize()
            .then((_) {
              _controller!.setVolume(0.0);
              _controller!.setLooping(true);
              if (mounted) {
                setState(() {});
                _controller!.play();
              }
            })
            .catchError((e) {});
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.thumbnailUrl.isNotEmpty)
          CachedNetworkImage(imageUrl: widget.thumbnailUrl, fit: BoxFit.cover),
        if (_controller != null && _controller!.value.isInitialized)
          ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            ),
          )
        else
          Container(color: Colors.black.withValues(alpha: 0.3)),
      ],
    );
  }
}

class GridAudioItem extends StatefulWidget {
  final String audioUrl;
  final String profilePic;
  const GridAudioItem({
    super.key,
    required this.audioUrl,
    required this.profilePic,
  });
  @override
  State<GridAudioItem> createState() => _GridAudioItemState();
}

class _GridAudioItemState extends State<GridAudioItem> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  @override
  void initState() {
    super.initState();
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        CachedNetworkImage(
          imageUrl: widget.profilePic,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        ),
        Container(color: Colors.black.withValues(alpha: 0.5)),
        GestureDetector(
          onTap: () async {
            if (_isPlaying)
              await _audioPlayer.pause();
            else
              await _audioPlayer.play(UrlSource(widget.audioUrl));
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
              color: Colors.white,
              size: 28,
            ),
          ),
        ),
      ],
    );
  }
}
