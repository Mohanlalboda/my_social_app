// lib/screens/admin/admin_content_manager_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ContentManagerScreen extends StatelessWidget {
  const ContentManagerScreen({super.key});

  void _deleteContent(BuildContext context, String docId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Content? 🗑️"),
        content: const Text(
          "Are you sure you want to delete this content globally?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection('posts')
                  .doc(docId)
                  .delete();
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Deleted globally!"),
                    backgroundColor: Colors.red,
                  ),
                );
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("All Content"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          var posts = snapshot.data!.docs;

          return GridView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: posts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemBuilder: (context, index) {
              var post = posts[index].data() as Map<String, dynamic>;
              String postUrl =
                  (post['postUrls'] != null && post['postUrls'].isNotEmpty)
                  ? post['postUrls'][0]
                  : (post['postUrl'] ?? '');

              return Stack(
                fit: StackFit.expand,
                children: [
                  postUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: postUrl,
                          fit: BoxFit.cover,
                          errorWidget: (c, e, s) =>
                              const Icon(Icons.broken_image),
                        )
                      : Container(
                          color: Colors.grey.shade800,
                          child: const Icon(
                            Icons.text_fields,
                            color: Colors.white,
                          ),
                        ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: GestureDetector(
                      onTap: () => _deleteContent(context, posts[index].id),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.trash_fill,
                          color: Colors.redAccent,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
