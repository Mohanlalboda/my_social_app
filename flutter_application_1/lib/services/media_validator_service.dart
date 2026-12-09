// lib/services/media_validator_service.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:audioplayers/audioplayers.dart';

class MediaValidatorService {
  // 🌟 మాక్సిమమ్ లిమిట్ 5 నిమిషాలు
  static const int maxDurationInMinutes = 5;

  /// యూజర్ గ్యాలరీ నుండి ఫైల్ పిక్ చేయగానే ఈ ఫంక్షన్ కాల్ చేయాలి
  static Future<bool> validateMediaDuration(
    BuildContext context,
    File file, {
    required bool isVideo,
  }) async {
    Duration? mediaDuration;

    try {
      if (isVideo) {
        // 🎬 వీడియో డ్యూరేషన్ చెక్ చేయడానికి
        final VideoPlayerController controller = VideoPlayerController.file(
          file,
        );
        await controller.initialize();
        mediaDuration = controller.value.duration;
        await controller.dispose(); // మెమరీ లీక్ అవ్వకుండా డిస్పోజ్ చేస్తున్నాం
      } else {
        // 🎵 ఆడియో డ్యూరేషన్ చెక్ చేయడానికి
        final AudioPlayer audioPlayer = AudioPlayer();
        await audioPlayer.setSourceDeviceFile(file.path);

        // ఆడియో లోడ్ అయ్యేదాకా చిన్న డిలే
        await Future.delayed(const Duration(milliseconds: 500));
        mediaDuration = await audioPlayer.getDuration();
        await audioPlayer.dispose();
      }

      if (mediaDuration != null) {
        if (mediaDuration.inMinutes >= maxDurationInMinutes) {
          if (!context.mounted) return false; // 🌟 THE FIX
          _showError(
            context,
            "File is too long! Maximum allowed duration is $maxDurationInMinutes minutes. ⏱️",
          );
          return false; // ఫైల్ సైజ్ ఎక్కువ ఉంటే అడ్డుకుంటుంది
        }
        return true; // అంతా ఓకే!
      } else {
        // ఒకవేళ కరప్ట్ అయిన ఫైల్ అయితే
        if (!context.mounted) return false; // 🌟 THE FIX
        _showError(context, "Invalid media file or unable to read duration. ❌");
        return false;
      }
    } catch (e) {
      debugPrint("Media Validation Error: $e");
      if (!context.mounted) return false; // 🌟 THE FIX
      _showError(
        context,
        "Something went wrong while checking the file. Please try another file.",
      );
      return false;
    }
  }

  static void _showError(BuildContext context, String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
