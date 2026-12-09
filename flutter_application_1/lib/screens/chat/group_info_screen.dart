// lib/screens/chat/group_info_screen.dart

import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/firestore_methods.dart';
import '../../widgets/full_screen_image_viewer.dart';

class GroupInfoScreen extends StatefulWidget {
  final String groupId;
  final String groupName;
  final String groupPic;

  const GroupInfoScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.groupPic,
  });

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool _isUpdatingPic = false;

  void _leaveGroup(BuildContext context, String currentUid) async {
    showCupertinoDialog(
      context: context,
      builder: (dialogCtx) => CupertinoAlertDialog(
        title: Text(
          'Leave Group? 🚪',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: const Padding(
          padding: EdgeInsets.only(top: 8.0),
          child: Text('Are you sure you want to exit from this group chat?'),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: Colors.blueAccent),
            ),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await FirebaseFirestore.instance
                  .collection('chat_rooms')
                  .doc(widget.groupId)
                  .update({
                    'users': FieldValue.arrayRemove([currentUid]),
                    'admins': FieldValue.arrayRemove([currentUid]),
                  });
              if (context.mounted) {
                Navigator.pop(context);
                Navigator.pop(context);
              }
            },
            child: const Text('Leave'),
          ),
        ],
      ),
    );
  }

  void _removeUser(String userId, String userName) {
    showCupertinoDialog(
      context: context,
      builder: (dialogCtx) => CupertinoAlertDialog(
        title: Text(
          'Remove User? 🚫',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(
            'Are you sure you want to remove $userName from the group?',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: Colors.blueAccent),
            ),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await FirestoreMethods().removeUserFromGroup(
                widget.groupId,
                userId,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("$userName removed successfully."),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _updateGroupPic() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(
          "Change Group Photo",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              _pickAndUploadImage(ImageSource.camera);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.camera_fill,
                  color: Colors.blueAccent,
                ),
                const SizedBox(width: 8),
                Text(
                  "Camera",
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              _pickAndUploadImage(ImageSource.gallery);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.photo_fill, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Text(
                  "Choose from Library",
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          isDestructiveAction: true,
          child: Text(
            "Cancel",
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    final pickedFile = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      setState(() => _isUpdatingPic = true);
      bool success = await FirestoreMethods().updateGroupProfilePic(
        widget.groupId,
        File(pickedFile.path),
      );
      setState(() => _isUpdatingPic = false);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Group profile picture updated! 🎉"),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  void _editGroupName(String currentName) {
    TextEditingController nameController = TextEditingController(
      text: currentName,
    );
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Edit Group Name"),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: nameController,
            placeholder: "Group Subject",
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.black,
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.pop(ctx);
                await FirebaseFirestore.instance
                    .collection('chat_rooms')
                    .doc(widget.groupId)
                    .update({'groupName': nameController.text.trim()});
              }
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _editGroupDescription(String currentDesc) {
    TextEditingController descController = TextEditingController(
      text: currentDesc,
    );
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Group Description"),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: descController,
            placeholder: "Add group description...",
            maxLines: 4,
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.black,
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection('chat_rooms')
                  .doc(widget.groupId)
                  .update({'groupDescription': descController.text.trim()});
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _inviteViaLink() {
    String inviteLink = "https://mybanjara.app/join/${widget.groupId}";
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[900]
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),
              const Icon(
                CupertinoIcons.link_circle_fill,
                size: 60,
                color: Colors.blueAccent,
              ),
              const SizedBox(height: 15),
              Text(
                "Invite via Link",
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Anyone with MyBanjara can follow this link to join this group.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blueAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.blueAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  inviteLink,
                  style: const TextStyle(
                    color: Colors.blueAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(
                  CupertinoIcons.doc_on_clipboard_fill,
                  color: Colors.green,
                ),
                title: const Text(
                  "Copy Link",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: inviteLink));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Link copied to clipboard! 📋"),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  CupertinoIcons.arrowshape_turn_up_right_fill,
                  color: Colors.orangeAccent,
                ),
                title: const Text(
                  "Share Link",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Sharing feature coming soon! 🚀"),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearChatOptions() {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text("Clear Chat History? 🧼"),
        content: const Padding(
          padding: EdgeInsets.only(top: 8.0),
          child: Text(
            "Are you sure you want to clear all messages? This action cannot be undone.",
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              await FirestoreMethods().clearChatMessages(widget.groupId);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Chat cleared successfully! ✨")),
                );
              }
            },
            child: const Text("Clear All"),
          ),
        ],
      ),
    );
  }

  void _openThemeSelector() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasCustomWallpaper =
        prefs.getString('wallpaper_${widget.groupId}') != null;

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final List<String> themesList = [
          "Default",
          "Lavender 💜",
          "Sunset 🌅",
          "Midnight Blue 💙",
        ];
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Group Chat Theme 🎨',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 10),

              ListTile(
                leading: const Icon(Icons.image, color: Colors.blueAccent),
                title: const Text(
                  "Choose from Gallery 🖼️",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blueAccent,
                  ),
                ),
                onTap: _pickCustomWallpaper,
              ),
              if (hasCustomWallpaper)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    "Remove Custom Wallpaper",
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: _removeCustomWallpaper,
                ),
              const Divider(),

              Column(
                children: themesList.map((themeName) {
                  return ListTile(
                    title: Text(
                      themeName,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await FirebaseFirestore.instance
                          .collection('chat_rooms')
                          .doc(widget.groupId)
                          .update({'chatTheme': themeName});
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("Theme updated to $themeName 🎨"),
                          ),
                        );
                      }
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickCustomWallpaper() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
    );
    if (pickedFile != null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('wallpaper_${widget.groupId}', pickedFile.path);

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Group Wallpaper updated! 🖼️"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _removeCustomWallpaper() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('wallpaper_${widget.groupId}');

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Group Wallpaper removed! 🗑️")),
    );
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
                'Group Info',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chat_rooms')
            .doc(widget.groupId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CupertinoActivityIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Text(
                "Group doesn't exist",
                style: GoogleFonts.inter(color: Colors.grey),
              ),
            );
          }

          var groupData = snapshot.data!.data() as Map<String, dynamic>;
          List usersList = groupData['users'] ?? [];
          List adminsList = groupData['admins'] ?? [];

          bool amIAdmin = adminsList.contains(currentUid);

          String currentGroupPic = groupData['groupPic'] ?? widget.groupPic;
          String currentGroupName = groupData['groupName'] ?? widget.groupName;
          String currentGroupDesc =
              groupData['groupDescription'] ?? "Add group description";

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                const SizedBox(height: 30),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullScreenImageViewer(
                          imageUrl: currentGroupPic,
                          tag: 'group_pic_info_${widget.groupId}',
                        ),
                      ),
                    );
                  },
                  child: Stack(
                    children: [
                      Hero(
                        tag: 'group_pic_info_${widget.groupId}',
                        child: CircleAvatar(
                          radius: 65,
                          backgroundColor: Colors.grey.shade800,
                          backgroundImage: CachedNetworkImageProvider(
                            currentGroupPic,
                          ),
                          child: _isUpdatingPic
                              ? const CupertinoActivityIndicator(
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                      if (amIAdmin && !_isUpdatingPic)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _updateGroupPic,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.blueAccent,
                                shape: BoxShape.circle,
                                border: Border.all(color: bgColor, width: 3),
                              ),
                              child: const Icon(
                                CupertinoIcons.camera_fill,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        currentGroupName,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 26,
                          color: textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (amIAdmin)
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.pencil,
                          color: Colors.blueAccent,
                          size: 20,
                        ),
                        onPressed: () => _editGroupName(currentGroupName),
                      ),
                  ],
                ),

                Text(
                  'Group • ${usersList.length} participants',
                  style: GoogleFonts.inter(
                    color: Colors.grey,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  color: isDark
                      ? const Color(0xFF1C1C1E)
                      : Colors.grey.shade100,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Description",
                            style: TextStyle(
                              color: Colors.blueAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          if (amIAdmin)
                            GestureDetector(
                              onTap: () =>
                                  _editGroupDescription(currentGroupDesc),
                              child: const Icon(
                                CupertinoIcons.pencil,
                                color: Colors.blueAccent,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        currentGroupDesc,
                        style: TextStyle(color: textColor, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                if (amIAdmin) ...[
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.blueAccent,
                      child: Icon(
                        CupertinoIcons.person_add_solid,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      "Add Members",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                    ),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Add Members list coming soon! 🚀"),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.green.shade600,
                      child: const Icon(
                        CupertinoIcons.link,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      "Invite via Link",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade600,
                      ),
                    ),
                    onTap: _inviteViaLink,
                  ),
                  const Divider(height: 1),
                ],

                ListTile(
                  leading: const Icon(
                    CupertinoIcons.paintbrush,
                    color: Colors.purpleAccent,
                  ),
                  title: const Text(
                    "Change Chat Theme",
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: _openThemeSelector,
                ),
                ListTile(
                  leading: const Icon(
                    CupertinoIcons.delete_left,
                    color: Colors.orange,
                  ),
                  title: const Text(
                    "Clear Chat",
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: _clearChatOptions,
                ),

                const SizedBox(height: 10),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  color: isDark
                      ? const Color(0xFF1C1C1E)
                      : Colors.grey.shade100,
                  child: Text(
                    '${usersList.length} PARTICIPANTS',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade500,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),

                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: usersList.length,
                  itemBuilder: (context, index) {
                    String userUid = usersList[index];

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('users')
                          .doc(userUid)
                          .get(),
                      builder: (context, userSnap) {
                        if (!userSnap.hasData || !userSnap.data!.exists) {
                          return const SizedBox.shrink();
                        }

                        var uData =
                            userSnap.data!.data() as Map<String, dynamic>;
                        bool isAdmin = adminsList.contains(userUid);
                        String userName = uData['username'] ?? 'User';

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            radius: 22,
                            backgroundImage: CachedNetworkImageProvider(
                              uData['profilePic'] ??
                                  'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                          title: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  userUid == currentUid ? 'You' : userName,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15.5,
                                    color: textColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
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
                          subtitle: Text(
                            uData['bio'] ?? 'Available',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: Colors.grey.shade500,
                              fontSize: 13,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isAdmin)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blueAccent.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Admin',
                                    style: GoogleFonts.inter(
                                      color: Colors.blueAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              if (amIAdmin && userUid != currentUid)
                                IconButton(
                                  icon: const Icon(
                                    CupertinoIcons.minus_circle_fill,
                                    color: Colors.redAccent,
                                    size: 22,
                                  ),
                                  onPressed: () =>
                                      _removeUser(userUid, userName),
                                ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, thickness: 0.5),
                ),

                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  onTap: () => _leaveGroup(context, currentUid),
                  leading: const Icon(
                    CupertinoIcons.square_arrow_right,
                    color: Colors.redAccent,
                    size: 28,
                  ),
                  title: Text(
                    'Leave Group',
                    style: GoogleFonts.inter(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }
}
