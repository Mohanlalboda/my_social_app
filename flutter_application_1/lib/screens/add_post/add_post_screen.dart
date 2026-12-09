// lib/screens/add_post/add_post_screen.dart

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_editor_plus/image_editor_plus.dart';
import '../../services/firestore_methods.dart';

class AddPostScreen extends StatefulWidget {
  const AddPostScreen({super.key});
  @override
  State<AddPostScreen> createState() => _AddPostScreenState();
}

class _AddPostScreenState extends State<AddPostScreen> {
  File? _image;
  final TextEditingController _descriptionController = TextEditingController();
  String _selectedPrivacy = 'everyone';

  Future<void> _openPhotoEditor(String path) async {
    File file = File(path);
    Uint8List imageData = await file.readAsBytes();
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
      await tempFile.writeAsBytes(editedImage);

      if (mounted)
        setState(() {
          _image = tempFile;
        });
    } else {
      if (mounted)
        setState(() {
          _image = File(path);
        });
    }
  }

  // 🌟 THE FIX: పాపప్ లేకుండా డైరెక్ట్ గా గ్యాలరీ ఓపెన్ చేసే లాజిక్
  Future<void> _selectMedia() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
    );
    if (pickedFile != null) await _openPhotoEditor(pickedFile.path);
  }

  void _postMedia() async {
    if (_image == null || _descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select media and write a caption! ⚠️"),
        ),
      );
      return;
    }

    String caption = _descriptionController.text.trim();
    File fileToUpload = _image!;
    String privacy = _selectedPrivacy;

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "Publishing Post... ⏳",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.blueAccent,
      ),
    );

    try {
      String res = await FirestoreMethods().uploadPost(caption, [
        fileToUpload,
      ], privacy: privacy);

      if (!mounted) return;

      if (res == "success") {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Post Published Successfully! 🎉",
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to publish: $res"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Upload Failed! ⚠️"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return _image == null
        ? Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    CupertinoIcons.photo_on_rectangle,
                    size: 70,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 20),
                  CupertinoButton(
                    color: Colors.blueAccent,
                    borderRadius: BorderRadius.circular(30),
                    onPressed: _selectMedia,
                    child: Text(
                      "Choose from Gallery",
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          )
        : Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            appBar: AppBar(
              backgroundColor: isDark ? Colors.black : Colors.white,
              elevation: 0,
              centerTitle: true,
              leading: IconButton(
                icon: Icon(CupertinoIcons.back, color: textColor),
                onPressed: () => setState(() => _image = null),
              ),
              title: Text(
                'New Photo Post',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _postMedia,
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
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 80,
                            width: 80,
                            child: Image.file(_image!, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _descriptionController,
                            style: GoogleFonts.inter(
                              color: textColor,
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Write a caption...',
                              hintStyle: GoogleFonts.inter(color: Colors.grey),
                              border: InputBorder.none,
                            ),
                            maxLines: 4,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 10),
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
