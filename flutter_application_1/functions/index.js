// functions/index.js

const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

// Lazy loading Firestore & Messaging instances
const getDb = () => admin.firestore();
const getMessaging = () => admin.messaging();

// Helper to chunk arrays (FCM multicast max limit is 500)
const chunkArray = (array, size = 500) => {
  const chunked = [];
  for (let i = 0; i < array.length; i += size) {
    chunked.push(array.slice(i, i + size));
  }
  return chunked;
};

// ============================================================================
// 🌟 1. DIRECT & GROUP CHAT NOTIFICATIONS
// ============================================================================
exports.sendChatNotification = functions
  .region("asia-south1")
  .firestore
  .document("chat_rooms/{roomId}/messages/{messageId}")
  .onCreate(async (snap, context) => {
    const db = getDb();
    const messaging = getMessaging();

    const msgData = snap.data();
    if (!msgData) return null;

    const senderId = msgData.senderId;
    const receiverId = msgData.receiverId;
    const messageText = msgData.message || "";
    const messageType = msgData.messageType || msgData.type || "text";
    const roomId = context.params.roomId;

    try {
      // 1. Fetch sender name
      const senderDoc = await db.collection("users").doc(senderId).get();
      const senderName = senderDoc.exists
        ? senderDoc.data().username || "Someone"
        : "Someone";

      // 2. Format notification message body
      let bodyText = messageText;
      if (messageType === "image") bodyText = "📷 Sent a photo";
      else if (messageType === "audio") bodyText = "🎙️ Sent a voice message";
      else if (messageType === "document") bodyText = "📄 Sent a document";
      else if (messageType === "location") bodyText = "📍 Shared a live location";
      else if (messageText.startsWith("STICKER:")) {
        bodyText = `🎨 Sent a sticker ${messageText.replace("STICKER:", "")}`;
      }

      // A. Direct One-to-One Chat
      if (receiverId && receiverId !== senderId) {
        const receiverDoc = await db.collection("users").doc(receiverId).get();
        if (!receiverDoc.exists || !receiverDoc.data()?.fcmToken) return null;

        const fcmToken = receiverDoc.data().fcmToken;

        const payload = {
          token: fcmToken,
          notification: {
            title: senderName,
            body: bodyText,
          },
          data: {
            type: "chat",
            click_action: "FLUTTER_NOTIFICATION_CLICK",
            senderId: String(senderId),
            roomId: String(roomId),
            title: senderName,
            body: bodyText,
          },
          android: {
            priority: "high",
            notification: {
              channelId: "high_importance_channel",
              sound: "default",
            },
          },
          apns: {
            payload: {
              aps: {
                sound: "default",
                badge: 1,
              },
            },
          },
        };

        await messaging.send(payload);
        return null;
      }

      // B. Group Chat Notification
      const groupDoc = await db.collection("chat_rooms").doc(roomId).get();
      if (groupDoc.exists && groupDoc.data()?.isGroup === true) {
        const members = groupDoc.data().users || [];
        const groupName = groupDoc.data().groupName || "Group Chat";

        const recipientIds = members.filter((memberId) => memberId !== senderId);
        if (recipientIds.length === 0) return null;

        // Fetch tokens concurrently
        const userDocs = await Promise.all(
          recipientIds.map((id) => db.collection("users").doc(id).get())
        );

        const tokens = userDocs
          .filter((doc) => doc.exists && doc.data()?.fcmToken)
          .map((doc) => doc.data().fcmToken);

        if (tokens.length > 0) {
          const tokenBatches = chunkArray(tokens, 500);

          for (const batch of tokenBatches) {
            const multicastPayload = {
              tokens: batch,
              notification: {
                title: `${senderName} (${groupName})`,
                body: bodyText,
              },
              data: {
                type: "group_chat",
                click_action: "FLUTTER_NOTIFICATION_CLICK",
                groupId: String(roomId),
                senderId: String(senderId),
                title: `${senderName} (${groupName})`,
                body: bodyText,
              },
              android: {
                priority: "high",
                notification: {
                  channelId: "high_importance_channel",
                  sound: "default",
                },
              },
              apns: {
                payload: {
                  aps: {
                    sound: "default",
                    badge: 1,
                  },
                },
              },
            };

            await messaging.sendEachForMulticast(multicastPayload);
          }
        }
      }
    } catch (error) {
      console.error("Error sending chat notification:", error);
    }
    return null;
  });

