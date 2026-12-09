// lib/screens/home/leaderboard_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../profile/profile_screen.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            CupertinoIcons.back,
            color: isDark ? Colors.white : Colors.black,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Top Creators 🏆",
          style: GoogleFonts.inter(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // 🌟 ఫైర్‌బేస్ నుండి అత్యధిక కాయిన్స్ ఉన్న టాప్ 50 యూజర్లని తెస్తున్నాం
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy('coins', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.amber),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No users found on Leaderboard."));
          }

          var users = snapshot.data!.docs;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 10,
                  ),
                  child: Column(
                    children: [
                      Text(
                        "Banjara Legends",
                        style: GoogleFonts.lobster(
                          fontSize: 28,
                          color: Colors.amber.shade700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        "Top coin earners in the community",
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 30),

                      // 🌟 Top 3 Podium UI
                      if (users.length >= 3)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _buildPodiumUser(
                              context,
                              users[1],
                              2,
                              100,
                              Colors.grey.shade400,
                              isDark,
                            ), // 2nd Place
                            _buildPodiumUser(
                              context,
                              users[0],
                              1,
                              130,
                              Colors.amber,
                              isDark,
                            ), // 1st Place
                            _buildPodiumUser(
                              context,
                              users[2],
                              3,
                              90,
                              Colors.brown.shade400,
                              isDark,
                            ), // 3rd Place
                          ],
                        )
                      else if (users.isNotEmpty)
                        // 3 కంటే తక్కువ మంది ఉంటే కేవలం వాళ్లనే చూపిస్తాం
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: users
                              .map(
                                (u) => _buildPodiumUser(
                                  context,
                                  u,
                                  users.indexOf(u) + 1,
                                  100,
                                  Colors.amber,
                                  isDark,
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
                ),
              ),

              // 🌟 4th Place to 50th Place List
              if (users.length > 3)
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    int rank = index + 4; // 4th Rank నుంచి స్టార్ట్ అవుతుంది
                    var userData =
                        users[index + 3].data() as Map<String, dynamic>;
                    return _buildLeaderboardTile(
                      context,
                      userData,
                      rank,
                      users[index + 3].id,
                      isDark,
                    );
                  }, childCount: users.length - 3),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  // 🏆 Top 3 Podium Builder
  Widget _buildPodiumUser(
    BuildContext context,
    DocumentSnapshot doc,
    int rank,
    double size,
    Color color,
    bool isDark,
  ) {
    var data = doc.data() as Map<String, dynamic>;
    String pic = data['profilePic'] ?? '';
    String username = data['username'] ?? 'User';
    double coins = (data['coins'] ?? 0.0).toDouble();

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfileScreen(userId: doc.id)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          children: [
            if (rank == 1) const Text("👑", style: TextStyle(fontSize: 35)),
            Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: CircleAvatar(
                    radius: size / 2.5,
                    backgroundColor: isDark
                        ? Colors.grey[900]
                        : Colors.grey[300],
                    backgroundImage: CachedNetworkImageProvider(
                      pic.isNotEmpty
                          ? pic
                          : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? Colors.black : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    "$rank",
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: size,
              child: Text(
                username,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: rank == 1 ? 16 : 14,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("🪙", style: TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                Text(
                  coins.toStringAsFixed(1),
                  style: GoogleFonts.inter(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 📝 4th to 50th List Tile Builder
  Widget _buildLeaderboardTile(
    BuildContext context,
    Map<String, dynamic> data,
    int rank,
    String uid,
    bool isDark,
  ) {
    String pic = data['profilePic'] ?? '';
    String username = data['username'] ?? 'User';
    String village = data['village'] ?? '';
    double coins = (data['coins'] ?? 0.0).toDouble();

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfileScreen(userId: uid)),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey.shade900 : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            // Rank Number
            SizedBox(
              width: 30,
              child: Text(
                "#$rank",
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.grey.shade500,
                ),
              ),
            ),

            // Profile Pic
            CircleAvatar(
              radius: 24,
              backgroundColor: isDark ? Colors.black : Colors.grey.shade200,
              backgroundImage: CachedNetworkImageProvider(
                pic.isNotEmpty
                    ? pic
                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
              ),
            ),
            const SizedBox(width: 15),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      if (data['isVerified'] == true) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified,
                          color: Colors.blueAccent,
                          size: 14,
                        ),
                      ],
                    ],
                  ),
                  if (village.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      village,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Coins Info
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Text("🪙", style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 5),
                  Text(
                    coins.toStringAsFixed(1),
                    style: GoogleFonts.inter(
                      color: Colors.amber.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
