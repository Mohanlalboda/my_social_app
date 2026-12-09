// lib/screens/communities/communities_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../chat/group_chat_room_screen.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  final List<Map<String, dynamic>> communityGroups = [
    {
      "id": "notice_board",
      "name": "Notice Board",
      "desc": "Official updates from Village Panchayat",
      "color": Colors.orangeAccent,
      "icon": CupertinoIcons.speaker_2_fill,
    },
    {
      "id": "youth_club",
      "name": "Youth Association",
      "desc": "Discussions, events & sports",
      "color": Colors.blueAccent,
      "icon": CupertinoIcons.sportscourt_fill,
    },
    {
      "id": "jobs_alerts",
      "name": "Jobs & Opportunities",
      "desc": "Local job alerts and career help",
      "color": Colors.green,
      "icon": CupertinoIcons.briefcase_fill,
    },
    {
      "id": "women_group",
      "name": "Women Empowerment",
      "desc": "Welfare, self-help groups & discussions",
      "color": Colors.pinkAccent,
      "icon": CupertinoIcons.person_2_fill,
    },
    {
      "id": "festivals",
      "name": "Festivals & Events",
      "desc": "Temple festivals, Jataras and celebrations",
      "color": Colors.purpleAccent,
      "icon": CupertinoIcons.gift_fill,
    },
  ];

  void _handleGroupClick(String villageName, Map<String, dynamic> group) async {
    String cleanVillageName = villageName.replaceAll(' ', '_').toLowerCase();
    String groupId = "comm_${cleanVillageName}_${group['id']}";
    String groupName = "${group['name']} ($villageName)";

    showCupertinoDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          const Center(child: CupertinoActivityIndicator(radius: 16)),
    );

    DocumentReference groupRef = FirebaseFirestore.instance
        .collection('chat_rooms')
        .doc(groupId);
    DocumentSnapshot doc = await groupRef.get();

    if (!mounted) return;
    Navigator.pop(context);

    if (doc.exists) {
      var data = doc.data() as Map<String, dynamic>;
      List users = data['users'] ?? [];

      if (users.contains(currentUid)) {
        _goToChat(groupId, groupName);
      } else {
        _showJoinDialog(groupRef, groupId, groupName, users.length, false);
      }
    } else {
      _showJoinDialog(groupRef, groupId, groupName, 0, true);
    }
  }

  void _showJoinDialog(
    DocumentReference groupRef,
    String groupId,
    String groupName,
    int membersCount,
    bool isFirst,
  ) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          isFirst ? 'Start Community' : 'Join Community',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(
            isFirst
                ? "You are the first person to join $groupName! Start the community now."
                : "Do you want to join $groupName? Currently it has $membersCount members.",
            style: GoogleFonts.inter(fontSize: 13.5),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              "Cancel",
              style: GoogleFonts.inter(color: Colors.blueAccent),
            ),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              if (isFirst) {
                await groupRef.set({
                  'chatRoomId': groupId,
                  'groupName': groupName,
                  'groupPic':
                      'https://cdn-icons-png.flaticon.com/512/1256/1256073.png',
                  'isGroup': true,
                  'isCommunity': true,
                  'village': groupName
                      .split('(')
                      .last
                      .replaceAll(')', '')
                      .trim(),
                  'users': [currentUid],
                  'admins': [currentUid],
                  'lastMessage': 'Welcome to $groupName! 🏡',
                  'timestamp': FieldValue.serverTimestamp(),
                });
              } else {
                await groupRef.update({
                  'users': FieldValue.arrayUnion([currentUid]),
                });
              }
              _goToChat(groupId, groupName);
            },
            child: Text(
              isFirst ? "Start Group" : "Join Now",
              style: GoogleFonts.inter(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _goToChat(String groupId, String groupName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GroupChatRoomScreen(
          groupId: groupId,
          groupName: groupName,
          groupPic: 'https://cdn-icons-png.flaticon.com/512/1256/1256073.png',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: false,
        title: Text(
          'Communities 🏡',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 24,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.withValues(alpha: 0.1),
            height: 1.0,
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CupertinoActivityIndicator(radius: 16));
          if (!snapshot.hasData || !snapshot.data!.exists)
            return const Center(child: Text("User data not found"));

          var userData = snapshot.data!.data() as Map<String, dynamic>;
          String villageName = userData['village'] ?? '';

          if (villageName.trim().isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      CupertinoIcons.building_2_fill,
                      size: 80,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      "Village Not Set! 🏜️",
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Please update your village name in your profile to join your local communities.",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(color: Colors.grey, height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 🌟 1. Glassmorphism Premium Header
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: isDark
                        ? [Colors.green.shade900, Colors.teal.shade900]
                        : [Colors.green.shade600, Colors.teal.shade500],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.green.withValues(alpha: 0.2),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -20,
                        top: -20,
                        child: Icon(
                          CupertinoIcons.leaf_arrow_circlepath,
                          size: 140,
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                "Your Village Community",
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.house_fill,
                                  color: Colors.white,
                                  size: 36,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    villageName,
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "Connect, share, and grow together with your own people.",
                              style: GoogleFonts.inter(
                                color: Colors.white70,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(left: 20.0, top: 10, bottom: 5),
                child: Text(
                  "COMMUNITY GROUPS",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Colors.grey.shade500,
                    letterSpacing: 1.2,
                  ),
                ),
              ),

              // 🌟 2. Modern Group List
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: communityGroups.length,
                  itemBuilder: (context, index) {
                    var group = communityGroups[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1C1C1E)
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        leading: CircleAvatar(
                          radius: 26,
                          backgroundColor: (group['color'] as Color).withValues(
                            alpha: 0.15,
                          ),
                          child: Icon(
                            group['icon'],
                            color: group['color'],
                            size: 28,
                          ),
                        ),
                        title: Text(
                          group['name'],
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            color: textColor,
                            fontSize: 15.5,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            group['desc'],
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ),
                        trailing: Icon(
                          CupertinoIcons.chevron_right,
                          color: Colors.grey.shade400,
                          size: 18,
                        ),
                        onTap: () => _handleGroupClick(villageName, group),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
