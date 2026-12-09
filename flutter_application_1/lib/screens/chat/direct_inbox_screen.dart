// lib/screens/chat/direct_inbox_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import 'chat_room_screen.dart';
import 'group_chat_room_screen.dart';
import 'new_chat_screen.dart';

class DirectInboxScreen extends StatefulWidget {
  const DirectInboxScreen({super.key});

  @override
  State<DirectInboxScreen> createState() => _DirectInboxScreenState();
}

class _DirectInboxScreenState extends State<DirectInboxScreen>
    with SingleTickerProviderStateMixin {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  late TabController _inboxTabController;

  final List<Map<String, dynamic>> communityGroups = [
    {
      "id": "notice_board",
      "name": "📢 Notice Board",
      "desc": "Official updates from Village Panchayat",
      "color": Colors.orangeAccent,
      "icon": Icons.campaign_rounded,
    },
    {
      "id": "youth_club",
      "name": "💪 Youth Association",
      "desc": "Discussions, events & sports",
      "color": Colors.blueAccent,
      "icon": Icons.sports_volleyball_rounded,
    },
    {
      "id": "jobs_alerts",
      "name": "💼 Jobs & Opportunities",
      "desc": "Local job alerts and career help",
      "color": Colors.green,
      "icon": Icons.work_outline_rounded,
    },
    {
      "id": "women_group",
      "name": "👩‍🦰 Women Empowerment",
      "desc": "Welfare, self-help groups & discussions",
      "color": Colors.pinkAccent,
      "icon": Icons.diversity_1_rounded,
    },
    {
      "id": "festivals",
      "name": "🎉 Festivals & Events",
      "desc": "Temple festivals, Jataras and celebrations",
      "color": Colors.purpleAccent,
      "icon": Icons.celebration_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();
    _inboxTabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _inboxTabController.dispose();
    super.dispose();
  }

  void _showDeleteChatOptions(String chatRoomId, String uName) {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(
          "Chat Options",
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        message: Text("What do you want to do with $uName's chat?"),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              await _deleteChatRoom(chatRoomId);
            },
            child: Text("Delete Chat", style: GoogleFonts.inter()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            "Cancel",
            style: GoogleFonts.inter(color: Colors.blueAccent),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteChatRoom(String chatRoomId) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CupertinoActivityIndicator()),
      );

      var messages = await FirebaseFirestore.instance
          .collection('chat_rooms')
          .doc(chatRoomId)
          .collection('messages')
          .get();
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in messages.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(
        FirebaseFirestore.instance.collection('chat_rooms').doc(chatRoomId),
      );
      await batch.commit();

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Chat deleted successfully! 🗑️")),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      debugPrint("Delete Chat Error: $e");
    }
  }

  void _handleCommunityClick(
    String villageName,
    Map<String, dynamic> group,
  ) async {
    String cleanVillageName = villageName.replaceAll(' ', '_').toLowerCase();
    String groupId = "comm_${cleanVillageName}_${group['id']}";
    String groupName = "${group['name']} ($villageName)";

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CupertinoActivityIndicator(color: Colors.blueAccent, radius: 12),
      ),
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
        _goToGroupChat(groupId, groupName);
      } else {
        _showJoinPermissionDialog(
          groupRef,
          groupId,
          groupName,
          users.length,
          false,
        );
      }
    } else {
      _showJoinPermissionDialog(groupRef, groupId, groupName, 0, true);
    }
  }

  void _showJoinPermissionDialog(
    DocumentReference groupRef,
    String groupId,
    String groupName,
    int membersCount,
    bool isFirst,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isFirst ? 'Start Community 🚀' : 'Join Community 🤝',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 35,
              backgroundColor: Colors.blueAccent.withAlpha(38),
              child: const Icon(
                Icons.groups_rounded,
                size: 40,
                color: Colors.blueAccent,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              isFirst
                  ? "You are the first person to join $groupName! Start this village community group."
                  : "Do you want to join $groupName? Currently it has $membersCount members.",
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel", style: GoogleFonts.inter(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blueAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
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
              _goToGroupChat(groupId, groupName);
            },
            child: Text(
              isFirst ? "Start" : "Join Now",
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _goToGroupChat(String groupId, String groupName) {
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

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          'Messages',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 22,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              CupertinoIcons.square_pencil,
              size: 24,
              color: textColor,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NewChatScreen()),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _inboxTabController,
          indicatorColor: textColor,
          indicatorWeight: 1.5,
          labelColor: textColor,
          unselectedLabelColor: Colors.grey,
          labelStyle: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
          tabs: const [
            Tab(text: "Chats"),
            Tab(text: "Groups"),
            Tab(text: "Communities"),
            Tab(text: "Calls"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _inboxTabController,
        children: [
          _buildPersonalChatsTab(isDark),
          _buildNormalGroupsTab(isDark),
          _buildCommunitiesTab(isDark),
          _buildCallsTab(isDark),
        ],
      ),
    );
  }

  Widget _buildPersonalChatsTab(bool isDark) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chat_rooms')
          .where('users', arrayContains: currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CupertinoActivityIndicator());
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
          return Center(
            child: Text(
              'No Personal Chats Yet. 👋',
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          );

        var chatDocs = snapshot.data!.docs.where((doc) {
          var data = doc.data() as Map<String, dynamic>;
          return data['isGroup'] != true;
        }).toList();

        if (chatDocs.isEmpty)
          return Center(
            child: Text(
              'No Personal Chats Yet. 👋',
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          );

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: chatDocs.length,
          itemBuilder: (context, index) {
            var chatData = chatDocs[index].data() as Map<String, dynamic>;
            String chatRoomId = chatDocs[index].id;
            List users = chatData['users'] ?? [];
            String receiverUid = users.firstWhere(
              (id) => id != currentUid,
              orElse: () => "",
            );

            Timestamp? ts = chatData['timestamp'] as Timestamp?;
            DateTime msgTime = ts != null ? ts.toDate() : DateTime.now();

            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chat_rooms')
                  .doc(chatRoomId)
                  .collection('messages')
                  .where('receiverId', isEqualTo: currentUid)
                  .where('status', isEqualTo: 'sent')
                  .snapshots(),
              builder: (context, msgSnap) {
                int unreadCount = msgSnap.hasData
                    ? msgSnap.data!.docs.length
                    : 0;
                bool showUnreadBadge = unreadCount > 0;

                return FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(receiverUid)
                      .get(),
                  builder: (context, userSnap) {
                    if (!userSnap.hasData || !userSnap.data!.exists)
                      return const SizedBox.shrink();
                    var uData = userSnap.data!.data() as Map<String, dynamic>;
                    String uName = uData['username'] ?? 'Banjara User';
                    String pPic = uData['profilePic'] ?? '';

                    String statusText = "Offline";
                    Color statusColor = Colors.grey.shade500;

                    if (uData['isOnline'] == true) {
                      statusText = "Active now";
                      statusColor = Colors.green;
                    } else if (uData['lastSeen'] != null) {
                      DateTime lastSeenTime = (uData['lastSeen'] as Timestamp)
                          .toDate();
                      statusText =
                          "Active ${timeago.format(lastSeenTime, locale: 'en_short')} ago";
                    }

                    String displaySubtitle = showUnreadBadge
                        ? "$unreadCount New message${unreadCount > 1 ? 's' : ''} 📩"
                        : statusText;

                    return ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatRoomScreen(
                            receiverUid: receiverUid,
                            receiverUsername: uName,
                          ),
                        ),
                      ),
                      onLongPress: () =>
                          _showDeleteChatOptions(chatRoomId, uName),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Stack(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: isDark
                                ? Colors.grey.shade900
                                : Colors.grey.shade200,
                            backgroundImage: pPic.isNotEmpty
                                ? CachedNetworkImageProvider(pPic)
                                : const CachedNetworkImageProvider(
                                    'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                          ),
                          if (uData['isOnline'] == true)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark ? Colors.black : Colors.white,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              uName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontWeight: showUnreadBadge
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          if (uData['isVerified'] == true) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified,
                              color: Colors.blueAccent,
                              size: 15,
                            ),
                          ],
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          displaySubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: showUnreadBadge
                                ? (isDark ? Colors.white : Colors.black)
                                : statusColor,
                            fontWeight: showUnreadBadge
                                ? FontWeight.w700
                                : FontWeight.normal,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            timeago.format(msgTime, locale: 'en_short'),
                            style: GoogleFonts.inter(
                              color: showUnreadBadge
                                  ? Colors.redAccent
                                  : Colors.grey.shade500,
                              fontSize: 11,
                              fontWeight: showUnreadBadge
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          if (showUnreadBadge) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: Colors.redAccent,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '$unreadCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildNormalGroupsTab(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chat_rooms')
          .where('users', arrayContains: currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CupertinoActivityIndicator());
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
          return Center(
            child: Text(
              'No Groups Joined Yet 👥',
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          );

        var groupDocs = snapshot.data!.docs.where((doc) {
          var data = doc.data() as Map<String, dynamic>;
          return (data['isGroup'] == true) && (data['isCommunity'] != true);
        }).toList();

        if (groupDocs.isEmpty)
          return Center(
            child: Text(
              'No Groups Joined Yet 👥',
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          );

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: groupDocs.length,
          itemBuilder: (context, index) {
            var gData = groupDocs[index].data() as Map<String, dynamic>;
            String gName = gData['groupName'] ?? 'Group Chat';
            String gPic = gData['groupPic'] ?? '';
            String chatRoomId = gData['chatRoomId'] ?? groupDocs[index].id;
            Timestamp? ts = gData['timestamp'] as Timestamp?;
            DateTime msgTime = ts != null ? ts.toDate() : DateTime.now();

            return ListTile(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroupChatRoomScreen(
                    groupId: chatRoomId,
                    groupName: gName,
                    groupPic: gPic,
                  ),
                ),
              ),
              onLongPress: () => _showDeleteChatOptions(chatRoomId, gName),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: isDark
                    ? Colors.grey.shade900
                    : Colors.grey.shade200,
                backgroundImage: gPic.isNotEmpty
                    ? CachedNetworkImageProvider(gPic)
                    : const CachedNetworkImageProvider(
                        'https://cdn-icons-png.flaticon.com/512/1256/1256073.png',
                      ),
              ),
              title: Text(
                gName,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 15.5,
                  color: textColor,
                ),
              ),
              subtitle: Text(
                "Tap to view group messages",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.grey.shade500,
                  fontSize: 13.5,
                ),
              ),
              trailing: Text(
                timeago.format(msgTime, locale: 'en_short'),
                style: GoogleFonts.inter(
                  color: Colors.grey.shade500,
                  fontSize: 11,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCommunitiesTab(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists)
          return const Center(child: CupertinoActivityIndicator());
        var userData = snapshot.data!.data() as Map<String, dynamic>;
        String villageName = userData['village'] ?? '';

        if (villageName.trim().isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                "Tanda/Village name not set in Profile! 🏜️",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: Colors.grey,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [Colors.green.shade900, Colors.teal.shade900]
                      : [Colors.green.shade700, Colors.teal.shade500],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.house_fill,
                    color: Colors.white,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "$villageName Community 🏡",
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: communityGroups.length,
                itemBuilder: (context, index) {
                  var group = communityGroups[index];
                  return Card(
                    color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: CircleAvatar(
                        radius: 22,
                        backgroundColor: (group['color'] as Color).withValues(
                          alpha: 0.15,
                        ),
                        child: Icon(
                          group['icon'],
                          color: group['color'],
                          size: 24,
                        ),
                      ),
                      title: Text(
                        group['name'],
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: textColor,
                          fontSize: 14.5,
                        ),
                      ),
                      subtitle: Text(
                        group['desc'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        color: Colors.grey.shade400,
                        size: 16,
                      ),
                      onTap: () => _handleCommunityClick(villageName, group),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCallsTab(bool isDark) {
    final textColor = isDark ? Colors.white : Colors.black;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('call_notifications')
          .where(
            Filter.or(
              Filter('callerId', isEqualTo: currentUid),
              Filter('receiverId', isEqualTo: currentUid),
            ),
          )
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CupertinoActivityIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              "No call history yet. 📞",
              style: GoogleFonts.inter(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }

        var callDocs = snapshot.data!.docs;

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: callDocs.length,
          itemBuilder: (context, index) {
            var callData = callDocs[index].data() as Map<String, dynamic>;
            String callerId = callData['callerId'] ?? '';
            String receiverId = callData['receiverId'] ?? '';

            bool isVideoCall =
                callData['isVideoCall'] == 'true' ||
                callData['isVideoCall'] == true;

            Timestamp? ts = callData['timestamp'] as Timestamp?;
            DateTime callTime = ts != null ? ts.toDate() : DateTime.now();

            bool isOutgoing = callerId == currentUid;
            String otherUserId = isOutgoing ? receiverId : callerId;

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(otherUserId)
                  .get(),
              builder: (context, userSnap) {
                if (!userSnap.hasData || !userSnap.data!.exists) {
                  return const SizedBox.shrink();
                }

                var uData = userSnap.data!.data() as Map<String, dynamic>;
                String uName = uData['username'] ?? 'User';
                String pPic = uData['profilePic'] ?? '';

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: CircleAvatar(
                    radius: 26,
                    backgroundColor: isDark
                        ? Colors.grey.shade900
                        : Colors.grey.shade200,
                    backgroundImage: pPic.isNotEmpty
                        ? CachedNetworkImageProvider(pPic)
                        : const CachedNetworkImageProvider(
                            'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                          ),
                  ),
                  title: Text(
                    uName,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                      color: textColor,
                    ),
                  ),
                  subtitle: Row(
                    children: [
                      Icon(
                        isOutgoing
                            ? CupertinoIcons.arrow_up_right
                            : CupertinoIcons.arrow_down_left,
                        size: 14,
                        color: isOutgoing ? Colors.green : Colors.redAccent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        timeago.format(callTime, locale: 'en_short'),
                        style: GoogleFonts.inter(
                          color: Colors.grey.shade500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  trailing: Icon(
                    isVideoCall
                        ? CupertinoIcons.video_camera_solid
                        : CupertinoIcons.phone_fill,
                    color: Colors.blueAccent,
                    size: 26,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
