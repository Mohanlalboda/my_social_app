// lib/screens/add_post/add_reel_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_video_player_plus/cached_video_player_plus.dart';

import '../../services/global_upload_service.dart';

class AddReelScreen extends StatefulWidget {
  const AddReelScreen({super.key});
  @override
  State<AddReelScreen> createState() => _AddReelScreenState();
}

class _AddReelScreenState extends State<AddReelScreen> {
  File? _videoFile;
  CachedVideoPlayerPlus? _videoPlayer;
  final TextEditingController _captionController = TextEditingController();
  String _selectedPrivacy = 'everyone';

  Future<void> _selectVideo() async {
    final pickedFile = await ImagePicker().pickVideo(
      source: ImageSource.gallery,
    );
    if (pickedFile != null) {
      File videoFile = File(pickedFile.path);
      int videoDurationInSeconds = 0;

      // 🌟 వీడియో ఫార్మాట్ ఫెయిల్ అయినా యాప్ ఆగిపోకుండా Try-Catch
      try {
        VideoPlayerController controller = VideoPlayerController.file(
          videoFile,
        );
        await controller.initialize();
        videoDurationInSeconds = controller.value.duration.inSeconds;
        await controller.dispose();
      } catch (e) {
        debugPrint("Format not fully supported, but continuing...");
        videoDurationInSeconds = 60; // డిఫాల్ట్ గా బైపాస్
      }

      if (!mounted) return;

      // 🌟 Maximum 5 mins (300s) Condition
      if (videoDurationInSeconds > 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("⚠️ Reel cannot be longer than 5 minutes."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      _initializeVideo(videoFile);
    }
  }

  void _initializeVideo(File video) {
    _videoPlayer?.dispose();
    _videoPlayer = CachedVideoPlayerPlus.file(video)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _videoFile = video);
        _videoPlayer?.controller.play();
        _videoPlayer?.controller.setLooping(true);
      });
  }

  void _uploadReel() {
    if (_videoFile == null || _captionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select a video and write a caption! ⚠️"),
        ),
      );
      return;
    }

    // 🌟 గ్లోబల్ కి పంపుతున్నాం (అది కంప్రెస్ చేసుకుని అప్లోడ్ చేస్తుంది)
    GlobalUploadService.startUpload(
      type: "Reel",
      caption: _captionController.text.trim(),
      file: _videoFile!,
      privacy: _selectedPrivacy,
    );

    Navigator.pop(context);
  }

  @override
  void dispose() {
    _videoPlayer?.dispose();
    _captionController.dispose();
    super.dispose();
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
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          'Add Reel',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: textColor,
          ),
        ),
        actions: [
          if (_videoFile != null)
            TextButton(
              onPressed: _uploadReel,
              child: Text(
                'Share',
                style: GoogleFonts.inter(
                  color: Colors.blueAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
        ],
      ),
      body: _videoFile == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    CupertinoIcons.play_rectangle_fill,
                    size: 70,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 20),
                  CupertinoButton(
                    color: Colors.blueAccent,
                    borderRadius: BorderRadius.circular(30),
                    onPressed: _selectVideo,
                    child: Text(
                      "Select Video from Gallery",
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _videoPlayer != null && _videoPlayer!.isInitialized
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height * 0.45,
                              child: AspectRatio(
                                aspectRatio:
                                    _videoPlayer!.controller.value.aspectRatio,
                                child: VideoPlayer(_videoPlayer!.controller),
                              ),
                            ),
                          )
                        : const SizedBox(
                            height: 200,
                            child: Center(child: CupertinoActivityIndicator()),
                          ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1C1C1E)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TextField(
                        controller: _captionController,
                        maxLines: 3,
                        style: GoogleFonts.inter(color: textColor),
                        decoration: InputDecoration(
                          hintText: "Write a catchy caption...",
                          hintStyle: GoogleFonts.inter(color: Colors.grey),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Icon(
                          CupertinoIcons.lock_shield_fill,
                          color: Colors.grey.shade500,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Who can see this?",
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text("🌍 Everyone"),
                          selected: _selectedPrivacy == 'everyone',
                          selectedColor: Colors.blueAccent.withValues(
                            alpha: 0.2,
                          ),
                          onSelected: (val) =>
                              setState(() => _selectedPrivacy = 'everyone'),
                        ),
                        const SizedBox(width: 12),
                        ChoiceChip(
                          label: const Text("👥 Friends Only"),
                          selected: _selectedPrivacy == 'friends',
                          selectedColor: Colors.blueAccent.withValues(
                            alpha: 0.2,
                          ),
                          onSelected: (val) =>
                              setState(() => _selectedPrivacy = 'friends'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