// ============================================================================
// 🌟 2. POSTS, REELS, AUDIOS, FOLLOWS & LIKES
// ============================================================================
exports.sendUserActivityNotification = functions
  .region("asia-south1")
  .firestore
  .document("users/{userId}/notifications/{notifId}")
  .onCreate(async (snap, context) => {
    const db = getDb();
    const messaging = getMessaging();

    const notifData = snap.data();
    if (!notifData) return null;

    const receiverId = context.params.userId;
    const senderId = notifData.senderUid || notifData.uid || notifData.senderId;
    const type = notifData.type || notifData.notificationType || "activity";
    const text = notifData.text || "";
    const postId = notifData.postId || "";

    if (!receiverId || senderId === receiverId) return null;

    try {
      const receiverDoc = await db.collection("users").doc(receiverId).get();
      if (!receiverDoc.exists || !receiverDoc.data()?.fcmToken) return null;
      const fcmToken = receiverDoc.data().fcmToken;

      let senderName = notifData.username || notifData.senderName;
      if (!senderName && senderId) {
        const senderDoc = await db.collection("users").doc(senderId).get();
        senderName = senderDoc.exists ? senderDoc.data().username : "Someone";
      }
      senderName = senderName || "Someone";

      let notifBody = "Interacted with your content";

      if (type === "like" || type === "post_like") {
        notifBody = "liked your post ❤️";
      } else if (type === "comment" || type === "post_comment") {
        notifBody = text ? `commented: "${text}" 💬` : "commented on your post 💬";
      } else if (type === "reel_like") {
        notifBody = "liked your reel 🎬❤️";
      } else if (type === "reel_comment") {
        notifBody = text ? `commented on reel: "${text}" 💬` : "commented on your reel 💬";
      } else if (type === "audio_like") {
        notifBody = "liked your audio track 🎵❤️";
      } else if (type === "audio_comment") {
        notifBody = text ? `commented on audio: "${text}" 💬` : "commented on your audio 💬";
      } else if (type === "story_like") {
        notifBody = "liked your story ✨❤️";
      } else if (type === "follow") {
        notifBody = "started following you 👤";
      } else if (type === "follow_request") {
        notifBody = "sent you a follow request 📩";
      } else if (type === "follow_accept" || type === "follow_accepted_past") {
        notifBody = "accepted your follow request ✅";
      } else if (type === "save") {
        notifBody = "saved your post 🔖";
      }

      const payload = {
        token: fcmToken,
        notification: {
          title: senderName,
          body: notifBody,
        },
        data: {
          type: String(type),
          click_action: "FLUTTER_NOTIFICATION_CLICK",
          senderId: String(senderId || ""),
          postId: String(postId || ""),
          title: senderName,
          body: notifBody,
        },
        android: {
          priority: "high",
          notification: {
            channelId: "high_importance_channel",
            sound: "default",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              badge: 1,
            },
          },
        },
      };

      await messaging.send(payload);
    } catch (error) {
      console.error("Error sending activity notification:", error);
    }
    return null;
  });

// ============================================================================
// 🌟 3. CALL NOTIFICATION FUNCTION
// ============================================================================
exports.sendCallNotification = functions
  .region("asia-south1")
  .firestore
  .document("call_notifications/{callDocId}")
  .onCreate(async (snap, context) => {
    const db = getDb();
    const messaging = getMessaging();

    const callData = snap.data();
    if (!callData) return null;

    const callerId = callData.callerId;
    const receiverId = callData.receiverId;
    const channelId = callData.channelId;
    const isVideoCall = callData.isVideoCall;

    if (!callerId || !receiverId) return null;

    try {
      const callerDoc = await db.collection("users").doc(callerId).get();
      const callerName = callerDoc.exists
        ? callerDoc.data().username || "User"
        : "User";

      const receiverDoc = await db.collection("users").doc(receiverId).get();
      if (!receiverDoc.exists || !receiverDoc.data()?.fcmToken) return null;
      const fcmToken = receiverDoc.data().fcmToken;

      const payload = {
        token: fcmToken,
        data: {
          type: "call",
          callerName: String(callerName),
          callerId: String(callerId),
          channelId: String(channelId),
          isVideoCall: String(isVideoCall),
        },
        android: {
          priority: "high",
          ttl: 30 * 1000, // 30-second time-to-live for incoming calls
        },
        apns: {
          headers: {
            "apns-priority": "10",
            "apns-push-type": "background",
          },
          payload: {
            aps: {
              contentAvailable: true,
            },
          },
        },
      };

      await messaging.send(payload);
    } catch (error) {
      console.error("Error sending call notification:", error);
    }
    return null;
  });

// ============================================================================
// 🌟 4. ADMIN TOPIC NOTIFICATIONS
// ============================================================================
exports.sendAdminTopicNotification = functions
  .region("asia-south1")
  .firestore
  .document("admin_notifications/{docId}")
  .onCreate(async (snap, context) => {
    const messaging = getMessaging();

    const data = snap.data();
    if (!data) return null;

    const topic = data.targetTopic || data.topic || "all_users";
    const title = data.title || "Announcement from Admin 📢";
    const body = data.body || data.message || "";

    const safeTopic = topic.trim().toLowerCase().replace(/[^a-zA-Z0-9-_.~%]/g, "_");

    try {
      const payload = {
        topic: safeTopic,
        notification: {
          title: title,
          body: body,
        },
        data: {
          type: "admin_announcement",
          title: title,
          body: body,
          click_action: "FLUTTER_NOTIFICATION_CLICK",
        },
        android: {
          priority: "high",
          notification: {
            channelId: "high_importance_channel",
            sound: "default",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      };

      await messaging.send(payload);
    } catch (error) {
      console.error("Error sending admin topic notification:", error);
    }
    return null;
  });