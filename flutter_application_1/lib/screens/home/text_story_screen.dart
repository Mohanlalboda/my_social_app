// lib/screens/home/text_story_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/firestore_methods.dart';

class TextStoryScreen extends StatefulWidget {
  // 🌟 BUSINESS AD PARAMETERS
  final bool isBusinessAd;
  final String commerceType;
  final String commerceTitle;
  final String commerceLink;
  final String offerTag;

  const TextStoryScreen({
    super.key,
    this.isBusinessAd = false,
    this.commerceType = 'link',
    this.commerceTitle = '',
    this.commerceLink = '',
    this.offerTag = '',
  });

  @override
  State<TextStoryScreen> createState() => _TextStoryScreenState();
}

class _TextStoryScreenState extends State<TextStoryScreen> {
  final TextEditingController _textController = TextEditingController();

  bool _isLoading = false;

  final List<List<Color>> _gradients = [
    [const Color(0xFF833AB4), const Color(0xFFFD1D1D), const Color(0xFFF56040)],
    [Colors.purple, Colors.deepPurple, Colors.indigo],
    [Colors.teal, Colors.green, Colors.lightGreen],
    [Colors.deepOrange, Colors.orange, Colors.amber],
    [const Color(0xFF00c6ff), const Color(0xFF0072ff)],
    [Colors.black, Colors.grey.shade900, Colors.black87],
  ];
  int _selectedGradientIndex = 0;

  final List<TextStyle> _fontStyles = [
    GoogleFonts.poppins(
      fontSize: 28,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    ),
    GoogleFonts.lobster(fontSize: 32, color: Colors.white),
    GoogleFonts.dancingScript(
      fontSize: 36,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    ),
    GoogleFonts.bungee(fontSize: 26, color: Colors.white),
  ];
  int _selectedFontIndex = 0;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _publishTextStory() async {
    String text = _textController.text.trim();

    if (text.isEmpty) return;

    setState(() => _isLoading = true);

    String bgColorsString = _gradients[_selectedGradientIndex]
        .map((c) => c.toARGB32().toRadixString(16))
        .join(',');

    String combinedData = "$text|$bgColorsString|$_selectedFontIndex";

    String res = await FirestoreMethods().uploadStory(
      null,
      "text",
      combinedData,
      // 🌟 Passing Business Parameters
      isBusinessAd: widget.isBusinessAd,
      commerceType: widget.commerceType,
      commerceTitle: widget.commerceTitle,
      commerceLink: widget.commerceLink,
      offerTag: widget.offerTag,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res == "success") {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: $res ❌"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _gradients[_selectedGradientIndex],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.clear,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => setState(
                              () => _selectedFontIndex =
                                  (_selectedFontIndex + 1) % _fontStyles.length,
                            ),
                            child: const Icon(
                              CupertinoIcons.textformat,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          GestureDetector(
                            onTap: () => setState(
                              () => _selectedGradientIndex =
                                  (_selectedGradientIndex + 1) %
                                  _gradients.length,
                            ),
                            child: const Icon(
                              CupertinoIcons.color_filter,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 30.0),
                      child: TextField(
                        controller: _textController,
                        maxLines: null,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.multiline,
                        autofocus: true,
                        cursorColor: Colors.white,
                        style: _fontStyles[_selectedFontIndex],
                        decoration: InputDecoration(
                          hintText: widget.isBusinessAd
                              ? 'Write your offer here...'
                              : 'Tap to type...',
                          hintStyle: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom > 0
                      ? 10
                      : 20,
                  right: 16,
                ),
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CupertinoActivityIndicator(
                            color: Colors.white,
                          ),
                        )
                      : GestureDetector(
                          onTap: _publishTextStory,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: widget.isBusinessAd
                                  ? Colors.orangeAccent
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.isBusinessAd
                                      ? 'Pay 20 🪙 & Publish Ad'
                                      : 'Share',
                                  style: GoogleFonts.inter(
                                    color: widget.isBusinessAd
                                        ? Colors.white
                                        : Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  widget.isBusinessAd
                                      ? CupertinoIcons.speaker_2_fill
                                      : CupertinoIcons.paperplane_fill,
                                  color: widget.isBusinessAd
                                      ? Colors.white
                                      : Colors.black,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
