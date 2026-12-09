// // lib/services/callkit_service.dart

// import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
// import 'package:flutter_callkit_incoming/entities/entities.dart';
// import 'package:uuid/uuid.dart';

// class CallKitService {
//   static Future<void> showIncomingCall({
//     required String callerName,
//     required String channelId,
//     required bool isVideoCall,
//   }) async {
//     final String callId = const Uuid().v4();

//     final params = CallKitParams(
//       id: callId,
//       nameCaller: callerName,
//       appName: 'MyBanjara',
//       avatar: 'https://i.pravatar.cc/100',
//       handle: isVideoCall ? 'Incoming Video Call' : 'Incoming Audio Call',
//       type: isVideoCall ? 1 : 0,

//       // 🌟 THE FIX 1: 30000 బదులు 60000 ఇచ్చాం (సరిగ్గా 60 సెకన్లు రింగ్ అవుతుంది)
//       duration: 60000,

//       missedCallNotification: const NotificationParams(
//         showNotification: true,
//         isShowCallback: false,
//         subtitle: 'Missed call',
//       ),
//       extra: <String, dynamic>{
//         'channelId': channelId,
//         'isVideoCall': isVideoCall,
//       },
//       android: const AndroidParams(
//         isCustomNotification: true,
//         isShowLogo: false,
//         ringtonePath: 'system_ringtone_default',
//         backgroundColor: '#0955fa',
//         actionColor: '#4CAF50',
//         textColor: '#ffffff',
//         incomingCallNotificationChannelName: "Incoming Call",
//         missedCallNotificationChannelName: "Missed Call",
//         textAccept: 'Accept',
//         textDecline: 'Decline',
//       ),
//     );

//     await FlutterCallkitIncoming.showCallkitIncoming(params);
//   }
// }
