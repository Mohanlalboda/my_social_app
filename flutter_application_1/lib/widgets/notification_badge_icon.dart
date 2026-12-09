// lib/widgets/notification_badge_icon.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import '../screens/home/notifications_screen.dart';

class NotificationBadgeIcon extends StatelessWidget {
  final Color? iconColor;
  final double size;

  const NotificationBadgeIcon({super.key, this.iconColor, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return Icon(CupertinoIcons.bell, color: iconColor, size: size);
    }

    return StreamBuilder<QuerySnapshot>(
      // 🌟 యూజర్ చూడని (isRead == false) నోటిఫికేషన్లను లైవ్‌గా ట్రాక్ చేస్తుంది
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        int unreadCount = 0;
        if (snapshot.hasData && snapshot.data != null) {
          unreadCount = snapshot.data!.docs.length;
        }

        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: Icon(
                unreadCount > 0
                    ? CupertinoIcons.bell_fill
                    : CupertinoIcons.bell,
                color: iconColor ?? Theme.of(context).iconTheme.color,
                size: size,
              ),
              onPressed: () {
                // నోటిఫికేషన్ స్క్రీన్‌కి వెళ్లేముందు అన్నింటినీ 'isRead: true' గా అప్‌డేట్ చేస్తాం
                _markAllNotificationsAsRead(currentUser.uid);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                );
              },
            ),
            // 🔴 రెడ్ కలర్ బ్యాడ్జ్ డాట్ (Unread Dot)
            if (unreadCount > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Center(
                    child: Text(
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // 🌟 యూజర్ నోటిఫికేషన్స్ ఓపెన్ చేసినప్పుడు రెడ్ డాట్ తొలగించే ఫంక్షన్
  void _markAllNotificationsAsRead(String uid) async {
    try {
      var unreadDocs = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .get();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in unreadDocs.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint("Error marking notifications as read: $e");
    }
  }
}
