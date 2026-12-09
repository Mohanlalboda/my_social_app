// lib/widgets/voice_player_bubble.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // 🌟 iOS Icons
import 'package:audioplayers/audioplayers.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 Premium Fonts

class VoicePlayerBubble extends StatefulWidget {
  final String audioUrl;
  final bool isMe;

  const VoicePlayerBubble({
    super.key,
    required this.audioUrl,
    required this.isMe,
  });

  @override
  State<VoicePlayerBubble> createState() => _VoicePlayerBubbleState();
}

class _VoicePlayerBubbleState extends State<VoicePlayerBubble> {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    // 🌟 ఆడియో ప్లేయర్ ఈవెంట్స్ లాజిక్
    _audioPlayer.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _audioPlayer.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() => _isPlaying = state == PlayerState.playing);
      }
    });
  }

  void _togglePlay() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play(UrlSource(widget.audioUrl));
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  // 🌟 Time Format (ఉదా: 01:05)
  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.isMe ? Colors.white : Colors.blueAccent;
    final inactiveColor = widget.isMe ? Colors.white38 : Colors.black12;
    // 🌟 THE FIX: textColor ని ఇక్కడ మార్చి కింద వాడాము
    final textColor = widget.isMe ? Colors.white70 : Colors.black54;

    return Container(
      width: 240,
      padding: const EdgeInsets.only(left: 4, right: 12, top: 8, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 🌟 iOS Style Play/Pause Button
          GestureDetector(
            onTap: _togglePlay,
            child: Icon(
              _isPlaying
                  ? CupertinoIcons.pause_circle_fill
                  : CupertinoIcons.play_circle_fill,
              color: activeColor,
              size: 38,
            ),
          ),
          const SizedBox(width: 4),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 🌟 స్మూత్ స్లైడర్ (Seeking కోసం)
                SizedBox(
                  height: 20,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 5,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 10,
                      ),
                      activeTrackColor: activeColor,
                      inactiveTrackColor: inactiveColor,
                      thumbColor: activeColor,
                    ),
                    child: Slider(
                      min: 0,
                      max: _duration.inSeconds.toDouble() > 0
                          ? _duration.inSeconds.toDouble()
                          : 1,
                      value: _position.inSeconds.toDouble().clamp(
                        0,
                        _duration.inSeconds.toDouble() > 0
                            ? _duration.inSeconds.toDouble()
                            : 1,
                      ),
                      onChanged: (val) {
                        _audioPlayer.seek(Duration(seconds: val.toInt()));
                      },
                    ),
                  ),
                ),

                // 🌟 Time Display
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _isPlaying || _position.inSeconds > 0
                            ? _formatDuration(_position)
                            : (_duration.inSeconds > 0
                                  ? _formatDuration(_duration)
                                  : "00:00"),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: textColor, // 🌟 వాడేసాం
                        ),
                      ),
                      Icon(
                        CupertinoIcons.mic_fill,
                        size: 12,
                        color: textColor, // 🌟 ఇక్కడ కూడా వాడేసాం
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
