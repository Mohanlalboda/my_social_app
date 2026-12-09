// lib/screens/home/home_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_update/in_app_update.dart';

import '../wallet/rewards_screen.dart';
import '../wallet/wallet_screen.dart';
import '../admin/admin_dashboard_screen.dart';
import '../search/banjara_radar_screen.dart';
import '../matrimony/matrimony_screen.dart';
import 'notifications_screen.dart';
import 'widgets/home_stories_bar.dart';
import 'widgets/home_feed_list.dart';
import '../../services/global_upload_service.dart';

const LinearGradient brandGradient = LinearGradient(
  colors: [
    Color(0xFF833AB4),
    Color(0xFFD32F2F),
    Color(0xFFF57C00),
    Color(0xFFFBC02D),
  ],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

final ValueNotifier<bool> globalMuteNotifier = ValueNotifier<bool>(true);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedFeedTab = 0;
  String _myVillageName = "";
  String _myProfilePic = "";
  String _userRole = "";
  final String _currentUid = FirebaseAuth.instance.currentUser?.uid ?? "";

  final int _refreshFeedKey = 0;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) _checkForUpdate();
    });
  }

  Future<void> _checkForUpdate() async {
    try {
      AppUpdateInfo updateInfo = await InAppUpdate.checkForUpdate();

      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        await InAppUpdate.startFlexibleUpdate();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Update Downloaded! Restart to apply changes. 🎉',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.green.shade700,
            duration: const Duration(days: 1),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'INSTALL',
              textColor: Colors.white,
              onPressed: () async {
                await InAppUpdate.completeFlexibleUpdate();
              },
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint("Update check failed safely: $e");
    }
  }

  void _fetchUserData() async {
    if (_currentUid.isEmpty) return;
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .get();
      if (userDoc.exists && userDoc.data() != null) {
        var data = userDoc.data() as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _myVillageName = (data['village'] ?? data['thanda'] ?? "")
                .toString()
                .trim();
            _myProfilePic = (data['profilePic'] ?? "").toString().trim();
            _userRole =
                (data['role'] ?? (data['isAdmin'] == true ? 'admin' : ''))
                    .toString()
                    .trim();
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching user data: $e");
    }
  }

  void _showTopMenu() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? Colors.grey[900] : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),
              Text(
                "Menu",
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 10),

              ListTile(
                leading: Icon(
                  _selectedFeedTab == 0
                      ? CupertinoIcons.house_fill
                      : CupertinoIcons.globe,
                  color: Colors.blueAccent,
                  size: 26,
                ),
                title: Text(
                  _selectedFeedTab == 0
                      ? "Switch to Village Feed 🏕️"
                      : "Switch to Global Feed 🌍",
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(
                    () => _selectedFeedTab = _selectedFeedTab == 0 ? 1 : 0,
                  );
                  if (_selectedFeedTab == 1 && _myVillageName.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Please update your Tanda/Village name in your Profile! 🏕️",
                        ),
                      ),
                    );
                  }
                },
              ),

              // 🌟 Activity & Notifications (Unread Count Badge)
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(_currentUid)
                    .collection('notifications')
                    .snapshots(),
                builder: (context, snapshot) {
                  int unreadCount = 0;
                  if (snapshot.hasData && snapshot.data != null) {
                    unreadCount = snapshot.data!.docs.where((doc) {
                      var d = doc.data() as Map<String, dynamic>;
                      return (d['isSeen'] == false || d['isRead'] == false);
                    }).length;
                  }
                  bool hasUnread = unreadCount > 0;

                  return ListTile(
                    leading: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(
                          CupertinoIcons.heart_fill,
                          color: Colors.redAccent,
                          size: 26,
                        ),
                        if (hasUnread)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Center(
                                child: Text(
                                  unreadCount > 9 ? '9+' : '$unreadCount',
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
                    ),
                    title: Text(
                      "Activity & Notifications",
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    trailing: hasUnread
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.redAccent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              unreadCount > 9 ? '9+' : '$unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : null,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                    },
                  );
                },
              ),

              ListTile(
                leading: const Text("🪙", style: TextStyle(fontSize: 22)),
                title: Text(
                  "Rewards & Coins",
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RewardsScreen()),
                  );
                },
              ),

              ListTile(
                leading: const Icon(
                  CupertinoIcons.heart_circle_fill,
                  color: Colors.pinkAccent,
                  size: 28,
                ),
                title: Text(
                  "Banjara Matrimony 💖",
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MatrimonyScreen()),
                  );
                },
              ),

              ListTile(
                leading: const Icon(
                  CupertinoIcons.compass_fill,
                  color: Colors.teal,
                  size: 28,
                ),
                title: Text(
                  "Banjara Radar 📡",
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BanjaraRadarScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey[200],
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 16,

        title: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => brandGradient.createShader(
            Rect.fromLTWH(0, 0, bounds.width, bounds.height),
          ),
          child: Text(
            "MyBanjara",
            style: GoogleFonts.lobster(
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        actions: [
          // 🛡️ 1. ADMIN DASHBOARD BUTTON
          if (_userRole == 'admin')
            IconButton(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              constraints: const BoxConstraints(),
              icon: const Icon(
                CupertinoIcons.shield_fill,
                color: Colors.purpleAccent,
                size: 24,
              ),
              tooltip: "Admin Dashboard",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AdminDashboardScreen(),
                  ),
                );
              },
            ),

          // 🪙 2. COIN / WALLET BUTTON
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            constraints: const BoxConstraints(),
            icon: const Text("🪙", style: TextStyle(fontSize: 24)),
            tooltip: "My Wallet",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WalletScreen()),
              );
            },
          ),

          // ☰ 3. MENU BUTTON (Three Dots with Red Dot Badge)
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(_currentUid)
                .collection('notifications')
                .snapshots(),
            builder: (context, snapshot) {
              int unreadCount = 0;
              if (snapshot.hasData && snapshot.data != null) {
                unreadCount = snapshot.data!.docs.where((doc) {
                  var d = doc.data() as Map<String, dynamic>;
                  return (d['isSeen'] == false || d['isRead'] == false);
                }).length;
              }
              bool hasUnread = unreadCount > 0;

              return IconButton(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                constraints: const BoxConstraints(),
                onPressed: _showTopMenu,
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      CupertinoIcons.line_horizontal_3,
                      color: iconColor,
                      size: 28,
                    ),
                    if (hasUnread)
                      Positioned(
                        right: -4,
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
                              unreadCount > 9 ? '9+' : '$unreadCount',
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
                ),
              );
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          ValueListenableBuilder<UploadState>(
            valueListenable: GlobalUploadService.uploadNotifier,
            builder: (context, uploadState, child) {
              if (!uploadState.isUploading) return const SizedBox.shrink();
              return Column(
                children: [
                  LinearProgressIndicator(
                    value: uploadState.progress,
                    color: uploadState.color,
                    backgroundColor: Colors.grey.withValues(alpha: 0.2),
                    minHeight: 3,
                  ),
                  Container(
                    width: double.infinity,
                    color: isDark ? Colors.grey.shade900 : Colors.blue.shade50,
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          uploadState.statusText,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: uploadState.progress == 1.0
                                ? Colors.green
                                : (isDark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                        if (uploadState.progress < 1.0)
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),

          HomeStoriesBar(
            myVillageName: _myVillageName,
            myProfilePic: _myProfilePic,
          ),
          Expanded(
            child: UnifiedFeedList(
              selectedFeedTab: _selectedFeedTab,
              myVillageName: _myVillageName,
              refreshKey: _refreshFeedKey,
            ),
          ),
        ],
      ),
    );
  }
}
