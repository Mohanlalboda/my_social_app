// lib/services/global_upload_service.dart

import 'dart:io';
import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart'; 

import '../main.dart'; 
import 'coin_economy_service.dart'; 
import 'firestore_methods.dart';

class UploadState {
  final bool isUploading;
  final double progress;
  final String statusText;
  final Color color;

  UploadState({
    this.isUploading = false,
    this.progress = 0.0,
    this.statusText = "",
    this.color = Colors.blueAccent,
  });
}

class UploadTask {
  final String type;
  final String caption;
  final File file;
  final String privacy;
  final bool isEmergency;

  UploadTask({
    required this.type,
    required this.caption,
    required this.file,
    required this.privacy,
    this.isEmergency = false,
  });
}

class GlobalUploadService {
  static final ValueNotifier<UploadState> uploadNotifier = ValueNotifier(
    UploadState(),
  );
  static final Queue<UploadTask> _uploadQueue = Queue<UploadTask>();
  static bool _isProcessing = false;

  static void startUpload({
    required String type,
    required String caption,
    required File file,
    required String privacy,
    bool isEmergency = false,
  }) {
    _uploadQueue.add(
      UploadTask(
        type: type,
        caption: caption,
        file: file,
        privacy: privacy,
        isEmergency: isEmergency,
      ),
    );
    if (!_isProcessing) {
      _processQueue();
    }
  }

  static Future<void> _processQueue() async {
    _isProcessing = true;
    while (_uploadQueue.isNotEmpty) {
      UploadTask task = _uploadQueue.removeFirst();
      await _uploadSingleTask(task, _uploadQueue.length);
    }
    _isProcessing = false;
    uploadNotifier.value = UploadState(isUploading: false);
  }

  // 🌟 వీడియో కంప్రెషన్ ఫంక్షన్
  static Future<File?> _compressVideo(File file) async {
    if (kIsWeb) return null;

    try {
      debugPrint("Started Compressing on Mobile...");

      await VideoCompress.cancelCompression();

      MediaInfo? mediaInfo = await VideoCompress.compressVideo(
        file.path,
        quality: VideoQuality.DefaultQuality, 
        deleteOrigin: false,
        includeAudio: true,
      );

      if (mediaInfo != null && mediaInfo.file != null && mediaInfo.file!.existsSync()) {
        debugPrint("Compression Success: ${mediaInfo.file!.lengthSync() / (1024 * 1024)} MB");
        return mediaInfo.file;
      }
    } catch (e) {
      debugPrint("Mobile Video Compression Failed: $e");
    }
    return null;
  }

