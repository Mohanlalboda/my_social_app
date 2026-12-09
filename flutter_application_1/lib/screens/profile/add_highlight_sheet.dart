// lib/screens/profile/add_highlight_sheet.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/firestore_methods.dart';

class AddHighlightSheet extends StatefulWidget {
  const AddHighlightSheet({super.key});

  @override
  State<AddHighlightSheet> createState() => _AddHighlightSheetState();
}

class _AddHighlightSheetState extends State<AddHighlightSheet> {
  final TextEditingController _titleController = TextEditingController();
  File? _coverImage;
  final List<File> _selectedMedias = [];
  bool _isLoading = false;

  final LinearGradient _instaGradient = const LinearGradient(
    colors: [
      Color(0xFF833AB4),
      Color(0xFFE1306C),
      Color(0xFFF56040),
      Color(0xFFFFDC80),
    ],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  Future<void> _pickCoverImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
    );
    if (pickedFile != null) {
      setState(() => _coverImage = File(pickedFile.path));
    }
  }

  Future<void> _pickMultipleMedia() async {
    final List<XFile> pickedFiles = await ImagePicker().pickMultipleMedia(
      imageQuality: 75,
    );
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _selectedMedias.addAll(pickedFiles.map((e) => File(e.path)).toList());
      });
    }
  }

  void _removeMedia(int index) {
    setState(() {
      _selectedMedias.removeAt(index);
    });
  }

  void _saveHighlight() async {
    if (_coverImage == null ||
        _selectedMedias.isEmpty ||
        _titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Cover Image, Title, and at least 1 Photo are required! ⚠️",
          ),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    String res = await FirestoreMethods().createHighlight(
      _titleController.text.trim(),
      _coverImage!,
      _selectedMedias,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res == "success") {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Highlight created successfully! 🎉"),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: $res"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(
          top: 16,
          left: 20,
          right: 20,
          bottom: 30,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 🌟 1. Drag Handle & Header
            Center(
              child: Container(
                width: 45,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'New Highlight ✨',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: textColor,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.clear,
                      size: 16,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),

            // 🌟 2. Cover Image Selector (Insta Ring Effect)
            Center(
              child: GestureDetector(
                onTap: _pickCoverImage,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _coverImage != null ? _instaGradient : null,
                        color: _coverImage == null
                            ? Colors.grey.withValues(alpha: 0.2)
                            : null,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: bgColor,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade200,
                          backgroundImage: _coverImage != null
                              ? FileImage(_coverImage!)
                              : null,
                          child: _coverImage == null
                              ? Icon(
                                  CupertinoIcons.camera_fill,
                                  color: Colors.grey.shade500,
                                  size: 30,
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Edit Cover",
                      style: GoogleFonts.inter(
                        color: Colors.blueAccent,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 25),

            // 🌟 3. Premium Text Field
            Text(
              "Highlight Title",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              style: GoogleFonts.inter(
                fontSize: 15,
                color: textColor,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: "Highlights...",
                hintStyle: TextStyle(color: Colors.grey.shade500),
                filled: true,
                fillColor: isDark ? Colors.black : Colors.grey.shade100,
                prefixIcon: Icon(
                  CupertinoIcons.pencil_outline,
                  color: Colors.grey.shade500,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Colors.blueAccent,
                    width: 1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),

            // 🌟 4. Horizontal Media Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Selected Stories (${_selectedMedias.length})",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
                if (_selectedMedias.isNotEmpty)
                  GestureDetector(
                    onTap: _pickMultipleMedia,
                    child: Text(
                      "+ Add More",
                      style: GoogleFonts.inter(
                        color: Colors.blueAccent,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            SizedBox(
              height: 110,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _selectedMedias.isEmpty
                    ? 1
                    : _selectedMedias.length + 1,
                itemBuilder: (context, index) {
                  // 🌟 Add Button Tile inside the list
                  if (index == 0 && _selectedMedias.isEmpty) {
                    return GestureDetector(
                      onTap: _pickMultipleMedia,
                      child: Container(
                        width: 80,
                        height: 110,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey.withValues(alpha: 0.3),
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.plus_circle_fill,
                              color: Colors.grey.shade400,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Add",
                              style: GoogleFonts.inter(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // If we are at the last index and there are media, show Add Button
                  if (index == _selectedMedias.length) {
                    return GestureDetector(
                      onTap: _pickMultipleMedia,
                      child: Container(
                        margin: const EdgeInsets.only(left: 10),
                        width: 80,
                        height: 110,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.plus,
                            color: Colors.grey.shade500,
                            size: 28,
                          ),
                        ),
                      ),
                    );
                  }

                  // 🌟 Media Tile
                  return Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 80,
                    height: 110,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            _selectedMedias[index],
                            fit: BoxFit.cover,
                          ),
                        ),
                        // 🌟 Glassmorphism Close Button
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _removeMedia(index),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                CupertinoIcons.clear,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 30),

            // 🌟 5. Premium Action Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      _selectedMedias.isNotEmpty &&
                          _coverImage != null &&
                          _titleController.text.isNotEmpty
                      ? Colors.blueAccent
                      : Colors.grey.shade400,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isLoading ? null : _saveHighlight,
                child: _isLoading
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(
                        'Add Highlight ✨',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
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
