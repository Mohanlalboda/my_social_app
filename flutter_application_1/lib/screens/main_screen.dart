// lib/screens/main_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../helpers/review_helper.dart';

import 'home/home_screen.dart';
import 'reels/reels_feed_screen.dart';
import 'search/search_screen.dart';
import 'chat/direct_inbox_screen.dart';
import 'profile/profile_screen.dart';
import '../services/firestore_methods.dart';
import 'home/widgets/add_post_bottom_sheet.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _page = 0;
  late PageController pageController;

  @override
  void initState() {
    super.initState();
    pageController = PageController();
    WidgetsBinding.instance.addObserver(this);
    FirestoreMethods().updateActiveStatus(true);

    Future.delayed(const Duration(seconds: 30), () {
      if (mounted) {
        ReviewHelper.askForReview(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      FirestoreMethods().updateActiveStatus(true);
    } else {
      FirestoreMethods().updateActiveStatus(false);
    }
  }

  void navigationTapped(int page) {
    pageController.jumpToPage(page);
  }

  void onPageChanged(int page) {
    setState(() {
      _page = page;
    });
  }

  Widget _buildMessageIcon(bool isActive) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return Icon(
        isActive
            ? CupertinoIcons.chat_bubble_text_fill
            : CupertinoIcons.chat_bubble_text,
        size: 26,
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chat_rooms')
          .where('users', arrayContains: currentUser.uid)
          .snapshots(),
      builder: (context, snapshot) {
        int unreadChatsCount = 0;
        if (snapshot.hasData && snapshot.data != null) {
          for (var doc in snapshot.data!.docs) {
            var data = doc.data() as Map<String, dynamic>;
            if (data['lastMessageSender'] != null &&
                data['lastMessageSender'] != currentUser.uid &&
                data['isRead'] == false) {
              unreadChatsCount++;
            }
          }
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Icon(
                isActive
                    ? CupertinoIcons.chat_bubble_text_fill
                    : CupertinoIcons.chat_bubble_text,
                size: 26,
              ),
            ),
            if (unreadChatsCount > 0)
              Positioned(
                right: -6,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Center(
                    child: Text(
                      unreadChatsCount > 9 ? '9+' : '$unreadChatsCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      body: PageView(
        controller: pageController,
        onPageChanged: onPageChanged,
        physics: const NeverScrollableScrollPhysics(),
        children: const [
          HomeScreen(),
          ReelsFeedScreen(),
          SearchScreen(),
          DirectInboxScreen(),
          ProfileScreen(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _page == 0
          ? Transform.translate(
              offset: const Offset(0, 10),
              child: SizedBox(
                height: 48,
                width: 48,
                child: FloatingActionButton(
                  backgroundColor: Colors.blueAccent,
                  elevation: 4,
                  shape: const CircleBorder(),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (ctx) => SafeArea(
                        bottom: true,
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.of(ctx).viewInsets.bottom,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isDark ? Colors.grey[900] : Colors.white,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(20),
                                topRight: Radius.circular(20),
                              ),
                            ),
                            child: AddPostBottomSheet(onPostUploaded: () {}),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Icon(
                    CupertinoIcons.add,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            )
          : null,

      bottomNavigationBar: SafeArea(
        bottom: true,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.black.withValues(alpha: 0.05),
                width: 0.5,
              ),
            ),
          ),
          child: ClipRRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
              child: BottomNavigationBar(
                backgroundColor: isDark
                    ? Colors.black.withValues(alpha: 0.65)
                    : Colors.white.withValues(alpha: 0.75),
                elevation: 0,
                type: BottomNavigationBarType.fixed,
                selectedItemColor: isDark ? Colors.white : Colors.black,
                unselectedItemColor: Colors.grey,
                showSelectedLabels: true,
                showUnselectedLabels: true,
                selectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 10,
                ),
                currentIndex: _page,
                onTap: navigationTapped,
                items: [
                  const BottomNavigationBarItem(
                    icon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.house, size: 26),
                    ),
                    activeIcon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.house_fill, size: 26),
                    ),
                    label: 'Home',
                  ),
                  const BottomNavigationBarItem(
                    icon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.play_rectangle, size: 26),
                    ),
                    activeIcon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.play_rectangle_fill, size: 26),
                    ),
                    label: 'Reels',
                  ),
                  const BottomNavigationBarItem(
                    icon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.search, size: 26),
                    ),
                    activeIcon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.search, size: 26),
                    ),
                    label: 'Search',
                  ),
                  BottomNavigationBarItem(
                    icon: _buildMessageIcon(false),
                    activeIcon: _buildMessageIcon(true),
                    label: 'Messages',
                  ),
                  const BottomNavigationBarItem(
                    icon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.person, size: 26),
                    ),
                    activeIcon: Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Icon(CupertinoIcons.person_solid, size: 26),
                    ),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
