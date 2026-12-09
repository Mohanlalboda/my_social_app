// lib/screens/home/widgets/suggested_friends_widget.dart

import 'dart:math'; // 🌟 NEW: షఫిల్ చేయడానికి
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../profile/profile_screen.dart';

class SuggestedFriendsWidget extends StatelessWidget {
  final bool isDark;
  const SuggestedFriendsWidget({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final String currentUid = FirebaseAuth.instance.currentUser!.uid;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.black : Colors.grey.shade50,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: isDark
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
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Suggested for you",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: textColor,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          AllSuggestedFriendsScreen(currentUid: currentUid),
                    ),
                  ),
                  child: Text(
                    "See All",
                    style: GoogleFonts.inter(
                      color: Colors.blueAccent,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 230,
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .snapshots(),
              builder: (context, mySnap) {
                if (!mySnap.hasData) return const SizedBox();
                var myData = mySnap.data!.data() as Map<String, dynamic>? ?? {};
                List myFollowing = myData['following'] ?? [];

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .limit(50) // 🌟 ఎక్కువ మందిని తెచ్చుకుని ఫిల్టర్ చేద్దాం
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData)
                      return const Center(child: CupertinoActivityIndicator());

                    var usersList = snapshot.data!.docs
                        .where(
                          (doc) =>
                              doc.id != currentUid &&
                              !myFollowing.contains(doc.id),
                        )
                        .toList();

                    if (usersList.isEmpty) return const SizedBox();

                    // 🌟 THE FIX: Mutual Friends లాజిక్ & Sorting
                    usersList.sort((a, b) {
                      var aData = a.data() as Map<String, dynamic>;
                      var bData = b.data() as Map<String, dynamic>;
                      
                      List aFollowers = aData['followers'] ?? [];
                      List bFollowers = bData['followers'] ?? [];
                      
                      int aMutual = myFollowing.where((id) => aFollowers.contains(id)).length;
                      int bMutual = myFollowing.where((id) => bFollowers.contains(id)).length;
                      
                      return bMutual.compareTo(aMutual); // Descending order
                    });

                    // 🌟 THE FIX: ఎక్కువ మ్యూచువల్ ఉన్న టాప్ 20 మందిని తీసుకుని, వాళ్ళని షఫిల్ చేసి 10 మందిని చూపిస్తాం
                    var topUsers = usersList.take(20).toList();
                    topUsers.shuffle(Random());
                    var displayUsers = topUsers.take(10).toList();

                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: displayUsers.length,
                      itemBuilder: (context, index) {
                        var userData =
                            displayUsers[index].data() as Map<String, dynamic>;
                        String targetUid = displayUsers[index].id;
                        List targetFollowers = userData['followers'] ?? [];
                        int mutualCount = myFollowing
                            .where((id) => targetFollowers.contains(id))
                            .length;

                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(userId: targetUid),
                            ),
                          ),
                          child: Container(
                            width: 145,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.3 : 0.06,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircleAvatar(
                                  radius: 40,
                                  backgroundImage: CachedNetworkImageProvider(
                                    userData['profilePic'] ??
                                        'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  userData['username'] ?? 'User',
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: textColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  mutualCount > 0
                                      ? "$mutualCount mutual friends"
                                      : "Suggested for you",
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                ),
                                const Spacer(),
                                SizedBox(
                                  width: double.infinity,
                                  height: 34,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blueAccent,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () async {
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(currentUid)
                                          .update({
                                            'following': FieldValue.arrayUnion([
                                              targetUid,
                                            ]),
                                          });
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(targetUid)
                                          .update({
                                            'followers': FieldValue.arrayUnion([
                                              currentUid,
                                            ]),
                                          });
                                    },
                                    child: const Text(
                                      "Follow",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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

// 🌟 See All Screen (All Suggested Friends)
class AllSuggestedFriendsScreen extends StatefulWidget {
  final String currentUid;
  const AllSuggestedFriendsScreen({super.key, required this.currentUid});
  @override
  State<AllSuggestedFriendsScreen> createState() =>
      _AllSuggestedFriendsScreenState();
}

class _AllSuggestedFriendsScreenState extends State<AllSuggestedFriendsScreen> {
  final Set<String> _hiddenUsers = {};
  String _searchQuery = "";
  List _myFollowing = [];

  @override
  void initState() {
    super.initState();
    FirebaseFirestore.instance
        .collection('users')
        .doc(widget.currentUid)
        .get()
        .then((doc) {
          if (doc.exists && mounted)
            setState(() => _myFollowing = doc.data()?['following'] ?? []);
        });
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color bgColor = isDark ? const Color(0xFF000000) : Colors.white;
    Color textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        iconTheme: IconThemeData(color: textColor),
        elevation: 0,
        title: Text(
          "Discover people",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: textColor,
            fontSize: 18,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase().trim()),
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: "Search users...",
                hintStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(
                  CupertinoIcons.search,
                  color: Colors.grey,
                  size: 20,
                ),
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1C1C1E)
                    : Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CupertinoActivityIndicator());
                var filteredUsers = snapshot.data!.docs.where((doc) {
                  if (doc.id == widget.currentUid ||
                      _hiddenUsers.contains(doc.id) ||
                      _myFollowing.contains(doc.id))
                    return false;
                  String username =
                      ((doc.data() as Map<String, dynamic>)['username'] ?? "")
                          .toString()
                          .toLowerCase();
                  if (_searchQuery.isNotEmpty &&
                      !username.contains(_searchQuery))
                    return false;
                  return true;
                }).toList();

                if (filteredUsers.isEmpty) {
                  return const Center(
                    child: Text(
                      "No users found",
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

                return ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                      child: Text(
                        "Suggested for you",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: textColor,
                        ),
                      ),
                    ),
                    ...filteredUsers.map((doc) {
                      var userData = doc.data() as Map<String, dynamic>;
                      String targetUid = doc.id;
                      List targetFollowers = userData['followers'] ?? [];
                      int mutualCount = _myFollowing
                          .where((id) => targetFollowers.contains(id))
                          .length;
                      String subtitle = mutualCount > 0
                          ? "$mutualCount mutual friends"
                          : "Suggested for you";

                      return ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProfileScreen(userId: targetUid),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          radius: 26,
                          backgroundImage: CachedNetworkImageProvider(
                            userData['profilePic'] ??
                                'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                          ),
                        ),
                        title: Text(
                          userData['username'] ?? 'User',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            color: textColor,
                            fontSize: 14.5,
                          ),
                        ),
                        subtitle: Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 32,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blueAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  elevation: 0,
                                ),
                                onPressed: () {
                                  FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(widget.currentUid)
                                      .update({
                                        'following': FieldValue.arrayUnion([
                                          targetUid,
                                        ]),
                                      });
                                  FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(targetUid)
                                      .update({
                                        'followers': FieldValue.arrayUnion([
                                          widget.currentUid,
                                        ]),
                                      });
                                  setState(() => _hiddenUsers.add(targetUid));
                                },
                                child: const Text(
                                  "Follow",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _hiddenUsers.add(targetUid)),
                              child: Padding(
                                padding: const EdgeInsets.all(5.0),
                                child: Icon(
                                  CupertinoIcons.multiply,
                                  color: Colors.grey.shade400,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}