  static Future<void> _uploadSingleTask(
    UploadTask task,
    int remainingInQueue,
  ) async {
    bool isStory = task.type.startsWith("Story");
    Color themeColor = task.type == "Reel"
        ? Colors.pinkAccent
        : (isStory ? Colors.orangeAccent : Colors.blueAccent);
    
    String displayType = isStory ? "Story" : task.type;
    String queueText = remainingInQueue > 0 ? " (+$remainingInQueue)" : "";

    File fileToUpload = task.file;

    // 🌟 1. వీడియో అయితే కంప్రెషన్ (Mobile) లేదా సైజ్ చెక్ (Web)
    if (task.type == "Reel" || task.type == "StoryVideo") {
      if (kIsWeb) {
        try {
          int sizeInBytes = await task.file.length();
          double sizeInMb = sizeInBytes / (1024 * 1024);

          if (sizeInMb > 50.0) {
            uploadNotifier.value = UploadState(
              isUploading: true,
              progress: 1.0,
              statusText: "Web Limit 50MB! Use Mobile App ⚠️",
              color: Colors.redAccent,
            );
            await Future.delayed(const Duration(seconds: 4));
            uploadNotifier.value = UploadState(isUploading: false);
            return;
          }
        } catch (e) {
          debugPrint("Web file size check skipped.");
        }
      } else {
        uploadNotifier.value = UploadState(
          isUploading: true,
          progress: 0.1, 
          statusText: "Compressing Video... ⏳",
          color: Colors.orangeAccent,
        );

        File? compressedFile = await _compressVideo(task.file);
        if (compressedFile != null && compressedFile.existsSync()) {
          fileToUpload = compressedFile; 
        }
      }
    }

    // 🌟 2. అప్‌లోడ్ స్టార్ట్
    uploadNotifier.value = UploadState(
      isUploading: true,
      progress: 0.0,
      statusText: "Uploading $displayType... 0%$queueText",
      color: themeColor,
    );

    double currentProgress = 0.0;
    bool isActualUploadDone = false;
    bool isSuccess = false;

    Timer progressTimer = Timer.periodic(const Duration(milliseconds: 300), (
      timer,
    ) {
      if (!isActualUploadDone) {
        if (currentProgress < 0.85) {
          currentProgress += (task.type == "Reel" || task.type == "StoryVideo" ? 0.01 : 0.03);
        } else if (currentProgress < 0.95) {
          currentProgress += 0.003;
        }
      } else {
        currentProgress += 0.15;
        if (currentProgress >= 1.0) {
          currentProgress = 1.0;
          timer.cancel();
        }
      }
      if (currentProgress > 1.0) currentProgress = 1.0;

      if (currentProgress < 1.0) {
        uploadNotifier.value = UploadState(
          isUploading: true,
          progress: currentProgress,
          statusText:
              "Uploading $displayType... ${(currentProgress * 100).toInt()}%$queueText",
          color: themeColor,
        );
      }
    });

    try {
      String res = "";
      
      if (task.type == "Reel") {
        res = await FirestoreMethods().uploadReel(
          task.caption,
          fileToUpload,
          privacy: task.privacy,
        );
      } else if (task.type == "StoryVideo") {
        res = await FirestoreMethods().uploadStory(
          fileToUpload,
          "video",
          task.caption,
          privacy: task.privacy,
          isEmergency: task.isEmergency,
          isBusinessAd: false,
          commerceType: '',
          commerceTitle: '',
          commerceLink: '',
          offerTag: '',
        );
      } else if (task.type == "StoryImage") {
        res = await FirestoreMethods().uploadStory(
          fileToUpload,
          "image",
          task.caption,
          privacy: task.privacy,
          isEmergency: task.isEmergency,
          isBusinessAd: false,
          commerceType: '',
          commerceTitle: '',
          commerceLink: '',
          offerTag: '',
        );
      } else if (task.type == "StoryAudio") {
        res = await FirestoreMethods().uploadStory(
          fileToUpload,
          "voice",
          task.caption,
          privacy: task.privacy,
          isEmergency: false,
          isBusinessAd: false,
          commerceType: '',
          commerceTitle: '',
          commerceLink: '',
          offerTag: '',
        );
      } else if (task.type == "Audio") {
        res = await FirestoreMethods().uploadAudioPost(
          task.caption,
          fileToUpload,
          privacy: task.privacy,
        );
      } else {
        res = await FirestoreMethods().uploadPost(
          task.caption,
          [fileToUpload],
          privacy: task.privacy,
        );
      }

      if (res == "success") {
        isSuccess = true;
      } else {
        debugPrint("Upload error response: $res");
      }
    } catch (e) {
      debugPrint("Upload exception: $e");
    } finally {
      // 🌟 అప్‌లోడ్ పూర్తిగా అయిపోయిన తర్వాత మాత్రమే కంప్రెషన్ క్యాష్ డిలీట్ చేస్తాం!
      if (!kIsWeb && (task.type == "Reel" || task.type == "StoryVideo")) {
        try {
          await VideoCompress.deleteAllCache();
        } catch (_) {}
      }
    }

    isActualUploadDone = true;

    if (isSuccess) {
      while (currentProgress < 1.0) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      uploadNotifier.value = UploadState(
        isUploading: true,
        progress: 1.0,
        statusText: "$displayType Uploaded Successfully! 🎉",
        color: Colors.green,
      );

      String rType = 'post';
      if (isStory) {
        rType = 'story';
      } else if (task.type == "Reel") {
        rType = 'reel';
      } else if (task.type == "Audio") {
        rType = 'audio';
      }

      if (navigatorKey.currentContext != null) {
        CoinEconomyService.rewardUserForUpload(
          navigatorKey.currentContext!,
          rType,
        );
      }
    } else {
      progressTimer.cancel();
      uploadNotifier.value = UploadState(
        isUploading: true,
        progress: 1.0,
        statusText: "$displayType Upload Failed! Please try again ⚠️",
        color: Colors.redAccent,
      );
    }

    await Future.delayed(const Duration(seconds: 3));
  }
}