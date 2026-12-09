// lib/screens/admin/admin_reports_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../home/post_detail_screen.dart';

class ReportsManagerScreen extends StatelessWidget {
  const ReportsManagerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("Smart Reports"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('reports')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.checkmark_shield_fill,
                    size: 60,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Community is clean 🌟",
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var rData =
                  snapshot.data!.docs[index].data() as Map<String, dynamic>;
              String reportId = snapshot.data!.docs[index].id;
              String postId = rData['postId'] ?? '';
              String type = rData['type'] ?? 'post';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade900 : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange.withAlpha(50)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "⚠️ Content Reported",
                          style: TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            if (postId.isNotEmpty)
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PostDetailScreen(
                                    postId: postId,
                                    type: type,
                                  ),
                                ),
                              );
                          },
                          icon: const Icon(Icons.visibility, size: 14),
                          label: const Text(
                            "View Content",
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      "Reason: ${rData['reason']}",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    if (rData['reportedText'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          "Text: \"${rData['reportedText']}\"",
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ActionChip(
                          label: const Text(
                            "Dismiss",
                            style: TextStyle(color: Colors.white),
                          ),
                          backgroundColor: Colors.grey,
                          onPressed: () => FirebaseFirestore.instance
                              .collection('reports')
                              .doc(reportId)
                              .delete(),
                        ),
                        ActionChip(
                          label: const Text(
                            "Delete Content",
                            style: TextStyle(color: Colors.white),
                          ),
                          backgroundColor: Colors.redAccent,
                          onPressed: () async {
                            if (postId.isNotEmpty)
                              await FirebaseFirestore.instance
                                  .collection('${type}s')
                                  .doc(postId)
                                  .delete();
                            await FirebaseFirestore.instance
                                .collection('reports')
                                .doc(reportId)
                                .delete();
                            if (context.mounted)
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Content Deleted!"),
                                ),
                              );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
