// lib/screens/home/widgets/add_post_bottom_sheet.dart

import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_editor_plus/image_editor_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../services/global_upload_service.dart';

class AddPostBottomSheet extends StatelessWidget {
  final VoidCallback onPostUploaded;
  const AddPostBottomSheet({super.key, required this.onPostUploaded});

  void _openUploadFinalizeSheet(
    BuildContext parentContext,
    dynamic fileData,
    String postType,
  ) {
    final TextEditingController captionController = TextEditingController();
    final isDark = Theme.of(parentContext).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    String title = postType == 'reel'
        ? 'New Reel 🎬'
        : (postType == 'audio' ? 'Audio Post 🎙️' : 'New Post 📸');
    String hint = postType == 'audio'
        ? 'Write something about this voice note...'
        : 'Write a caption or add #hashtags...';
    String selectedPrivacy = 'everyone';

    bool hasCopyrightConsent = false;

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
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
            top: 16,
            left: 20,
            right: 20,
          ),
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
                    title,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
                ),
                child: TextField(
                  controller: captionController,
                  maxLines: 4,
                  autofocus: true,
                  style: GoogleFonts.inter(fontSize: 14.5, color: textColor),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(color: Colors.grey.shade500),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  ChoiceChip(
                    label: const Text("🌍 Everyone"),
                    selected: selectedPrivacy == 'everyone',
                    selectedColor: Colors.blueAccent.withValues(alpha: 0.2),
                    onSelected: (val) =>
                        setSheetState(() => selectedPrivacy = 'everyone'),
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    label: const Text("👥 Friends Only"),
                    selected: selectedPrivacy == 'friends',
                    selectedColor: Colors.blueAccent.withValues(alpha: 0.2),
                    onSelected: (val) =>
                        setSheetState(() => selectedPrivacy = 'friends'),
                  ),
                ],
              ),
              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: CheckboxListTile(
                  value: hasCopyrightConsent,
                  onChanged: (val) =>
                      setSheetState(() => hasCopyrightConsent = val!),
                  activeColor: Colors.redAccent,
                  title: Text(
                    "Copyright Declaration",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent.shade200,
                    ),
                  ),
                  subtitle: Text(
                    "I confirm that I own the rights to this content (including music/audio) or have permission to upload it. I take full legal responsibility for any copyright infringement.",
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hasCopyrightConsent
                        ? Colors.blueAccent
                        : Colors.grey,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: hasCopyrightConsent
                      ? () {
                          String captionText = captionController.text.trim();
                          Navigator.pop(sheetCtx);
                          if (parentContext.mounted)
                            Navigator.pop(parentContext);

                          // 🌟 ఇక్కడ నుండి డైరెక్ట్ గా గ్లోబల్ కి వెళ్తుంది (అక్కడే కంప్రెస్ అవుతుంది)
                          GlobalUploadService.startUpload(
                            type: postType == 'image'
                                ? 'Post'
                                : (postType == 'reel' ? 'Reel' : 'Audio'),
                            caption: captionText,
                            file: fileData is List ? fileData.first : fileData,
                            privacy: selectedPrivacy,
                          );
                          onPostUploaded();
                        }
                      : null,
                  child: Text(
                    'Publish Now',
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
      ),
    );
  }

  void _showAudioRecordSheet(BuildContext parentContext) {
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
          builder: (BuildContext context, StateSetter setModalState) {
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
                    'Record Audio Post 🎙️',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRecording
                        ? 'Recording: ${recordSeconds}s 🔴 (Max 5 mins)'
                        : (recordedFilePath != null
                              ? 'Recording Completed! (${recordSeconds}s) 🎧'
                              : 'Tap Microphone to Start'),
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
                        if (recordSeconds < 10) {
                          scaffoldMessenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                "⚠️ Audio must be at least 10 seconds long.",
                              ),
                              backgroundColor: Colors.orange,
                            ),
                          );
                          return;
                        }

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
                              CupertinoIcons.pencil,
                              color: Colors.white,
                              size: 18,
                            ),
                            label: Text(
                              'Next',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () async {
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              _openUploadFinalizeSheet(
                                parentContext,
                                File(recordedFilePath!),
                                'audio',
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
            'Create New',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),

          _buildPremiumListTile(
            icon: CupertinoIcons.photo_on_rectangle,
            color: Colors.green,
            title: 'Post',
            subtitle: 'Share photos from your gallery',
            onTap: () async {
              final pickedFiles = await ImagePicker().pickMultiImage(
                imageQuality: 75,
              );

              if (pickedFiles.isNotEmpty) {
                if (!context.mounted) return;
                List<File> rawFiles = pickedFiles
                    .map((x) => File(x.path))
                    .toList();

                if (rawFiles.length == 1) {
                  Uint8List imageData = await rawFiles.first.readAsBytes();
                  if (!context.mounted) return;
                  var editedImage = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ImageEditor(image: imageData),
                    ),
                  );

                  if (editedImage != null) {
                    final tempDir = Directory.systemTemp;
                    final tempFile = File(
                      '${tempDir.path}/edited_post_${DateTime.now().millisecondsSinceEpoch}.jpg',
                    );
                    await tempFile.writeAsBytes(editedImage as Uint8List);
                    rawFiles = [tempFile];
                  } else {
                    return;
                  }
                } else {
                  var updatedFiles = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          MultiImagePreviewScreen(files: rawFiles),
                    ),
                  );

                  if (updatedFiles != null && updatedFiles is List<File>) {
                    rawFiles = updatedFiles;
                  } else {
                    return;
                  }
                }

                if (!context.mounted) return;
                _openUploadFinalizeSheet(context, rawFiles, 'image');
              }
            },
          ),

          _buildPremiumListTile(
            icon: CupertinoIcons.play_rectangle_fill,
            color: const Color(0xFFE1306C),
            title: 'Reel',
            subtitle: 'Share videos from your gallery',
            onTap: () async {
              final pickedFile = await ImagePicker().pickVideo(
                source: ImageSource.gallery,
              );

              if (pickedFile != null) {
                File originalFile = File(pickedFile.path);
                int videoDurationInSeconds = 0;

                try {
                  VideoPlayerController controller = VideoPlayerController.file(
                    originalFile,
                  );
                  await controller.initialize();
                  videoDurationInSeconds = controller.value.duration.inSeconds;
                  await controller.dispose();
                } catch (e) {
                  debugPrint("Format issue skipped: $e");
                  videoDurationInSeconds = 60; // 🌟 బైపాస్
                }

                if (!context.mounted) return;

                if (videoDurationInSeconds > 300) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("⚠️ Reel cannot be longer than 5 minutes."),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                // 🌟 ఇక్కడ డైరెక్ట్ గా గ్లోబల్ కి పంపుతాం. అది కంప్రెస్ చేసి అప్లోడ్ చేస్తుంది.
                _openUploadFinalizeSheet(context, originalFile, 'reel');
              }
            },
          ),

          _buildPremiumListTile(
            icon: CupertinoIcons.mic_fill,
            color: Colors.orangeAccent,
            title: 'Audio Post',
            subtitle: 'Record or upload a voice note',
            onTap: () => _showAudioRecordSheet(context),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildPremiumListTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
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
        style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15),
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

