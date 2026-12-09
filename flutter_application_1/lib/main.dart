// lib/main.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/auth/app_lock_screen.dart';
import 'screens/home/post_detail_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/web/web_landing_screen.dart'; 
import 'firebase_options_dev.dart';
import 'firebase_options_prod.dart';
import 'screens/main_screen.dart';

import 'services/coin_economy_service.dart';
import 'services/iap_service.dart';
import 'services/push_notification_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

StreamSubscription<Uri>? _globalLinkSubscription;

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("⚠️ DotEnv Error: $e (App will continue to run)");
  }

  MobileAds.instance.initialize();

  const flavor = String.fromEnvironment('FLAVOR', defaultValue: 'dev');

  FirebaseOptions options;
  if (flavor == 'prod') {
    options = ProdFirebaseOptions.currentPlatform;
  } else {
    options = DevFirebaseOptions.currentPlatform;
  }

  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  }

  // 🌟 THE FIX 1: Web లో Push Notifications క్రాష్ అవ్వకుండా ఆపుతున్నాం
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await PushNotificationService.initialize();

    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'This channel is used for important notifications.',
      importance: Importance.high,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  IAPService().initialize();

  // 🌟 THE FIX 4: వెబ్ లో reCAPTCHA లేక App Check క్రాష్ అవుతుంది కాబట్టి, దాన్ని ఆపేస్తున్నాం
  if (!kIsWeb) {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  }

  FlutterError.onError = (errorDetails) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  _initGlobalDeepLinks();

  runApp(const MyApp());
}

void _initGlobalDeepLinks() {
  final appLinks = AppLinks();
  appLinks.getInitialLink().then((uri) {
    if (uri != null) {
      _handleGlobalDeepLink(uri);
    }
  });

  _globalLinkSubscription = appLinks.uriLinkStream.listen((uri) {
    _handleGlobalDeepLink(uri);
  });
}

void _handleGlobalDeepLink(Uri uri) {
  if (uri.path.contains('share')) {
    String? postId = uri.queryParameters['id'];
    String? type = uri.queryParameters['type'];

    if (postId != null && type != null) {
      Future.delayed(const Duration(milliseconds: 500), () {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => PostDetailScreen(postId: postId, type: type),
          ),
        );
      });
    }
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _checkTerminatedNotificationClick();
  }

  void _checkTerminatedNotificationClick() async {
    // 🌟 THE FIX 2: Web లో క్రాష్ అవ్వకుండా ఈ ఫంక్షన్ ఆపేస్తున్నాం
    if (kIsWeb) return; 

    RemoteMessage? initialMessage = await FirebaseMessaging.instance
        .getInitialMessage();

    if (initialMessage != null && initialMessage.data.isNotEmpty) {
      debugPrint(
        "🚀 App launched from Terminated state via Notification: ${initialMessage.data}",
      );
      Future.delayed(const Duration(milliseconds: 1200), () {
        PushNotificationService.handleNotificationClick(initialMessage.data);
      });
    }
  }

  @override
  void dispose() {
    _globalLinkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          title: 'MyBanjara',
          theme: ThemeData(
            brightness: Brightness.light,
            fontFamily: GoogleFonts.poppins().fontFamily,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: GoogleFonts.poppins().fontFamily,
          ),
          themeMode: mode,
          home: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Scaffold(
                  backgroundColor: mode == ThemeMode.dark
                      ? Colors.black
                      : Colors.white,
                  body: const Center(child: CircularProgressIndicator()),
                );
              }

              if (snapshot.hasData) {
                return FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(snapshot.data!.uid)
                      .get(),
                  builder: (context, userSnap) {
                    if (userSnap.connectionState == ConnectionState.waiting) {
                      return Scaffold(
                        backgroundColor: mode == ThemeMode.dark
                            ? Colors.black
                            : Colors.white,
                        body: const Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (userSnap.hasData && userSnap.data!.exists) {
                      Future.microtask(
                        () => CoinEconomyService.checkCoinExpiry(),
                      );
                      return const AppLockScreen(
                        child: AdminWarningWrapper(child: MainScreen()),
                      );
                    } else {
                      return const WelcomeScreen();
                    }
                  },
                );
              }

              // యూజర్ లాగిన్ అవ్వకపోతే: Web లో ఉంటే WebLandingScreen వస్తుంది!
              if (kIsWeb) {
                return const WebLandingScreen();
              }
              return const WelcomeScreen();
            },
          ),
        );
      },
    );
  }
}

class AdminWarningWrapper extends StatefulWidget {
  final Widget child;
  const AdminWarningWrapper({super.key, required this.child});

  @override
  State<AdminWarningWrapper> createState() => _AdminWarningWrapperState();
}

class _AdminWarningWrapperState extends State<AdminWarningWrapper> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUserStatus(context);
    });
  }

  void _checkUserStatus(BuildContext context) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    var userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid)
        .get();

    if (userDoc.exists && userDoc.data() != null) {
      var userData = userDoc.data()!;

      _subscribeToFCMTopics(userData);

      if (userData.containsKey('pendingWarning')) {
        String warningMsg = userData['pendingWarning'];

        if (warningMsg.isNotEmpty && context.mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              backgroundColor: Colors.red.shade50,
              title: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red,
                    size: 30,
                  ),
                  SizedBox(width: 10),
                  Text(
                    "Admin Warning!",
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: Text(
                warningMsg,
                style: const TextStyle(fontSize: 16, color: Colors.black87),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(currentUser.uid)
                          .update({'pendingWarning': FieldValue.delete()});
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text(
                      "I Understand & Will Follow Rules",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      }
    }
  }

  void _subscribeToFCMTopics(Map<String, dynamic> userData) async {
    // 🌟 THE FIX 3: Web లో FCM Topics సపోర్ట్ లేదు కాబట్టి క్రాష్ అవ్వకుండా ఆపుతున్నాం
    if (kIsWeb) return; 

    FirebaseMessaging messaging = FirebaseMessaging.instance;

    await messaging.subscribeToTopic('all_users');

    if (userData['isPremium'] == true ||
        (userData['active_packages'] != null &&
            (userData['active_packages'] as List).isNotEmpty)) {
      await messaging.subscribeToTopic('premium_users');
    }

    if (userData['city'] != null &&
        userData['city'].toString().trim().isNotEmpty) {
      String safeCityName = userData['city']
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_');
      await messaging.subscribeToTopic('city_$safeCityName');
    }

    if (userData['thanda'] != null &&
        userData['thanda'].toString().trim().isNotEmpty) {
      String safeThanda = userData['thanda']
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_');
      await messaging.subscribeToTopic('thanda_$safeThanda');
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}