// lib/services/push_notification_service.dart

import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../main.dart'; // navigatorKey కోసం
import '../screens/chat/chat_room_screen.dart';
import '../screens/home/post_detail_screen.dart';
import '../screens/home/notifications_screen.dart';
import '../screens/admin/admin_message_screen.dart'; // 🌟 కొత్త స్క్రీన్ ఇంపోర్ట్

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Handling a background message: ${message.messageId}");
}

class PushNotificationService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    NotificationSettings fcmSettings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (fcmSettings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('User granted notification permission');
    }

    await _fcm.subscribeToTopic('all_users');

    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _localNotificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        if (details.payload != null && details.payload!.isNotEmpty) {
          try {
            Map<String, dynamic> data = jsonDecode(details.payload!);
            handleNotificationClick(data);
          } catch (e) {
            debugPrint("Error parsing payload: $e");
          }
        }
      },
    );

    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;

      if (notification != null) {
        _localNotificationsPlugin.show(
          id: notification.hashCode,
          title: notification.title,
          body: notification.body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              icon: '@mipmap/ic_launcher',
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
              color: Colors.blueAccent,
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          payload: jsonEncode(message.data),
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      handleNotificationClick(message.data);
    });

    _fcm.onTokenRefresh.listen((newToken) async {
      String? currentUid = FirebaseAuth.instance.currentUser?.uid;
      if (currentUid != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .set({
              'fcmToken': newToken,
              'lastTokenUpdate': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    });

    await saveDeviceToken();
    await subscribeUserToCustomTopics();
  }

  static void handleNotificationClick(Map<String, dynamic> data) async {
    if (data.isEmpty) return;

    String? type = data['type'];
    debugPrint(
      "🔔 Handling click for Notification Type: $type with data: $data",
    );

    if (type == 'chat') {
      String? senderId = data['senderId'];
      if (senderId != null && senderId.isNotEmpty) {
        String username = 'User';
        try {
          var userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(senderId)
              .get();
          if (userDoc.exists) {
            username = userDoc.data()?['username'] ?? 'User';
          }
        } catch (_) {}

        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => ChatRoomScreen(
              receiverUid: senderId,
              receiverUsername: username,
            ),
          ),
        );
      }
    } else if (type == 'admin_announcement') {
      // 🌟 అడ్మిన్ మెసేజ్ క్లిక్ చేసినప్పుడు Read-Only స్క్రీన్ ఓపెన్ అవుతుంది
      String msgTitle = data['title'] ?? 'Admin Update';
      String msgBody = data['body'] ?? '';
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => AdminMessageScreen(title: msgTitle, body: msgBody),
        ),
      );
    } else if (type == 'like' ||
        type == 'comment' ||
        type == 'post_like' ||
        type == 'post_comment' ||
        type == 'reel_like' ||
        type == 'reel_comment' ||
        type == 'audio_like' ||
        type == 'audio_comment') {
      String? postId = data['postId'];
      if (postId != null && postId.isNotEmpty) {
        String postType = type!.contains('reel')
            ? 'reel'
            : (type.contains('audio') ? 'audio' : 'post');
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => PostDetailScreen(postId: postId, type: postType),
          ),
        );
      } else {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const NotificationsScreen()),
        );
      }
    } else if (type == 'follow' ||
        type == 'follow_request' ||
        type == 'activity') {
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      );
    } else {
      navigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      );
    }
  }

  static Future<void> subscribeUserToCustomTopics() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      var doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        var data = doc.data()!;

        if (data['city'] != null && data['city'].toString().trim().isNotEmpty) {
          String safeCity = _formatTopicName(data['city']);
          await _fcm.subscribeToTopic('city_$safeCity');
        }

        if (data['thanda'] != null &&
            data['thanda'].toString().trim().isNotEmpty) {
          String safeThanda = _formatTopicName(data['thanda']);
          await _fcm.subscribeToTopic('thanda_$safeThanda');
        }

        if (data['gothra'] != null &&
            data['gothra'].toString().trim().isNotEmpty) {
          String safeGothra = _formatTopicName(data['gothra']);
          await _fcm.subscribeToTopic('gothra_$safeGothra');
        }
      }
    } catch (e) {
      debugPrint("Error subscribing to custom topics: $e");
    }
  }

  static String _formatTopicName(dynamic rawName) {
    return rawName
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  static Future<void> saveDeviceToken() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        String? token = await _fcm.getToken();
        if (token != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .set({
                'fcmToken': token,
                'lastTokenUpdate': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      debugPrint("Error saving FCM token: $e");
    }
  }

  static Future<void> clearDeviceToken() async {
    try {
      String? currentUid = FirebaseAuth.instance.currentUser?.uid;
      if (currentUid != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .update({'fcmToken': FieldValue.delete()});
      }
    } catch (e) {
      debugPrint("Error clearing FCM token: $e");
    }
  }
}
