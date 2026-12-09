// lib/screens/home/widgets/home_stories_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import '../story_view_screen.dart';
import 'add_story_bottom_sheet.dart';

class HomeStoriesBar extends StatelessWidget {
  final String myVillageName;
  final String myProfilePic;

  const HomeStoriesBar({
    super.key,
    required this.myVillageName,
    required this.myProfilePic,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String currentUid = FirebaseAuth.instance.currentUser!.uid;
    final DateTime twentyFourHoursAgo = DateTime.now().subtract(
      const Duration(hours: 24),
    );
    final navigator = Navigator.of(context);

    final Color bgColor = isDark ? const Color(0xFF000000) : Colors.white;

    const LinearGradient premiumInstaGradient = LinearGradient(
      colors: [
        Color(0xFF833AB4),
        Color(0xFFE1306C),
        Color(0xFFF56040),
        Color(0xFFFFDC80),
      ],
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    );

    const LinearGradient emergencyGradient = LinearGradient(
      colors: [Colors.redAccent, Colors.red, Colors.deepOrange],
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    );

    final LinearGradient seenGradient = LinearGradient(
      colors: [Colors.grey.shade400, Colors.grey.shade600],
    );

    return Container(
      // 🌟 THE FIX: హైట్ ని 100 కి తగ్గించాం, టాప్ అండ్ బాటమ్ గ్యాప్స్ 5px రిమూవ్ చేసాం.
      height: 115,
      padding: const EdgeInsets.only(top: 10, bottom: 5),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : Colors.black.withValues(alpha: 0.05),
            width: 0.5,
          ),
        ),
      ),
      child: StreamBuilder(
        stream: FirebaseFirestore.instance.collection('stories').snapshots(),
        builder: (context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CupertinoActivityIndicator());
          }

          List<QueryDocumentSnapshot<Map<String, dynamic>>> activeStories =
              (snapshot.data?.docs ?? []).where((doc) {
                var data = doc.data();
                if (data['timestamp'] == null) return true;
                DateTime storyTime = (data['timestamp'] as Timestamp).toDate();
                if (!storyTime.isAfter(twentyFourHoursAgo)) return false;
                String privacy = data['privacy'] ?? 'everyone';
                String storyVillage = data['village'] ?? '';
                String storyUid = data['uid'] ?? '';
                if (storyUid == currentUid) return true;
                if (privacy == 'village' &&
                    storyVillage.toLowerCase() != myVillageName.toLowerCase())
                  return false;
                return true;
              }).toList();

          Map<String, List<Map<String, dynamic>>> groupedStories = {};
          for (var doc in activeStories) {
            String uid = doc.data()['uid'] ?? '';
            if (!groupedStories.containsKey(uid)) groupedStories[uid] = [];
            Map<String, dynamic> storyData = doc.data();
            storyData['storyId'] = doc.id;
            groupedStories[uid]!.add(storyData);
          }

          List<Map<String, dynamic>> myStoriesList =
              groupedStories[currentUid] ?? [];
          List<String> otherUserUids = groupedStories.keys
              .where((uid) => uid != currentUid)
              .toList();

          otherUserUids.sort((uidA, uidB) {
            bool aHasEmergency = groupedStories[uidA]!.any(
              (story) => story['isEmergency'] == true,
            );
            bool bHasEmergency = groupedStories[uidB]!.any(
              (story) => story['isEmergency'] == true,
            );
            if (aHasEmergency && !bHasEmergency) return -1;
            if (!aHasEmergency && bHasEmergency) return 1;
            return 0;
          });

          List<List<Map<String, dynamic>>> allUsersStories = [];
          bool hasActiveStory = myStoriesList.isNotEmpty;

