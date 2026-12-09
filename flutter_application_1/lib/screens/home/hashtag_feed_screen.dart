// lib/screens/home/hashtag_feed_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/post_card.dart';
import '../../models/post_model.dart';

class HashtagFeedScreen extends StatefulWidget {
  final String hashtag;
  const HashtagFeedScreen({super.key, required this.hashtag});

  @override
  State<HashtagFeedScreen> createState() => _HashtagFeedScreenState();
}

class _HashtagFeedScreenState extends State<HashtagFeedScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? const Color(0xFF000000) : Colors.white;
    final String cleanHashtag = widget.hashtag.toLowerCase().trim();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          widget.hashtag,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: textColor,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: textColor,
          indicatorWeight: 1.5,
          labelColor: textColor,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(icon: Icon(CupertinoIcons.square_grid_2x2, size: 26)),
            Tab(icon: Icon(CupertinoIcons.play_rectangle, size: 26)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 🌟 TAB 1: POSTS
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('posts')
                .where('hashtags', arrayContains: cleanHashtag)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CupertinoActivityIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Text(
                    'No posts found.',
                    style: GoogleFonts.inter(
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }

              return GridView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(1), // 🌟 Insta Spacing
                itemCount: snapshot.data!.docs.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 1,
                  mainAxisSpacing: 1, // 🌟 Insta Spacing
                ),
                itemBuilder: (context, index) {
                  PostModel post = PostModel.fromSnap(
                    snapshot.data!.docs[index],
                  );
                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              backgroundColor: bgColor,
                              iconTheme: IconThemeData(color: textColor),
                              title: Text(
                                'Post',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              elevation: 0,
                            ),
                            body: SingleChildScrollView(
                              child: PostCard(post: post),
                            ),
                          ),
                        ),
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl: post.postUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: isDark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: isDark
                            ? Colors.grey.shade900
                            : Colors.grey.shade200,
                        child: const Icon(
                          CupertinoIcons.exclamationmark_triangle,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),

          // 🌟 TAB 2: REELS
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('reels')
                .where('hashtags', arrayContains: cleanHashtag)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CupertinoActivityIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Text(
                    'No reels found.',
                    style: GoogleFonts.inter(
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }

              return GridView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(1),
                itemCount: snapshot.data!.docs.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 1,
                  mainAxisSpacing: 1,
                  childAspectRatio: 0.56,
                ),
                itemBuilder: (context, index) {
                  var reelData =
                      snapshot.data!.docs[index].data() as Map<String, dynamic>;
                  String thumbUrl =
                      reelData['thumbnailUrl'] ?? reelData['coverUrl'] ?? '';

                  return Container(
                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                    child: thumbUrl.isNotEmpty
                        ? Image.network(thumbUrl, fit: BoxFit.cover)
                        : const Center(
                            child: Icon(
                              CupertinoIcons.play_circle,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
