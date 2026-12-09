// lib/screens/profile/widgets/profile_sub_screens.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:video_player/video_player.dart';
import '../../home/widgets/home_post_card.dart';
import '../../home/widgets/home_reel_card.dart';

class SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar _tabBar;
  final Color bgColor;
  SliverAppBarDelegate(this._tabBar, this.bgColor);
  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(color: bgColor, child: _tabBar);
  @override
  bool shouldRebuild(SliverAppBarDelegate oldDelegate) => false;
}

class HighlightViewerScreen extends StatefulWidget {
  final List<dynamic> mediaUrls;
  const HighlightViewerScreen({super.key, required this.mediaUrls});
  @override
  State<HighlightViewerScreen> createState() => _HighlightViewerScreenState();
}

class _HighlightViewerScreenState extends State<HighlightViewerScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  VideoPlayerController? _videoController;
  bool _isVideo = false;

  @override
  void initState() {
    super.initState();
    _playMedia();
  }

  void _playMedia() {
    _videoController?.dispose();
    _videoController = null;
    _isVideo = false;
    String url = widget.mediaUrls[_currentIndex].toString();
    if (url.contains('.mp4') ||
        url.contains('story_videos') ||
        url.contains('reels') ||
        url.contains('video')) {
      _isVideo = true;
      _videoController = VideoPlayerController.networkUrl(Uri.parse(url))
        ..initialize().then((_) {
          if (mounted) {
            setState(() {});
            _videoController!.play();
            _videoController!.addListener(() {
              if (_videoController!.value.position >=
                  _videoController!.value.duration)
                _nextPage();
            });
          }
        });
    }
  }

  void _nextPage() {
    if (_currentIndex < widget.mediaUrls.length - 1) {
      setState(() {
        _currentIndex++;
        _playMedia();
      });
      _pageController.jumpToPage(_currentIndex);
    } else {
      Navigator.pop(context);
    }
  }

  void _previousPage() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _playMedia();
      });
      _pageController.jumpToPage(_currentIndex);
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onTapDown: (details) {
                double screenWidth = MediaQuery.of(context).size.width;
                if (details.globalPosition.dx < screenWidth / 3)
                  _previousPage();
                else
                  _nextPage();
              },
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.mediaUrls.length,
                itemBuilder: (context, index) {
                  if (_isVideo &&
                      _videoController != null &&
                      _videoController!.value.isInitialized) {
                    return Center(
                      child: AspectRatio(
                        aspectRatio: _videoController!.value.aspectRatio,
                        child: VideoPlayer(_videoController!),
                      ),
                    );
                  }
                  return Image.network(
                    widget.mediaUrls[index],
                    fit: BoxFit.contain,
                    errorBuilder: (c, e, s) => const Center(
                      child: Icon(
                        Icons.broken_image,
                        color: Colors.white,
                        size: 50,
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 20,
              right: 15,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              right: 60,
              child: Row(
                children: List.generate(
                  widget.mediaUrls.length,
                  (index) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      height: 3,
                      decoration: BoxDecoration(
                        color: _currentIndex >= index
                            ? Colors.white
                            : Colors.white.withAlpha(76),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScrollableFeedScreen extends StatefulWidget {
  final List<DocumentSnapshot> docs;
  final int initialIndex;
  final String title;
  final bool isReel;
  const ScrollableFeedScreen({
    super.key,
    required this.docs,
    required this.initialIndex,
    required this.title,
    this.isReel = false,
  });
  @override
  State<ScrollableFeedScreen> createState() => _ScrollableFeedScreenState();
}

class _ScrollableFeedScreenState extends State<ScrollableFeedScreen> {
  late PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: widget.isReel
          ? Colors.black
          : (isDark ? Colors.black : Colors.grey[200]),
      extendBodyBehindAppBar: widget.isReel,
      appBar: AppBar(
        backgroundColor: widget.isReel
            ? Colors.transparent
            : (isDark ? Colors.black : Colors.white),
        elevation: 0,
        iconTheme: IconThemeData(
          color: widget.isReel
              ? Colors.white
              : (isDark ? Colors.white : Colors.black),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            color: widget.isReel
                ? Colors.white
                : (isDark ? Colors.white : Colors.black),
            fontWeight: FontWeight.bold,
            fontSize: 18,
            shadows: widget.isReel
                ? [const Shadow(blurRadius: 4, color: Colors.black45)]
                : null,
          ),
        ),
      ),
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        controller: _pageController,
        itemCount: widget.docs.length,
        allowImplicitScrolling: false,
        onPageChanged: (index) => setState(() => _currentIndex = index),
        itemBuilder: (context, index) {
          var doc = widget.docs[index];
          var data = doc.data() as Map<String, dynamic>;
          bool isReelItem =
              widget.isReel ||
              data.containsKey('videoUrl') ||
              data['type'] == 'video' ||
              data['type'] == 'reel' ||
              data['isReel'] == true;
          if (isReelItem)
            return Container(
              color: Colors.black,
              child: HomeReelCard(
                reelData: data,
                reelId: doc.id,
                isActive: _currentIndex == index,
              ),
            );
          else
            return HomePostCard(
              postData: data,
              postId: doc.id,
              isActive: _currentIndex == index,
            );
        },
      ),
    );
  }
}