          if (hasActiveStory) {
            allUsersStories.add(myStoriesList);
          }
          for (String uid in otherUserUids) {
            allUsersStories.add(groupedStories[uid]!);
          }

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: 1 + otherUserUids.length,
            itemBuilder: (context, index) {
              // 1. YOUR STORY
              if (index == 0) {
                bool myStorySeen = hasActiveStory
                    ? myStoriesList.every(
                        (story) =>
                            (story['viewers'] ?? []).contains(currentUid),
                      )
                    : false;

                return Padding(
                  padding: const EdgeInsets.only(right: 16.0),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          GestureDetector(
                            onTap: () {
                              if (hasActiveStory) {
                                navigator.push(
                                  MaterialPageRoute(
                                    builder: (_) => StoryViewScreen(
                                      allUsersStories: allUsersStories,
                                      initialUserIndex: 0,
                                    ),
                                  ),
                                );
                              } else {
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (ctx) => SafeArea(
                                    bottom: true,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: MediaQuery.of(
                                          ctx,
                                        ).viewInsets.bottom,
                                      ),
                                      child: AddStoryBottomSheet(
                                        myVillage: myVillageName,
                                      ),
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Container(
                              padding: EdgeInsets.all(hasActiveStory ? 2.5 : 0),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: hasActiveStory
                                    ? (myStorySeen
                                          ? seenGradient
                                          : premiumInstaGradient)
                                    : null,
                              ),
                              child: Container(
                                padding: EdgeInsets.all(
                                  hasActiveStory ? 2.5 : 0,
                                ),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  radius: 32,
                                  backgroundColor: isDark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade200,
                                  backgroundImage: CachedNetworkImageProvider(
                                    myProfilePic.isNotEmpty
                                        ? myProfilePic
                                        : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () {
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (ctx) => SafeArea(
                                    bottom: true,
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: MediaQuery.of(
                                          ctx,
                                        ).viewInsets.bottom,
                                      ),
                                      child: AddStoryBottomSheet(
                                        myVillage: myVillageName,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  shape: BoxShape.circle,
                                ),
                                child: const CircleAvatar(
                                  radius: 11,
                                  backgroundColor: Colors.blueAccent,
                                  child: Icon(
                                    CupertinoIcons.add,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(
                        height: 4,
                      ), // 🌟 THE FIX: ఫోటో కి, టెక్స్ట్ కి మధ్యలో గ్యాప్ 6 నుండి 4 కి తగ్గించాం
                      Text(
                        "Your Story",
                        style: GoogleFonts.inter(
                          color: isDark ? Colors.grey.shade400 : Colors.black87,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                );
              }

              // 2. OTHERS STORIES
              String otherUid = otherUserUids[index - 1];
              List<Map<String, dynamic>> userStoriesList =
                  groupedStories[otherUid] ?? [];
              var firstStory = userStoriesList.first;

              bool allSeen = userStoriesList.every(
                (story) => (story['viewers'] ?? []).contains(currentUid),
              );
              bool isEmergency = userStoriesList.any(
                (story) => story['isEmergency'] == true,
              );

              return Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: GestureDetector(
                  onTap: () {
                    int tapIndex = hasActiveStory ? index : index - 1;
                    navigator.push(
                      MaterialPageRoute(
                        builder: (_) => StoryViewScreen(
                          allUsersStories: allUsersStories,
                          initialUserIndex: tapIndex,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: allSeen
                              ? seenGradient
                              : (isEmergency
                                    ? emergencyGradient
                                    : premiumInstaGradient),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            color: bgColor,
                            shape: BoxShape.circle,
                          ),
                          child: CircleAvatar(
                            radius: 32,
                            backgroundColor: isDark
                                ? Colors.grey.shade900
                                : Colors.grey.shade200,
                            backgroundImage: CachedNetworkImageProvider(
                              firstStory['profilePic']
                                          ?.toString()
                                          .trim()
                                          .isNotEmpty ==
                                      true
                                  ? firstStory['profilePic'].toString()
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 4,
                      ), // 🌟 THE FIX: ఇక్కడ కూడా ఫోటో కి, టెక్స్ట్ కి మధ్యలో గ్యాప్ తగ్గించాం
                      SizedBox(
                        width: 74,
                        child: Text(
                          firstStory['username'] ??
                              firstStory['name'] ??
                              'User',
                          style: GoogleFonts.inter(
                            color: isEmergency
                                ? Colors.redAccent
                                : (isDark ? Colors.white : Colors.black87),
                            fontSize: 11.5,
                            fontWeight: isEmergency
                                ? FontWeight.bold
                                : FontWeight.w500,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
