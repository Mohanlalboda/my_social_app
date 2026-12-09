// lib/screens/profile/widgets/profile_components.dart

import 'package:flutter/material.dart';
import '../family_tree_screen.dart';

// 1. Profile Stats Column Widget (Posts, Followers, Following)
class ProfileStatColumn extends StatelessWidget {
  final String label;
  final String count;
  final Color textColor;
  final VoidCallback? onTap;

  const ProfileStatColumn({
    super.key,
    required this.label,
    required this.count,
    required this.textColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            count,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        ],
      ),
    );
  }
}

// 2. Family Tree Button
class FamilyTreeSection extends StatelessWidget {
  final String targetUid;
  final bool isDark;

  const FamilyTreeSection({
    super.key,
    required this.targetUid,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => FamilyTreeScreen(userId: targetUid)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade600, Colors.teal.shade500],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withAlpha(40),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.park_rounded, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "వంశవృక్షం",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    "Family Network",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white70, fontSize: 9.5),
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

// 3. Banjara Badge Button & Logic
class BanjaraBadgeWidget extends StatelessWidget {
  final int totalPoints;
  final bool isDark;

  const BanjaraBadgeWidget({
    super.key,
    required this.totalPoints,
    required this.isDark,
  });

  Map<String, dynamic> _getRankDetails(int points) {
    if (points >= 500)
      return {
        "name": "Banjara Legend 👑",
        "color": Colors.amber,
        "next": 500,
        "msg": "You are a true community legend!",
      };
    if (points >= 100)
      return {
        "name": "Banjara Warrior ⚔️",
        "color": Colors.orangeAccent,
        "next": 500,
        "msg": "Keep inspiring the community!",
      };
    if (points >= 30)
      return {
        "name": "Rising Banjara 🌟",
        "color": Colors.blueAccent,
        "next": 100,
        "msg": "You are growing fast!",
      };
    return {
      "name": "Banjara Explorer 🏕️",
      "color": Colors.green[500]!,
      "next": 30,
      "msg": "Your journey just began!",
    };
  }

  void _showBadgeInfoDialog(BuildContext context, int points, bool isDark) {
    var rank = _getRankDetails(points);
    double progress = points >= 500 ? 1.0 : (points / rank['next']);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Center(
          child: Text(
            "🏆 Banjara Badge & Rank",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.workspace_premium_rounded,
              size: 60,
              color: Colors.amber,
            ),
            const SizedBox(height: 10),
            Text(
              "Current Stage",
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
            Text(
              rank['name'],
              style: TextStyle(
                color: rank['color'],
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              rank['msg'],
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (points < 500) ...[
              LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey[300],
                color: rank['color'],
                minHeight: 8,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(height: 5),
              Text(
                "$points / ${rank['next']} Points to next rank",
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            const Divider(height: 30),
            const Text(
              "💡 How to earn points?",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(Icons.add_a_photo, size: 16, color: Colors.blueAccent),
                SizedBox(width: 8),
                Text("2 Points for every Post / Reel"),
              ],
            ),
            const SizedBox(height: 5),
            const Row(
              children: [
                Icon(Icons.person_add, size: 16, color: Colors.green),
                SizedBox(width: 8),
                Text("1 Point for every Follower"),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "Awesome! 🚀",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var rank = _getRankDetails(totalPoints);
    return GestureDetector(
      onTap: () => _showBadgeInfoDialog(context, totalPoints, isDark),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: (rank['color'] as Color).withAlpha(35),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: (rank['color'] as Color).withAlpha(100),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.military_tech_rounded, color: rank['color'], size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Banjara Badge",
                    style: TextStyle(
                      color: isDark ? Colors.white70 : Colors.black54,
                      fontSize: 9,
                    ),
                  ),
                  Text(
                    rank['name'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: isDark ? Colors.white : Colors.black87,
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
