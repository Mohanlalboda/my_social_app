// lib/screens/search/explore_feed_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import '../home/widgets/home_reel_card.dart';
import '../home/widgets/home_post_card.dart';
import '../../helpers/ad_helper.dart';
import '../../widgets/my_native_ad_widget.dart';

class ExploreFeedScreen extends StatefulWidget {
  final List<dynamic> allDocs;
  final int initialIndex;
  final Future<List<dynamic>> Function()? onLoadMore;

  const ExploreFeedScreen({
    super.key,
    required this.allDocs,
    required this.initialIndex,
    this.onLoadMore,
  });

  @override
  State<ExploreFeedScreen> createState() => _ExploreFeedScreenState();
}

class _ExploreFeedScreenState extends State<ExploreFeedScreen> {
  late PageController _pageController;
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  final Set<int> _shownInterstitialIndices = {};

  List<dynamic> _localDocs = [];
  bool _isLoadingMore = false;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _localDocs = List.from(widget.allDocs);
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    AdHelper.loadInterstitial();
    _updateViewCount(widget.initialIndex);
  }

  void _updateViewCount(int index) {
    if (_localDocs.isEmpty) return;
    int safeIndex = index % _localDocs.length;

    var item = _localDocs[safeIndex];
    Map<String, dynamic> docData;
    String docId = '';

    if (item is DocumentSnapshot) {
      docData = item.data() as Map<String, dynamic>;
      docId = item.id;
    } else {
      docData = item as Map<String, dynamic>;
      docId = docData['id'] ?? docData['postId'] ?? '';
    }
    if (docId.isEmpty) return;

    bool isReelItem =
        docData['isReel'] == true ||
        docData['type'] == 'video' ||
        docData['type'] == 'reel' ||
        docData.containsKey('videoUrl');
    String collection = isReelItem ? 'reels' : 'posts';

    FirebaseFirestore.instance
        .collection(collection)
        .doc(docId)
        .update({
          'viewedBy': FieldValue.arrayUnion([_currentUid]),
        })
        .catchError((e) => debugPrint("Error updating seen: $e"));
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        title: Text(
          'Explore',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: textColor,
          ),
        ),
        centerTitle: true,
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Icon(CupertinoIcons.back, color: textColor, size: 28),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withValues(alpha: 0.1),
            height: 1.0,
          ),
        ),
      ),
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        controller: _pageController,
        onPageChanged: (index) async {
          if (!mounted) return;
          setState(() => _currentIndex = index);
          _updateViewCount(index);

          if (index > 0 &&
              index % 12 == 0 &&
              !_shownInterstitialIndices.contains(index)) {
            _shownInterstitialIndices.add(index);
            AdHelper.showInterstitial();
            AdHelper.loadInterstitial();
          }

          if (index >= _localDocs.length - 3 &&
              !_isLoadingMore &&
              widget.onLoadMore != null) {
            _isLoadingMore = true;
            List<dynamic> newItems = await widget.onLoadMore!();
            if (newItems.isNotEmpty && mounted) {
              setState(() {
                for (var item in newItems) {
                  String newId = (item is DocumentSnapshot)
                      ? item.id
                      : (item['id'] ?? '');
                  if (!_localDocs.any((existing) {
                    String existingId = (existing is DocumentSnapshot)
                        ? existing.id
                        : (existing['id'] ?? '');
                    return existingId == newId;
                  })) {
                    _localDocs.add(item);
                  }
                }
              });
            }
            _isLoadingMore = false;
          }
        },
        itemBuilder: (context, index) {
          if (_localDocs.isEmpty) return const SizedBox();

          int safeIndex = index % _localDocs.length;
          var item = _localDocs[safeIndex];
          Map<String, dynamic> data;
          String docId = '';

          if (item is DocumentSnapshot) {
            data = item.data() as Map<String, dynamic>;
            docId = item.id;
          } else {
            data = item as Map<String, dynamic>;
            docId = data['id'] ?? data['postId'] ?? '';
          }

          bool isReelItem =
              data['isReel'] == true ||
              data['type'] == 'video' ||
              data['type'] == 'reel' ||
              data.containsKey('videoUrl');

          Widget itemWidget;

          if (isReelItem) {
            itemWidget = Container(
              color: Colors.black,
              child: HomeReelCard(
                reelData: data,
                reelId: docId,
                isActive: _currentIndex == index,
              ),
            );
          } else {
            itemWidget = SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: HomePostCard(postData: data, postId: docId),
            );
          }

          if (index > 0 && index % 5 == 0) {
            return Column(
              children: [
                Expanded(child: itemWidget),
                const MyNativeAdWidget(),
              ],
            );
          }

          return itemWidget;
        },
      ),
    );
  }
}
