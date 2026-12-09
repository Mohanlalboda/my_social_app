// lib/screens/home/widgets/add_story_bottom_sheet.dart

import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:path_provider/path_provider.dart';

import '../../../services/global_upload_service.dart';
import '../text_story_screen.dart';

class AddStoryBottomSheet extends StatefulWidget {
  final String myVillage;
  const AddStoryBottomSheet({super.key, required this.myVillage});

  @override
  State<AddStoryBottomSheet> createState() => _AddStoryBottomSheetState();
}

class _AddStoryBottomSheetState extends State<AddStoryBottomSheet> {
  String _selectedPrivacy = 'everyone';

  void _openStoryFinalizeSheet(
    BuildContext parentContext,
    List<XFile> pickedFiles,
    String privacy,
  ) {
    final TextEditingController captionController = TextEditingController();
    final isDark = Theme.of(parentContext).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;
    bool isEmergency = false;

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              top: 16,
              left: 20,
              right: 20,
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'New Story ✨',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(sheetCtx),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(CupertinoIcons.clear, size: 16),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.grey.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(pickedFiles.first.path),
                            width: 65,
                            height: 65,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Container(
                              width: 65,
                              height: 65,
                              color: Colors.grey.shade800,
                              child: const Icon(
                                CupertinoIcons.video_camera,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: TextField(
                            controller: captionController,
                            maxLines: 3,
                            autofocus: false,
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              color: textColor,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Add a caption...',
                              hintStyle: TextStyle(color: Colors.grey.shade500),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),

                  Container(
                    decoration: BoxDecoration(
                      color: isEmergency
                          ? Colors.redAccent.withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isEmergency
                            ? Colors.redAccent
                            : Colors.grey.withValues(alpha: 0.2),
                      ),
                    ),
                    child: SwitchListTile(
                      activeThumbColor: Colors.white,
                      activeTrackColor: Colors.redAccent,
                      title: Text(
                        "🚨 Mark as Emergency / SOS",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: isEmergency
                              ? Colors.redAccent
                              : (isDark ? Colors.white : Colors.black),
                        ),
                      ),
                      subtitle: Text(
                        "Alerts local users immediately with a red ring",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      value: isEmergency,
                      onChanged: (val) {
                        setSheetState(() => isEmergency = val);
                      },
                    ),
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isEmergency
                            ? Colors.redAccent
                            : Colors.blueAccent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        String captionText = captionController.text.trim();
                        Navigator.pop(sheetCtx);
                        if (parentContext.mounted) {
                          Navigator.pop(parentContext);
                        }

                        // 🌟 గ్లోబల్ సర్వీస్‌కి పంపుతున్నాం (StoryVideo లేదా StoryImage గా)
                        for (var file in pickedFiles) {
                          String path = file.path.toLowerCase();
                          String uploadType = (path.endsWith('.mp4') ||
                                  path.endsWith('.mov') ||
                                  path.endsWith('.avi') ||
                                  path.endsWith('.mkv'))
                              ? "StoryVideo"
                              : "StoryImage";

                          GlobalUploadService.startUpload(
                            type: uploadType,
                            caption: captionText,
                            file: File(file.path),
                            privacy: privacy,
                            isEmergency: isEmergency,
                          );
                        }
                      },
                      child: Text(
                        isEmergency ? 'Send SOS Alert 🚨' : 'Share Story 🚀',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAudioRecordSheet(
    BuildContext parentContext, {
    required String privacy,
  }) {
    int recordSeconds = 0;
    Timer? recordTimer;
    bool isRecording = false;
    String? recordedFilePath;
    final AudioRecorder audioRecorder = AudioRecorder();
    final scaffoldMessenger = ScaffoldMessenger.of(parentContext);
    final isDark = Theme.of(parentContext).brightness == Brightness.dark;

    showModalBottomSheet(
      context: parentContext,
      isDismissible: false,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext modalCtx, StateSetter setModalState) {
            return Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Voice Story 🎙️',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRecording
                        ? 'Recording: ${recordSeconds}s / 300s 🔴'
                        : (recordedFilePath != null
                              ? 'Audio Ready! 🎧'
                              : 'Tap Microphone to Record'),
                    style: GoogleFonts.inter(
                      color: isRecording ? Colors.redAccent : Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 30),
                  GestureDetector(
                    onTap: () async {
                      if (!isRecording) {
                        if (await audioRecorder.hasPermission()) {
                          final Directory tempDir =
                              await getTemporaryDirectory();
                          final String path =
                              '${tempDir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
                          await audioRecorder.start(
                            const RecordConfig(encoder: AudioEncoder.aacLc),
                            path: path,
                          );
                          setModalState(() {
                            isRecording = true;
                            recordSeconds = 0;
                            recordedFilePath = null;
                          });
                          recordTimer = Timer.periodic(
                            const Duration(seconds: 1),
                            (timer) async {
                              if (recordSeconds >= 300) {
                                timer.cancel();
                                String? path = await audioRecorder.stop();
                                setModalState(() {
                                  isRecording = false;
                                  recordedFilePath = path;
                                });
                              } else {
                                setModalState(() => recordSeconds++);
                              }
                            },
                          );
                        } else {
                          scaffoldMessenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                "Microphone Permission Required! 🎤",
                              ),
                            ),
                          );
                        }
                      } else {
                        recordTimer?.cancel();
                        String? path = await audioRecorder.stop();
                        setModalState(() {
                          isRecording = false;
                          recordedFilePath = path;
                        });
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: isRecording
                            ? Colors.redAccent.withValues(alpha: 0.15)
                            : (recordedFilePath != null
                                  ? Colors.blue.withValues(alpha: 0.15)
                                  : Colors.green.withValues(alpha: 0.15)),
                        shape: BoxShape.circle,
                      ),
                      child: CircleAvatar(
                        radius: 35,
                        backgroundColor: isRecording
                            ? Colors.redAccent
                            : (recordedFilePath != null
                                  ? Colors.blueAccent
                                  : Colors.green),
                        child: Icon(
                          isRecording
                              ? CupertinoIcons.stop_fill
                              : (recordedFilePath != null
                                    ? CupertinoIcons.check_mark
                                    : CupertinoIcons.mic_fill),
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),

                  if (!isRecording && recordedFilePath == null) ...[
                    const Text(
                      "OR",
                      style: TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? Colors.grey.shade800
                            : Colors.grey.shade200,
                        foregroundColor: isDark ? Colors.white : Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(
                        CupertinoIcons.folder_fill,
                        color: Colors.orangeAccent,
                      ),
                      label: const Text("Choose Audio from Files 📁"),
                      onPressed: () async {
                        FilePickerResult? result = await FilePicker.platform
                            .pickFiles(type: FileType.audio);
                        if (result != null &&
                            result.files.single.path != null) {
                          recordTimer?.cancel();
                          setModalState(() {
                            recordedFilePath = result.files.single.path;
                          });
                        }
                      },
                    ),
                  ],

                  const SizedBox(height: 25),
                  if (recordedFilePath != null && !isRecording)
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              recordTimer?.cancel();
                              Navigator.pop(ctx);
                            },
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.inter(
                                color: Colors.grey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              CupertinoIcons.cloud_upload,
                              color: Colors.white,
                              size: 18,
                            ),
                            label: Text(
                              'Share Story',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () async {
                              recordTimer?.cancel();
                              Navigator.pop(ctx);
                              if (parentContext.mounted) {
                                Navigator.pop(parentContext);
                              }

                              // 🌟 THE FIX: "StoryAudio" అని పంపుతున్నాం కాబట్టి స్టోరీలోనే వస్తుంది!
                              GlobalUploadService.startUpload(
                                type: "StoryAudio",
                                caption: "Voice Note 🎙️",
                                file: File(recordedFilePath!),
                                privacy: privacy,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 15),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() => audioRecorder.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    String displayVillage = widget.myVillage.trim().isEmpty
        ? "My Village"
        : widget.myVillage;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StatefulBuilder(
      builder: (context, setModalState) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'Share to Story ✨',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setModalState(() => _selectedPrivacy = 'everyone'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedPrivacy == 'everyone'
                                ? (isDark ? Colors.grey.shade800 : Colors.white)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Text(
                              '🌍 Everyone',
                              style: GoogleFonts.inter(
                                color: _selectedPrivacy == 'everyone'
                                    ? (isDark ? Colors.white : Colors.black)
                                    : Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setModalState(() => _selectedPrivacy = 'friends'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedPrivacy == 'friends'
                                ? (isDark ? Colors.grey.shade800 : Colors.white)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Text(
                              '👥 Friends',
                              style: GoogleFonts.inter(
                                color: _selectedPrivacy == 'friends'
                                    ? Colors.blueAccent
                                    : Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setModalState(() => _selectedPrivacy = 'village');
                          if (widget.myVillage.isEmpty) {
                            scaffoldMessenger.showSnackBar(
                              const SnackBar(
                                content: Text("Village is empty! 🏕️"),
                              ),
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedPrivacy == 'village'
                                ? (isDark ? Colors.grey.shade800 : Colors.white)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Text(
                              '🏕️ $displayVillage',
                              style: GoogleFonts.inter(
                                color: _selectedPrivacy == 'village'
                                    ? Colors.green
                                    : Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),

              Column(
                children: [
                  _buildPremiumListTile(
                    icon: CupertinoIcons.photo_on_rectangle,
                    color: Colors.purpleAccent,
                    title: 'Photos & Videos',
                    subtitle: 'Share from gallery',
                    onTap: () async {
                      final nav = Navigator.of(context);
                      final parentCtx = context;
                      final List<XFile> pickedFiles = await ImagePicker()
                          .pickMultipleMedia();
                      if (!parentCtx.mounted) return;
                      if (pickedFiles.isNotEmpty) {
                        for (var file in pickedFiles) {
                          if (file.path.toLowerCase().endsWith('.mp4') ||
                              file.path.toLowerCase().endsWith('.mov')) {
                            try {
                              VideoPlayerController controller =
                                  VideoPlayerController.file(File(file.path));
                              await controller.initialize();
                              if (controller.value.duration.inSeconds > 300) {
                                if (!parentCtx.mounted) return;
                                ScaffoldMessenger.of(parentCtx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        "⚠️ Video cannot be longer than 5 minutes."),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                                await controller.dispose();
                                return;
                              }
                              await controller.dispose();
                            } catch (e) {
                              // Ignore format errors
                            }
                          }
                        }

                        if (!parentCtx.mounted) return;
                        nav.pop();
                        _openStoryFinalizeSheet(
                          parentCtx,
                          pickedFiles,
                          _selectedPrivacy,
                        );
                      }
                    },
                  ),
                  _buildPremiumListTile(
                    icon: CupertinoIcons.textformat_size,
                    color: Colors.orangeAccent,
                    title: 'Text Status',
                    subtitle: 'Write updates with colors',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TextStoryScreen(),
                        ),
                      );
                    },
                  ),
                  _buildPremiumListTile(
                    icon: CupertinoIcons.mic_fill,
                    color: Colors.green,
                    title: 'Audio Story',
                    subtitle: 'Record a voice status',
                    onTap: () {
                      final parentCtx = context;
                      Navigator.pop(context);
                      _showAudioRecordSheet(
                        parentCtx,
                        privacy: _selectedPrivacy,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPremiumListTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
      ),
      trailing: Icon(
        CupertinoIcons.chevron_right,
        color: Colors.grey.shade400,
        size: 16,
      ),
      onTap: onTap,
    );
  }
}