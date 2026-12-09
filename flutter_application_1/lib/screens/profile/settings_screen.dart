// lib/screens/profile/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'edit_profile_screen.dart';
import '../auth/welcome_screen.dart';
import '../../services/firestore_methods.dart';
import '../../services/push_notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isPrivateAccount = false;
  bool _notificationsMuted = false;

  void _resetPassword(String email) async {
    final messenger = ScaffoldMessenger.of(context);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent to your email! 📧'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _showDeleteAccountDialog(String currentUid) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete Account? ⚠️'),
        content: const Text(
          'Are you sure you want to permanently delete your account? All your posts, reels, and data will be lost forever.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.blueAccent),
            ),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context, rootNavigator: true);
              Navigator.pop(ctx);

              try {
                await PushNotificationService.clearDeviceToken();
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUid)
                    .delete();
                await FirebaseAuth.instance.currentUser!.delete();

                navigator.pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              } catch (e) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Please re-login and try again to delete account.',
                    ),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const Scaffold(body: Center(child: CupertinoActivityIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? const Color(0xFF000000) : Colors.grey.shade100;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          'Settings & Privacy',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: textColor,
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CupertinoActivityIndicator());
          }

          var userData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          _isPrivateAccount = userData['isPrivate'] ?? false;

          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            children: [
              _buildSectionTitle('Account Center', isDark),
              _buildSettingsGroup(
                cardColor: cardColor,
                children: [
                  _buildSettingsTile(
                    icon: CupertinoIcons.person_circle,
                    iconColor: Colors.blueAccent,
                    title: 'Edit Profile',
                    subtitle: 'Name, bio, village, and photo',
                    textColor: textColor,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditProfileScreen(userData: userData),
                      ),
                    ),
                  ),
                  _buildDivider(isDark),
                  _buildSettingsTile(
                    icon: CupertinoIcons.bookmark,
                    iconColor: Colors.amber,
                    title: 'Saved Collections',
                    textColor: textColor,
                    onTap: () {
                      Navigator.pop(context, 'saved');
                    },
                  ),
                  _buildDivider(isDark),
                  _buildSettingsTile(
                    icon: CupertinoIcons.lock_shield,
                    iconColor: Colors.green,
                    title: 'Change Password',
                    textColor: textColor,
                    onTap: () => _resetPassword(userData['email'] ?? ''),
                    isLast: true,
                  ),
                ],
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('Privacy & Security', isDark),
              _buildSettingsGroup(
                cardColor: cardColor,
                children: [
                  _buildSwitchTile(
                    icon: CupertinoIcons.lock,
                    iconColor: Colors.indigo,
                    title: 'Private Account',
                    subtitle: 'Show a lock icon 🔒 next to your name',
                    textColor: textColor,
                    value: _isPrivateAccount,
                    onChanged: (val) async {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(currentUser.uid)
                          .update({'isPrivate': val});
                    },
                  ),
                  _buildDivider(isDark),
                  _buildSettingsTile(
                    icon: CupertinoIcons.nosign,
                    iconColor: Colors.redAccent,
                    title: 'Blocked Users',
                    textColor: textColor,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No blocked users found! 🛑'),
                        ),
                      );
                    },
                    isLast: true,
                  ),
                ],
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('App Preferences', isDark),
              _buildSettingsGroup(
                cardColor: cardColor,
                children: [
                  _buildSettingsTile(
                    icon: isDark
                        ? CupertinoIcons.moon_fill
                        : CupertinoIcons.sun_max_fill,
                    iconColor: isDark
                        ? Colors.purpleAccent
                        : Colors.orangeAccent,
                    title: 'Theme',
                    subtitle: isDark ? 'Dark Mode Active' : 'Light Mode Active',
                    textColor: textColor,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Use System Settings to change Theme! 🌗',
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDivider(isDark),
                  _buildSwitchTile(
                    icon: CupertinoIcons.bell_slash,
                    iconColor: Colors.deepOrangeAccent,
                    title: 'Mute Push Notifications',
                    textColor: textColor,
                    value: _notificationsMuted,
                    isLast: true,
                    onChanged: (val) {
                      setState(() => _notificationsMuted = val);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('About & Legal', isDark),
              _buildSettingsGroup(
                cardColor: cardColor,
                children: [
                  _buildSettingsTile(
                    icon: CupertinoIcons.question_circle,
                    iconColor: Colors.teal,
                    title: 'Help Center & Guidelines',
                    textColor: textColor,
                    onTap: () {},
                  ),
                  _buildDivider(isDark),
                  _buildSettingsTile(
                    icon: CupertinoIcons.doc_text,
                    iconColor: Colors.grey.shade600,
                    title: 'Privacy Policy',
                    textColor: textColor,
                    trailingIcon: CupertinoIcons.arrow_up_right_square,
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final Uri url = Uri.parse(
                        'https://docs.google.com/document/d/e/2PACX-1vQTNVeG8-x5T-XcD3hyvzE4ph0vD655He5oSj-30OIodXieFKeyWQRjuVn2tw2WAZtuWjwN6CpPCjsd/pub',
                      );

                      if (!await launchUrl(
                        url,
                        mode: LaunchMode.externalApplication,
                      )) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Could not open link!')),
                        );
                      }
                    },
                    isLast: true,
                  ),
                ],
              ),
              const SizedBox(height: 25),

              _buildSettingsGroup(
                cardColor: cardColor,
                children: [
                  _buildSettingsTile(
                    icon: CupertinoIcons.delete,
                    iconColor: Colors.redAccent,
                    title: 'Delete Account',
                    titleColor: Colors.redAccent,
                    textColor: textColor,
                    hideTrailing: true,
                    onTap: () => _showDeleteAccountDialog(currentUser.uid),
                  ),
                  _buildDivider(isDark),
                  _buildSettingsTile(
                    icon: CupertinoIcons.square_arrow_right,
                    iconColor: Colors.redAccent,
                    title: 'Log Out',
                    titleColor: Colors.redAccent,
                    textColor: textColor,
                    hideTrailing: true,
                    isLast: true,
                    onTap: () async {
                      final navigator = Navigator.of(
                        context,
                        rootNavigator: true,
                      );

                      await PushNotificationService.clearDeviceToken();
                      await FirestoreMethods().updateActiveStatus(false);
                      await FirebaseAuth.instance.signOut();

                      navigator.pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const WelcomeScreen(),
                        ),
                        (route) => false,
                      );
                    },
                  ),
                ],
              ),

              const Padding(
                padding: EdgeInsets.only(top: 30, bottom: 40),
                child: Center(
                  child: Text(
                    'MyBanjara App v1.0.0\nMade with ❤️',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.inter(
          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsGroup({
    required Color cardColor,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1), width: 1),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
      indent: 50,
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    Color? titleColor,
    String? subtitle,
    required Color textColor,
    IconData? trailingIcon,
    bool hideTrailing = false,
    bool isLast = false,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, color: iconColor, size: 26),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w500,
          fontSize: 15,
          color: titleColor ?? textColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
            )
          : null,
      trailing: hideTrailing
          ? null
          : Icon(
              trailingIcon ?? CupertinoIcons.chevron_right,
              size: 16,
              color: Colors.grey.shade400,
            ),
      onTap: onTap,
      shape: isLast
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
            )
          : null,
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required Color textColor,
    required bool value,
    bool isLast = false,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Icon(icon, color: iconColor, size: 26),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w500,
          fontSize: 15,
          color: textColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
            )
          : null,
      trailing: CupertinoSwitch(
        activeTrackColor: Colors.blueAccent,
        value: value,
        onChanged: onChanged,
      ),
      shape: isLast
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
            )
          : null,
    );
  }
}
