// lib/screens/chat/new_chat_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../widgets/create_group_sheet.dart';
import 'chat_room_screen.dart';

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60.0),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: AppBar(
              backgroundColor: isDark
                  ? Colors.black.withValues(alpha: 0.6)
                  : Colors.white.withValues(alpha: 0.8),
              elevation: 0,
              iconTheme: IconThemeData(color: textColor),
              title: Text(
                'New Message',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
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
          ),
        ),
      ),
      body: Column(
        children: [
          // 1️⃣ 🔍 iOS Style Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: CupertinoSearchTextField(
              controller: _searchController,
              backgroundColor: isDark
                  ? const Color(0xFF1C1C1E)
                  : Colors.grey.shade100,
              placeholder: "Search friends...",
              placeholderStyle: GoogleFonts.inter(color: Colors.grey.shade500),
              style: GoogleFonts.inter(color: textColor),
              itemColor: Colors.grey.shade500,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.trim().toLowerCase();
                });
              },
            ),
          ),

          // 2️⃣ 👥 CREATE GROUP OPTION
          ListTile(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                builder: (context) => const CreateGroupSheet(),
              );
            },
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 2,
            ),
            leading: const CircleAvatar(
              radius: 24,
              backgroundColor: Colors.blueAccent,
              child: Icon(
                CupertinoIcons.person_3_fill,
                color: Colors.white,
                size: 24,
              ),
            ),
            title: Text(
              'Create a New Group',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: Colors.blueAccent,
                fontSize: 15.5,
              ),
            ),
            subtitle: Text(
              'Chat with multiple friends together',
              style: GoogleFonts.inter(
                color: Colors.grey.shade500,
                fontSize: 12.5,
              ),
            ),
            trailing: Icon(
              CupertinoIcons.chevron_right,
              size: 18,
              color: Colors.grey.shade400,
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(
              height: 1,
              thickness: 0.5,
              color: Colors.grey.withValues(alpha: 0.2),
            ),
          ),

          // 🌟 SUb Header
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
              child: Text(
                'YOUR FRIENDS',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.grey.shade500,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),

          // 3️⃣ 👤 FRIENDS / USERS LIST
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              // 🌟 ముందు మన డేటా తీసుకుని మన ఫ్రెండ్స్ ఎవరో చూద్దాం
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .snapshots(),
              builder: (context, mySnapshot) {
                if (mySnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CupertinoActivityIndicator());
                }

                var myData =
                    mySnapshot.data?.data() as Map<String, dynamic>? ?? {};
                List following = myData['following'] ?? [];
                List followers = myData['followers'] ?? [];

                // మనం ఫాలో అయ్యే వాళ్లు అండ్ మనల్ని ఫాలో అయ్యే వాళ్లందరినీ 'ఫ్రెండ్స్' అనుకుందాం
                Set<String> myFriends = {
                  ...following.map((e) => e.toString()),
                  ...followers.map((e) => e.toString()),
                };

                if (myFriends.isEmpty) {
                  return Center(
                    child: Text(
                      'No friends yet. Follow someone to start chatting! 🤝',
                      style: GoogleFonts.inter(color: Colors.grey),
                    ),
                  );
                }

                // ఇప్పుడు ఆ ఫ్రెండ్స్ డీటెయిల్స్ మాత్రమే చూపిద్దాం
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CupertinoActivityIndicator());
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Text(
                          'No users found',
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    var filteredUsers = snapshot.data!.docs.where((doc) {
                      var data = doc.data() as Map<String, dynamic>;
                      String uid = doc.id;
                      String username = (data['username'] ?? '')
                          .toString()
                          .toLowerCase();

                      bool isNotMe = uid != currentUid;
                      bool isFriend = myFriends.contains(
                        uid,
                      ); // 🌟 THE NEW FILTER
                      bool matchesSearch = username.contains(_searchQuery);

                      return isNotMe && isFriend && matchesSearch;
                    }).toList();

                    if (filteredUsers.isEmpty) {
                      return Center(
                        child: Text(
                          'No matches found in your friends list 🏜️',
                          style: GoogleFonts.inter(color: Colors.grey),
                        ),
                      );
                    }

                    return ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(top: 8),
                      itemCount: filteredUsers.length,
                      itemBuilder: (context, index) {
                        var userData =
                            filteredUsers[index].data() as Map<String, dynamic>;
                        String uid = filteredUsers[index].id;
                        String username = userData['username'] ?? 'User';
                        String profilePic = userData['profilePic'] ?? '';

                        return ListTile(
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatRoomScreen(
                                  receiverUid: uid,
                                  receiverUsername: username,
                                ),
                              ),
                            );
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: isDark
                                ? Colors.grey.shade900
                                : Colors.grey.shade200,
                            backgroundImage: profilePic.isNotEmpty
                                ? CachedNetworkImageProvider(profilePic)
                                : const CachedNetworkImageProvider(
                                    'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                          ),
                          title: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  username,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15.5,
                                    color: textColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (userData['isVerified'] == true) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified,
                                  color: Colors.blueAccent,
                                  size: 15,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            userData['bio'] ?? 'Hey there!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: Colors.grey.shade500,
                              fontSize: 13.5,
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
