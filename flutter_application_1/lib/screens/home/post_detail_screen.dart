// lib/screens/home/post_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 THE FIX: iOS Icons
import 'package:cloud_firestore/cloud_firestore.dart';

import 'widgets/home_post_card.dart';
import 'widgets/home_reel_card.dart';

class PostDetailScreen extends StatelessWidget {
  final String postId;
  final String type; // 'post', 'reel', 'audio'

  const PostDetailScreen({super.key, required this.postId, required this.type});

  @override
  Widget build(BuildContext context) {
    String collectionName = type == 'reel' ? 'reels' : 'posts';

    return Scaffold(
      backgroundColor: Colors.black, // ఫుల్ స్క్రీన్ వ్యూ కోసం
      body: Stack(
        children: [
          FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance
                .collection(collectionName)
                .doc(postId)
                .get(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CupertinoActivityIndicator(color: Colors.white),
                );
              }

              if (!snapshot.hasData || !snapshot.data!.exists) {
                return const Center(
                  child: Text(
                    "Post is no longer available. 🏜️",
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                );
              }

              var data = snapshot.data!.data() as Map<String, dynamic>;

              if (type == 'reel') {
                return HomeReelCard(
                  reelData: data,
                  reelId: postId,
                  isActive: true,
                );
              } else {
                return HomePostCard(
                  postData: data,
                  postId: postId,
                  isActive: true,
                );
              }
            },
          ),

          // 🌟 2. iOS Style Back Button (Top Left)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 16,
            child: GestureDetector(
              onTap: () {
                if (Navigator.canPop(context)) Navigator.pop(context);
              },
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(
                    alpha: 0.5,
                  ), // 🌟 Glassmorphism
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.back,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
