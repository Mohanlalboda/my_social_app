// lib/screens/chat/group_chat_room_screen.dart

import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/firestore_methods.dart';
import 'group_info_screen.dart';
import '../../widgets/voice_player_bubble.dart';
import '../../widgets/full_screen_image_viewer.dart';

class GroupChatRoomScreen extends StatefulWidget {
  final String groupId;
  final String groupName;
  final String groupPic;

  const GroupChatRoomScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.groupPic,
  });

  @override
  State<GroupChatRoomScreen> createState() => _GroupChatRoomScreenState();
}

class _GroupChatRoomScreenState extends State<GroupChatRoomScreen> {
  final TextEditingController _messageController = TextEditingController();
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  late AudioRecorder _audioRecorder;
  bool _isRecording = false;
  bool _isTextEmpty = true;
  Map<String, dynamic>? _replyingToMessage;

  bool isAdminOnly = false;
  bool amIAdmin = false;
  String? pinnedMessage;

  late Stream<QuerySnapshot> _groupMessagesStream;

  @override
  void initState() {
    super.initState();
    _audioRecorder = AudioRecorder();

    _groupMessagesStream = FirebaseFirestore.instance
        .collection('chat_rooms')
        .doc(widget.groupId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots();

    _messageController.addListener(() {
      bool currentEmptyState = _messageController.text.trim().isEmpty;
      if (_isTextEmpty != currentEmptyState) {
        if (mounted) setState(() => _isTextEmpty = currentEmptyState);
      }
    });
    _listenToGroupData();
  }

  void _listenToGroupData() {
    FirebaseFirestore.instance
        .collection('chat_rooms')
        .doc(widget.groupId)
        .snapshots()
        .listen((doc) {
          if (doc.exists && mounted) {
            var data = doc.data() as Map<String, dynamic>;
            List admins = data['admins'] ?? [];
            setState(() {
              amIAdmin = admins.contains(currentUid);
              isAdminOnly = data['isAdminOnly'] ?? false;
              pinnedMessage = data['pinnedMessage'];
            });
          }
        });
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    _messageController.dispose();
    super.dispose();
  }

  // 🌟 NEW: WhatsApp Style Sticker Picker
  void _showStickerPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final stickers = [
          "🙏",
          "🌿",
          "🥁",
          "🔥",
          "❤️",
          "😂",
          "✨",
          "👑",
          "🏕️",
          "💃",
        ];
        return Container(
          height: 300,
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[900] : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(
                  "Banjara Stickers 🎨",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 15,
                    crossAxisSpacing: 15,
                  ),
                  itemCount: stickers.length,
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      onTap: () async {
                        Navigator.pop(ctx);
                        await FirestoreMethods().sendGroupMessage(
                          widget.groupId,
                          "STICKER:${stickers[index]}",
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey[800] : Colors.grey[200],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            stickers[index],
                            style: const TextStyle(fontSize: 35),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _sendGroupMsg() async {
    if (_messageController.text.trim().isNotEmpty) {
      String msg = _messageController.text.trim();
      _messageController.clear();

      if (_replyingToMessage != null) {
        var tempReply = _replyingToMessage!;
        setState(() => _replyingToMessage = null);
        await FirestoreMethods().sendGroupReplyMessage(
          groupId: widget.groupId,
          message: msg,
          repliedToData: tempReply,
        );
      } else {
        await FirestoreMethods().sendGroupMessage(widget.groupId, msg);
      }
    }
  }

  Future<void> _startGroupRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getTemporaryDirectory();
        String filePath =
            '${directory.path}/group_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(const RecordConfig(), path: filePath);
        setState(() => _isRecording = true);
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  Future<void> _stopGroupRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() => _isRecording = false);
      if (path != null) {
        await FirestoreMethods().sendGroupVoiceMessage(
          widget.groupId,
          File(path),
        );
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  void _showCreatePollDialog() {
    TextEditingController questionController = TextEditingController();
    List<TextEditingController> optionControllers = [
      TextEditingController(),
      TextEditingController(),
    ];

    showCupertinoDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return CupertinoAlertDialog(
              title: Text(
                "Create Poll 📊",
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
              content: Card(
                color: Colors.transparent,
                elevation: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CupertinoTextField(
                      controller: questionController,
                      placeholder: "Ask a question",
                      padding: const EdgeInsets.all(12),
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(
                      optionControllers.length,
                      (index) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: CupertinoTextField(
                          controller: optionControllers[index],
                          placeholder: "Option ${index + 1}",
                          padding: const EdgeInsets.all(12),
                        ),
                      ),
                    ),
                    if (optionControllers.length < 5)
                      CupertinoButton(
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.add_circled, size: 18),
                            SizedBox(width: 6),
                            Text("Add Option", style: TextStyle(fontSize: 14)),
                          ],
                        ),
                        onPressed: () => setModalState(
                          () => optionControllers.add(TextEditingController()),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cancel"),
                ),
                CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: () {
                    String q = questionController.text.trim();
                    List<String> opts = optionControllers
                        .map((c) => c.text.trim())
                        .where((t) => t.isNotEmpty)
                        .toList();
                    if (q.isNotEmpty && opts.length >= 2) {
                      Navigator.pop(ctx);
                      FirestoreMethods().sendGroupPoll(widget.groupId, q, opts);
                    }
                  },
                  child: const Text("Send"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _sendEmergencyAlert() {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          "Emergency Alert 🚨",
          style: GoogleFonts.inter(
            color: CupertinoColors.destructiveRed,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          "Are you sure you want to send an emergency alert? This will highlight your message in red to all members.",
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              FirestoreMethods().sendGroupEmergencyMessage(
                widget.groupId,
                "🚨 EMERGENCY! I need immediate help!",
              );
            },
            child: const Text("Send Alert"),
          ),
        ],
      ),
    );
  }

  void _showAttachmentsMenu() {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(
          "Group Attachments",
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              final pickedFile = await ImagePicker().pickImage(
                source: ImageSource.camera,
                imageQuality: 70,
              );
              if (pickedFile != null) {
                await FirestoreMethods().sendGroupImageMessage(
                  widget.groupId,
                  File(pickedFile.path),
                );
              }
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
              final pickedFile = await ImagePicker().pickImage(
                source: ImageSource.gallery,
                imageQuality: 70,
              );
              if (pickedFile != null) {
                await FirestoreMethods().sendGroupImageMessage(
                  widget.groupId,
                  File(pickedFile.path),
                );
              }
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.photo_fill, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Text(
                  "Gallery",
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              FilePickerResult? result = await FilePicker.platform.pickFiles(
                type: FileType.any,
              );
              if (result != null && result.files.single.path != null) {
                scaffoldMessenger.showSnackBar(
                  const SnackBar(content: Text("Uploading Document... ⏳")),
                );
                await FirestoreMethods().sendGroupDocumentMessage(
                  widget.groupId,
                  File(result.files.single.path!),
                  result.files.single.name,
                );
              }
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.doc_fill, color: Colors.blueAccent),
                const SizedBox(width: 8),
                Text(
                  "Document",
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              Position position = await Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.high,
                ),
              );
              await FirestoreMethods().sendGroupLocationMessage(
                widget.groupId,
                position.latitude,
                position.longitude,
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.location_solid,
                  color: Colors.blueAccent,
                ),
                const SizedBox(width: 8),
                Text(
                  "Location",
                  style: GoogleFonts.inter(color: Colors.blueAccent),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _showCreatePollDialog();
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.chart_bar_alt_fill,
                  color: Colors.teal,
                ),
                const SizedBox(width: 8),
                Text(
                  "Create Poll",
                  style: GoogleFonts.inter(color: Colors.teal),
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              _sendEmergencyAlert();
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.exclamationmark_triangle_fill,
                  color: CupertinoColors.destructiveRed,
                ),
                const SizedBox(width: 8),
                Text(
                  "Emergency Alert",
                  style: GoogleFonts.inter(
                    color: CupertinoColors.destructiveRed,
                  ),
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

  void _showMessageOptions(
    String messageId,
    bool isMe,
    bool isLastMessage,
    String msgText,
    String senderName,
    String messageType,
  ) {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        final List<String> emojis = ["❤️", "😂", "😮", "😢", "🙏", "👍"];
        return CupertinoAlertDialog(
          title: Text(
            "Message Actions",
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: emojis.map((emoji) {
                  return GestureDetector(
                    onTap: () async {
                      Navigator.pop(context);
                      await FirestoreMethods().updateGroupMessageReaction(
                        widget.groupId,
                        messageId,
                        emoji,
                      );
                    },
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            if (messageType == 'text' || messageType == 'image')
              CupertinoDialogAction(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() {
                    _replyingToMessage = {
                      'messageId': messageId,
                      'message': messageType == 'image'
                          ? '📷 Image'
                          : msgText.replaceFirst('STICKER:', 'Sticker '),
                      'senderName': senderName,
                    };
                  });
                },
                child: const Text("Reply"),
              ),
            if (amIAdmin &&
                (messageType == 'text' || messageType == 'emergency'))
              CupertinoDialogAction(
                onPressed: () async {
                  Navigator.pop(context);
                  await FirestoreMethods().pinGroupMessage(
                    widget.groupId,
                    msgText,
                  );
                },
                child: const Text(
                  "Pin Message",
                  style: TextStyle(color: Colors.orangeAccent),
                ),
              ),
            CupertinoDialogAction(
              onPressed: () async {
                Navigator.pop(context);
                await FirestoreMethods().deleteGroupMessage(
                  widget.groupId,
                  messageId,
                  isLastMessage,
                  forEveryone: false,
                );
              },
              child: const Text(
                "Delete for Me",
                style: TextStyle(color: Colors.grey),
              ),
            ),
            if (isMe || amIAdmin)
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () async {
                  Navigator.pop(context);
                  await FirestoreMethods().deleteGroupMessage(
                    widget.groupId,
                    messageId,
                    isLastMessage,
                    forEveryone: true,
                  );
                },
                child: const Text("Delete for Everyone"),
              ),
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPollCard(
    Map<String, dynamic> data,
    String messageId,
    bool isDark,
  ) {
    List<dynamic> options = data['options'] ?? [];
    int totalVotes = options.fold(
      0,
      (acc, item) => acc + (item['votes'] as List).length,
    );

    return Container(
      width: 250,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.chart_bar_fill,
                color: Colors.teal,
                size: 16,
              ),
              const SizedBox(width: 5),
              Text(
                "Group Poll",
                style: GoogleFonts.inter(
                  color: isDark ? Colors.white70 : Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            data['message'],
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 15.5,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(options.length, (index) {
            List votes = options[index]['votes'];
            double percent = totalVotes == 0 ? 0 : votes.length / totalVotes;
            bool iVoted = votes.contains(currentUid);
            return GestureDetector(
              onTap: () => FirestoreMethods().voteOnPoll(
                widget.groupId,
                messageId,
                index,
              ),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                height: 35,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[800] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: percent,
                      child: Container(
                        decoration: BoxDecoration(
                          color: iVoted
                              ? Colors.teal.withValues(alpha: 0.3)
                              : Colors.blueAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            options[index]['option'],
                            style: GoogleFonts.inter(
                              color: isDark ? Colors.white : Colors.black87,
                              fontWeight: iVoted
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            "${(percent * 100).toInt()}%",
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.grey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          Text(
            "$totalVotes Votes",
            style: GoogleFonts.inter(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentCard(
    String fileUrl,
    String fileName,
    bool isMe,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () async {
        if (await canLaunchUrl(Uri.parse(fileUrl))) {
          await launchUrl(
            Uri.parse(fileUrl),
            mode: LaunchMode.externalApplication,
          );
        }
      },
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.2)
              : (isDark ? Colors.grey[800] : Colors.grey[300]),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.doc_fill,
              color: Colors.redAccent,
              size: 36,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: isMe
                          ? Colors.white
                          : (isDark ? Colors.white : Colors.black87),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Document",
                    style: GoogleFonts.inter(
                      color: isMe ? Colors.white70 : Colors.grey,
                      fontSize: 11,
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

  Widget _buildLocationCard(String locationUrl, bool isMe, bool isDark) {
    return GestureDetector(
      onTap: () async {
        if (await canLaunchUrl(Uri.parse(locationUrl))) {
          await launchUrl(
            Uri.parse(locationUrl),
            mode: LaunchMode.externalApplication,
          );
        }
      },
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.2)
              : (isDark ? Colors.grey[800] : Colors.grey[300]),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Colors.green.withValues(alpha: 0.2),
              child: const Icon(
                CupertinoIcons.location_solid,
                color: Colors.green,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Live Location",
                    style: GoogleFonts.inter(
                      color: isMe
                          ? Colors.white
                          : (isDark ? Colors.white : Colors.black87),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Tap to view on Map",
                    style: GoogleFonts.inter(
                      color: isMe ? Colors.white70 : Colors.grey,
                      fontSize: 11,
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

  Widget _buildReplyQuoteWidget(Map<String, dynamic> replyData, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.black26 : Colors.black12,
        borderRadius: BorderRadius.circular(8),
        border: const Border(
          left: BorderSide(color: Colors.blueAccent, width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            replyData['senderName'] ?? 'User',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.blueAccent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            replyData['message'] ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  void _handleCallClicked(String type) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Banjara $type Calls coming soon! 🚀"),
        backgroundColor: Colors.blueAccent,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFFE5DDD5) : const Color(0xFFE5DDD5);

    return Scaffold(
      backgroundColor: isDark ? Colors.black : bgColor,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60.0),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: AppBar(
              backgroundColor: isDark
                  ? const Color(0xFF1F2C34).withValues(alpha: 0.9)
                  : const Color(0xFF008069).withValues(alpha: 0.9),
              elevation: 0.5,
              iconTheme: const IconThemeData(color: Colors.white),
              titleSpacing: 0,
              title: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullScreenImageViewer(
                          imageUrl: widget.groupPic,
                          tag: 'group_pic_${widget.groupId}',
                        ),
                      ),
                    ),
                    child: Hero(
                      tag: 'group_pic_${widget.groupId}',
                      child: CircleAvatar(
                        radius: 18,
                        backgroundImage: CachedNetworkImageProvider(
                          widget.groupPic,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GroupInfoScreen(
                            groupId: widget.groupId,
                            groupName: widget.groupName,
                            groupPic: widget.groupPic,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.groupName,
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Tap here for group info',
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(
                    CupertinoIcons.video_camera_solid,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: () => _handleCallClicked("Video"),
                ),
                IconButton(
                  icon: const Icon(
                    CupertinoIcons.phone_fill,
                    color: Colors.white,
                    size: 24,
                  ),
                  onPressed: () => _handleCallClicked("Audio"),
                ),
                if (amIAdmin)
                  IconButton(
                    icon: Icon(
                      isAdminOnly
                          ? CupertinoIcons.speaker_slash_fill
                          : CupertinoIcons.speaker_2_fill,
                      color: isAdminOnly ? Colors.redAccent : Colors.white,
                      size: 24,
                    ),
                    onPressed: () {
                      FirestoreMethods().toggleAdminOnlyMode(
                        widget.groupId,
                        !isAdminOnly,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAdminOnly
                                ? "Anyone can message now"
                                : "Only Admins can message now 🔇",
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.black : bgColor,
          image: DecorationImage(
            image: const NetworkImage(
              'https://user-images.githubusercontent.com/15075759/28719144-86dc0f70-73b1-11e7-911d-60d70fcded21.png',
            ),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              isDark
                  ? Colors.black.withValues(alpha: 0.8)
                  : Colors.white.withValues(alpha: 0.8),
              BlendMode.dstATop,
            ),
            opacity: 0.3,
          ),
        ),
        child: Column(
          children: [
            if (pinnedMessage != null && pinnedMessage!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.grey[850]
                      : Colors.blue.withValues(alpha: 0.1),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.grey.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.pin_fill,
                      color: Colors.orangeAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pinnedMessage!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    if (amIAdmin)
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.clear_circled,
                          size: 18,
                          color: Colors.grey,
                        ),
                        onPressed: () => FirestoreMethods().pinGroupMessage(
                          widget.groupId,
                          "",
                        ),
                      ),
                  ],
                ),
              ),

            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _groupMessagesStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CupertinoActivityIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade900
                              : const Color(0xFFFFF3C2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '👋 Welcome to Group Chat!\nSay hi to everyone.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    reverse: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: snapshot.data!.docs.length,
                    itemBuilder: (context, index) {
                      var doc = snapshot.data!.docs[index];
                      var data = doc.data() as Map<String, dynamic>;

                      List deletedFor = data['deletedFor'] ?? [];
                      if (deletedFor.contains(currentUid)) {
                        return const SizedBox.shrink();
                      }

                      bool isMe = data['senderId'] == currentUid;
                      String messageText = data['message'] ?? '';
                      String messageType = data['messageType'] ?? 'text';
                      String reactionEmoji = data['reaction'] ?? '';
                      String fileName = data['fileName'] ?? 'Document';
                      Map<String, dynamic>? repliedTo = data['repliedTo'];
                      bool isLastMessage = index == 0;

                      bool isImage = messageType == 'image';
                      bool isAudio = messageType == 'audio';
                      bool isDocument = messageType == 'document';
                      bool isLocation = messageType == 'location';
                      bool isEmergency = messageType == 'emergency';
                      bool isPoll = messageType == 'poll';

                      bool isSticker =
                          messageType == 'text' &&
                          messageText.startsWith('STICKER:');
                      String displayText = isSticker
                          ? messageText.replaceFirst('STICKER:', '')
                          : messageText;

                      Color bubbleColor = isEmergency
                          ? Colors.redAccent
                          : (isMe
                                ? (isDark
                                      ? const Color(0xFF005C4B)
                                      : const Color(0xFFD9FDD3))
                                : (isDark
                                      ? const Color(0xFF202C33)
                                      : Colors.white));

                      return FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('users')
                            .doc(data['senderId'])
                            .get(),
                        builder: (context, userSnap) {
                          String senderName = "User";
                          if (userSnap.hasData && userSnap.data!.exists) {
                            senderName =
                                (userSnap.data!.data()
                                    as Map<String, dynamic>)['username'] ??
                                'User';
                          }

                          return Dismissible(
                            key: ValueKey(doc.id),
                            direction: DismissDirection.startToEnd,
                            confirmDismiss: (direction) async {
                              setState(
                                () => _replyingToMessage = {
                                  'messageId': doc.id,
                                  'message':
                                      (isImage ||
                                          isAudio ||
                                          isDocument ||
                                          isLocation ||
                                          isPoll)
                                      ? 'Attachment 📎'
                                      : (isSticker
                                            ? 'Sticker $displayText'
                                            : displayText),
                                  'senderName': isMe ? 'You' : senderName,
                                },
                              );
                              return false;
                            },
                            background: Container(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 20),
                              child: const Icon(
                                CupertinoIcons.reply,
                                color: Colors.blueAccent,
                              ),
                            ),
                            child: Align(
                              alignment: isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: GestureDetector(
                                onLongPress: () => _showMessageOptions(
                                  doc.id,
                                  isMe,
                                  isLastMessage,
                                  messageText,
                                  senderName,
                                  messageType,
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 4,
                                      ),
                                      padding:
                                          (isImage ||
                                              isAudio ||
                                              isDocument ||
                                              isLocation ||
                                              isPoll ||
                                              isSticker)
                                          ? EdgeInsets.zero
                                          : const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.of(context).size.width *
                                            0.75,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (isImage ||
                                                isAudio ||
                                                isDocument ||
                                                isLocation ||
                                                isPoll ||
                                                isSticker)
                                            ? Colors.transparent
                                            : bubbleColor,
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(16),
                                          topRight: const Radius.circular(16),
                                          bottomLeft: Radius.circular(
                                            isMe ? 16 : 4,
                                          ),
                                          bottomRight: Radius.circular(
                                            isMe ? 4 : 16,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (!isMe && !isPoll && !isSticker)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4.0,
                                                left: 2,
                                                top: 2,
                                              ),
                                              child: Text(
                                                senderName,
                                                style: GoogleFonts.inter(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                  color: isEmergency
                                                      ? Colors.white
                                                      : (isDark
                                                            ? Colors.blue[300]
                                                            : Colors
                                                                  .orange[700]),
                                                ),
                                              ),
                                            ),
                                          if (repliedTo != null)
                                            _buildReplyQuoteWidget(
                                              repliedTo,
                                              isDark,
                                            ),

                                          if (isImage)
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              child: CachedNetworkImage(
                                                imageUrl: messageText,
                                                width: 220,
                                                height: 220,
                                                fit: BoxFit.cover,
                                                placeholder: (context, url) =>
                                                    Container(
                                                      width: 220,
                                                      height: 220,
                                                      color: Colors.grey[800],
                                                      child: const Center(
                                                        child:
                                                            CupertinoActivityIndicator(),
                                                      ),
                                                    ),
                                              ),
                                            )
                                          else if (isAudio)
                                            Card(
                                              color: bubbleColor,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              margin: EdgeInsets.zero,
                                              child: VoicePlayerBubble(
                                                audioUrl: messageText,
                                                isMe: isMe,
                                              ),
                                            )
                                          else if (isDocument)
                                            _buildDocumentCard(
                                              messageText,
                                              fileName,
                                              isMe,
                                              isDark,
                                            )
                                          else if (isLocation)
                                            _buildLocationCard(
                                              messageText,
                                              isMe,
                                              isDark,
                                            )
                                          else if (isPoll)
                                            _buildPollCard(data, doc.id, isDark)
                                          else if (isEmergency)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  CupertinoIcons
                                                      .exclamationmark_triangle_fill,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    messageText,
                                                    style: GoogleFonts.inter(
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          else if (isSticker)
                                            Text(
                                              displayText,
                                              style: const TextStyle(
                                                fontSize: 70,
                                              ),
                                            )
                                          else
                                            Text(
                                              displayText,
                                              style: GoogleFonts.inter(
                                                color: isMe
                                                    ? (isDark
                                                          ? Colors.white
                                                          : Colors.black87)
                                                    : (isDark
                                                          ? Colors.white
                                                          : Colors.black87),
                                                fontSize: 15.5,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (reactionEmoji.isNotEmpty)
                                      Positioned(
                                        bottom: -2,
                                        right: isMe ? 20 : null,
                                        left: !isMe ? 20 : null,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? Colors.grey[850]
                                                : Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.1,
                                                ),
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            reactionEmoji,
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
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

            if (_replyingToMessage != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[900] : Colors.grey[200],
                  border: const Border(
                    top: BorderSide(color: Colors.grey, width: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.reply,
                      color: Colors.blueAccent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Replying to ${_replyingToMessage!['senderName']}",
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.blueAccent,
                            ),
                          ),
                          Text(
                            _replyingToMessage!['message'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        CupertinoIcons.clear_circled_solid,
                        size: 20,
                        color: Colors.grey,
                      ),
                      onPressed: () =>
                          setState(() => _replyingToMessage = null),
                    ),
                  ],
                ),
              ),

            if (isAdminOnly && !amIAdmin)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 15),
                color: isDark ? Colors.grey[900] : Colors.grey[200],
                alignment: Alignment.center,
                child: Text(
                  "Only admins can send messages",
                  style: GoogleFonts.inter(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            else
              ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    color: (isDark ? Colors.black : Colors.transparent)
                        .withValues(alpha: 0.8),
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.grey[900]
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                child: Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        Icons.emoji_emotions_outlined,
                                        size: 26,
                                        color: Colors.grey[600],
                                      ),
                                      onPressed: _showStickerPicker,
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _messageController,
                                        style: GoogleFonts.inter(
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                        ),
                                        maxLines: 4,
                                        minLines: 1,
                                        decoration: InputDecoration(
                                          hintText: _isRecording
                                              ? 'Recording audio...'
                                              : 'Message',
                                          hintStyle: GoogleFonts.inter(
                                            color: Colors.grey,
                                          ),
                                          border: InputBorder.none,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                vertical: 10,
                                              ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        CupertinoIcons.paperclip,
                                        size: 24,
                                        color: Colors.grey[600],
                                      ),
                                      onPressed: _showAttachmentsMenu,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _isTextEmpty
                                ? GestureDetector(
                                    onLongPressStart: (_) =>
                                        _startGroupRecording(),
                                    onLongPressEnd: (_) =>
                                        _stopGroupRecording(),
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: _isRecording
                                            ? Colors.redAccent
                                            : const Color(0xFF008069),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _isRecording
                                            ? CupertinoIcons.mic_fill
                                            : CupertinoIcons.mic,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  )
                                : GestureDetector(
                                    onTap: _sendGroupMsg,
                                    child: const CircleAvatar(
                                      radius: 24,
                                      backgroundColor: Color(0xFF008069),
                                      child: Icon(
                                        Icons.send,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