// 🌟 Multi Image Preview Screen
class MultiImagePreviewScreen extends StatefulWidget {
  final List<File> files;
  const MultiImagePreviewScreen({super.key, required this.files});

  @override
  State<MultiImagePreviewScreen> createState() =>
      _MultiImagePreviewScreenState();
}

class _MultiImagePreviewScreenState extends State<MultiImagePreviewScreen> {
  int _currentIndex = 0;
  late List<File> _currentFiles;

  @override
  void initState() {
    super.initState();
    _currentFiles = List.from(widget.files);
  }

  Future<void> _editCurrentPhoto() async {
    File currentFile = _currentFiles[_currentIndex];
    Uint8List imageData = await currentFile.readAsBytes();

    if (!mounted) return;
    var editedImage = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ImageEditor(image: imageData)),
    );

    if (editedImage != null) {
      final tempDir = Directory.systemTemp;
      final tempFile = File(
        '${tempDir.path}/edited_post_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(editedImage as Uint8List);

      setState(() {
        _currentFiles[_currentIndex] = tempFile;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          "${_currentIndex + 1} / ${_currentFiles.length}",
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.pencil, color: Colors.white),
            tooltip: 'Edit Current Photo',
            onPressed: _editCurrentPhoto,
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, _currentFiles),
            child: const Text(
              "Done",
              style: TextStyle(
                color: Colors.blueAccent,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: PageView.builder(
        itemCount: _currentFiles.length,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);
        },
        itemBuilder: (context, index) {
          return InteractiveViewer(
            child: Center(
              child: Image.file(_currentFiles[index], fit: BoxFit.contain),
            ),
          );
        },
      ),
    );
  }
}
