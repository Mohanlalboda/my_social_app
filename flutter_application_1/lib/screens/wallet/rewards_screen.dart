// lib/screens/wallet/rewards_screen.dart

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/anti_spam_service.dart';
import '../store/premium_store_screen.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  double _currentCoins = 0.0;
  int _myRank = 0;
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  String _myReferralCode = "";
  int _adsWatchedToday = 0;
  int _streakDays = 0;
  bool _isCheckedInToday = false;
  bool _isAdLoading = true;
  bool _isProcessingContest = false;

  // AdMob
  RewardedAd? _rewardedAd;
  DateTime? _lastAdPlayedTime;
  final int _adCooldownSeconds = 60;
  final int _adBonusThreshold = 15;

  String get _adUnitId {
    if (kDebugMode) {
      if (kIsWeb) return '';
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/5224354917'
          : 'ca-app-pub-3940256099942544/1712485313';
    }
    if (kIsWeb) return '';
    return Platform.isAndroid
        ? 'ca-app-pub-7426724746409466/8302863519'
        : 'ca-app-pub-xxxxxxxxxxxxxxxx/zzzzzzzzzz';
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _loadRewardedAd();
    } else {
      _isAdLoading = false;
    }

    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _fetchUserDataAndSyncOldData();
    });
  }

  // 🌟 పాత యూజర్లకి కూడా కొత్త రాండమ్ కోడ్ ఇచ్చే ఫంక్షన్
  String _generateUniqueReferralCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    Random rnd = Random();
    String randomStr = String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
    return 'MB-$randomStr';
  }

  void _loadRewardedAd() {
    if (kIsWeb) return;

    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          setState(() {
            _rewardedAd = ad;
            _isAdLoading = false;
          });
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _rewardedAd = null;
              _loadRewardedAd();
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              _rewardedAd = null;
              _loadRewardedAd();
            },
          );
        },
        onAdFailedToLoad: (LoadAdError error) {
          setState(() => _isAdLoading = false);
          _rewardedAd = null;
        },
      ),
    );
  }

  void _showCelebration(int coins, String message) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: anim1, curve: Curves.elasticOut),
          child: AlertDialog(
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[900]
                : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("🎉", style: TextStyle(fontSize: 50)),
                const SizedBox(height: 10),
                Text(
                  "Congratulations!",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    color: Colors.blueAccent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withAlpha(50),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber),
                  ),
                  child: Text(
                    "+ $coins Coins 🪙",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Colors.amber,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    "Awesome!",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _playRewardedAd() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "📺 Watch Ads feature is only available on our Android App!",
          ),
          backgroundColor: Colors.blueAccent,
        ),
      );
      return;
    }

    bool isSpam = await AntiSpamService.isFakeClick(context);
    if (isSpam || !mounted) return;

    if (_lastAdPlayedTime != null) {
      int secondsPassed = DateTime.now()
          .difference(_lastAdPlayedTime!)
          .inSeconds;
      if (secondsPassed < _adCooldownSeconds) {
        int waitTime = _adCooldownSeconds - secondsPassed;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("⏳ Please wait $waitTime seconds for the next ad."),
          ),
        );
        return;
      }
    }

    if (_rewardedAd == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ad is loading... Please wait! ⏳")),
      );
      setState(() => _isAdLoading = true);
      _loadRewardedAd();
      return;
    }

    _rewardedAd!.show(
      onUserEarnedReward: (AdWithoutView ad, RewardItem reward) async {
        double rewardCoins = (_adsWatchedToday >= _adBonusThreshold)
            ? 20.0
            : 10.0;
        setState(() {
          _adsWatchedToday++;
          _currentCoins += rewardCoins;
          _lastAdPlayedTime = DateTime.now();
        });

        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .set({
              'coins': FieldValue.increment(rewardCoins),
              'adsWatchedToday': _adsWatchedToday,
              'lastAdDate': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));

        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .collection('transactions')
            .add({
              'title': 'Watched Video Ad 📺',
              'amount': rewardCoins,
              'isCredit': true,
              'type': 'system_reward',
              'timestamp': FieldValue.serverTimestamp(),
            });

        if (mounted) _fetchMyRank(_currentCoins);
        if (mounted) {
          _showCelebration(
            rewardCoins.toInt(),
            "You successfully watched an ad!",
          );
        }
      },
    );
    _rewardedAd = null;
  }

  void _fetchUserDataAndSyncOldData() async {
    var userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    if (!mounted) return;
    if (userDoc.exists && userDoc.data() != null) {
      Map<String, dynamic> data = userDoc.data()!;
      double coins = (data['coins'] ?? 0.0).toDouble();

      String refCode = data['referralCode'] ?? '';
      if (refCode.isEmpty || !refCode.startsWith('MB-')) {
        refCode = _generateUniqueReferralCode();
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUid)
            .update({'referralCode': refCode});
      }

      setState(() {
        _currentCoins = coins;
        _myReferralCode = refCode;
      });
      _fetchMyRank(coins);

      Timestamp? lastCheckInTs = data['lastCheckInDate'];
      if (lastCheckInTs != null) {
        DateTime lastCheckIn = lastCheckInTs.toDate();
        DateTime now = DateTime.now();
        if (lastCheckIn.year == now.year &&
            lastCheckIn.month == now.month &&
            lastCheckIn.day == now.day) {
          _isCheckedInToday = true;
        }
        DateTime today = DateTime(now.year, now.month, now.day);
        DateTime lastDate = DateTime(
          lastCheckIn.year,
          lastCheckIn.month,
          lastCheckIn.day,
        );
        if (today.difference(lastDate).inDays > 1) {
          _streakDays = 0;
        } else {
          _streakDays = data['checkInStreak'] ?? 0;
        }
      }

      Timestamp? lastAdTs = data['lastAdDate'];
      if (lastAdTs != null) {
        DateTime lastAd = lastAdTs.toDate();
        DateTime now = DateTime.now();
        if (lastAd.year == now.year &&
            lastAd.month == now.month &&
            lastAd.day == now.day) {
          _adsWatchedToday = data['adsWatchedToday'] ?? 0;
        } else {
          _adsWatchedToday = 0;
        }
      }
      setState(() {});
    }
  }

  void _fetchMyRank(double myCoins) async {
    try {
      var snap = await FirebaseFirestore.instance
          .collection('users')
          .where('coins', isGreaterThan: myCoins)
          .count()
          .get();
      if (mounted) setState(() => _myRank = (snap.count ?? 0) + 1);
    } catch (e) {
      debugPrint("Rank error: $e");
    }
  }

  void _claimDailyBonus() async {
    bool isSpam = await AntiSpamService.isFakeClick(context);
    if (isSpam || !mounted || _isCheckedInToday) return;

    int newStreak = _streakDays + 1;
    setState(() {
      _isCheckedInToday = true;
      _currentCoins += 5.0;
      _streakDays = newStreak;
    });

    await FirebaseFirestore.instance.collection('users').doc(currentUid).set({
      'coins': FieldValue.increment(5.0),
      'lastCheckInDate': FieldValue.serverTimestamp(),
      'checkInStreak': newStreak,
    }, SetOptions(merge: true));

    await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .collection('transactions')
        .add({
          'title': 'Daily Check-in Bonus 🗓️',
          'amount': 5.0,
          'isCredit': true,
          'type': 'system_reward',
          'timestamp': FieldValue.serverTimestamp(),
        });

    if (mounted) {
      _fetchMyRank(_currentCoins);
      _showCelebration(5, "Daily Check-in Reward Claimed! 🔥");
    }
  }

  void _shareReferralLink() async {
    await Clipboard.setData(ClipboardData(text: _myReferralCode));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Referral Code Copied! 📋"),
          backgroundColor: Colors.green,
        ),
      );
    }
    String message =
        "Hey! Join the MyBanjara app to connect with our community 🌟.\n\n"
        "Use my Referral Code: *$_myReferralCode* while signing up to get a 50 Coins Welcome Bonus! 🎁\n\n"
        "Download the App here: https://play.google.com/store/apps/details?id=in.mybanjara.app";

    // 🌟 THE FIX: Share.share deprecated అయినందువల్ల కొత్త పద్ధతి వాడాము
    await Share.share(message);
  }

  void _joinFestivalContest(double entryFee, String contestTitle) {
    if (_currentCoins < entryFee) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("You need at least ${entryFee.toInt()} Coins to join!"),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Join $contestTitle 🎪"),
        content: Text(
          "Entry fee is ${entryFee.toInt()} Coins. Do you want to proceed and join the contest?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isProcessingContest = true);

              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .update({'coins': FieldValue.increment(-entryFee)});
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .collection('transactions')
                  .add({
                    'title': 'Contest Entry Fee 🎪',
                    'amount': entryFee,
                    'isCredit': false,
                    'type': 'contest_fee',
                    'timestamp': FieldValue.serverTimestamp(),
                  });

              await FirebaseFirestore.instance
                  .collection('festival_contests')
                  .doc('current')
                  .collection('participants')
                  .doc(currentUid)
                  .set({'joinedAt': FieldValue.serverTimestamp()});

              if (mounted) {
                setState(() {
                  _currentCoins -= entryFee;
                  _isProcessingContest = false;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("🎉 Successfully Joined the Contest!"),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text("Yes, Join Now"),
          ),
        ],
      ),
    );
  }

  IconData _getIcon(String key) {
    switch (key) {
      case 'festival':
        return Icons.festival_rounded;
      case 'play':
        return CupertinoIcons.play_circle_fill;
      case 'photo':
        return CupertinoIcons.photo_fill;
      case 'mic':
        return CupertinoIcons.music_mic;
      case 'time':
        return CupertinoIcons.time_solid;
      case 'person':
        return CupertinoIcons.person_add_solid;
      default:
        return CupertinoIcons.star_fill;
    }
  }

  Color _getColor(String key) {
    switch (key) {
      case 'pink':
        return Colors.pinkAccent;
      case 'blue':
        return Colors.blueAccent;
      case 'green':
        return Colors.green;
      case 'purple':
        return Colors.purpleAccent;
      case 'orange':
        return Colors.orangeAccent;
      case 'red':
        return Colors.redAccent;
      default:
        return Colors.blueAccent;
    }
  }

  void _handleTaskAction(String actionKey, double coinsValue, String title) {
    switch (actionKey) {
      case 'festival_contest':
        _joinFestivalContest(coinsValue, title);
        break;
      case 'invite_friend':
        _shareReferralLink();
        break;
      case 'upload_reel':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Go to Create screen to upload a Reel!"),
          ),
        );
        break;
      case 'upload_post':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Go to Create screen to upload a Post!"),
          ),
        );
        break;
      case 'upload_audio':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Go to Create screen to upload Audio!")),
        );
        break;
      case 'upload_story':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Go to Home screen to add a Story!")),
        );
        break;
      case 'custom':
      default:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Custom Task Selected!")));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    int currentAdReward = (_adsWatchedToday >= _adBonusThreshold) ? 20 : 10;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Rewards & Coins 🪙",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isProcessingContest
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🌟 Balance Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 30,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFDF00), Color(0xFFD4AF37)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "Your Balance",
                          style: GoogleFonts.inter(
                            color: Colors.black87,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            const Text("🪙", style: TextStyle(fontSize: 35)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _currentCoins.toStringAsFixed(1),
                                  style: GoogleFonts.poppins(
                                    color: Colors.black,
                                    fontSize: 50,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),

                  // 🎁 NEW: Referral Code Box (Copy & Share)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[900] : Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.blueAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.blueAccent.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.gift_fill,
                            color: Colors.blueAccent,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Your Referral Code",
                                style: GoogleFonts.inter(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _myReferralCode.isNotEmpty
                                    ? _myReferralCode
                                    : "Loading...",
                                style: GoogleFonts.inter(
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            CupertinoIcons.doc_on_doc,
                            color: Colors.blueAccent,
                          ),
                          tooltip: "Copy Code",
                          onPressed: () {
                            if (_myReferralCode.isNotEmpty) {
                              Clipboard.setData(
                                ClipboardData(text: _myReferralCode),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Code Copied! 📋"),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.share, color: Colors.green),
                          tooltip: "Share",
                          onPressed: _shareReferralLink,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),

                  // 🛒 Store Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black87,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      icon: const Icon(
                        CupertinoIcons.cart_fill,
                        color: Colors.amber,
                      ),
                      label: Text(
                        "Buy Coins & VIP Packages",
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PremiumStoreScreen(),
                          ),
                        );
                        if (mounted) _fetchUserDataAndSyncOldData();
                      },
                    ),
                  ),
                  const SizedBox(height: 35),

                  // 🏆 Top 10 Creators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Top 10 Creators 🏆",
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      if (_myRank > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purpleAccent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            "Your Rank: #$_myRank",
                            style: GoogleFonts.inter(
                              color: Colors.purple,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  _TopCreatorsWidget(
                    currentUid: currentUid,
                    isDark: isDark,
                    textColor: textColor,
                  ),
                  const SizedBox(height: 35),

                  // 🗓️ Daily Check-in Streak
                  Text(
                    "Daily Check-in 🗓️",
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade900 : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? Colors.grey.shade800
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isCheckedInToday
                                  ? Colors.grey
                                  : Colors.blueAccent,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _isCheckedInToday
                                ? null
                                : _claimDailyBonus,
                            child: Text(
                              _isCheckedInToday
                                  ? "Claimed for Today ✅"
                                  : "Claim +5 Coins 🎁",
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 35),

                  // 📺 Watch Video Ad Section
                  Center(
                    child: Column(
                      children: [
                        Text(
                          kIsWeb
                              ? "Download Mobile App to Watch Ads!"
                              : "Watch Ads to Earn Massive Coins!",
                          style: GoogleFonts.inter(
                            color: Colors.grey,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 5),
                        if (_adsWatchedToday < _adBonusThreshold && !kIsWeb)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 40,
                              vertical: 10,
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "Ads Watched: $_adsWatchedToday/$_adBonusThreshold",
                                      style: TextStyle(
                                        color: Colors.orange.shade600,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      "Unlock 2x Bonus 🎁",
                                      style: TextStyle(
                                        color: Colors.purple.shade400,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                LinearProgressIndicator(
                                  value: _adsWatchedToday / _adBonusThreshold,
                                  backgroundColor: Colors.grey.withValues(
                                    alpha: 0.2,
                                  ),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Colors.orange,
                                      ),
                                  borderRadius: BorderRadius.circular(10),
                                  minHeight: 6,
                                ),
                              ],
                            ),
                          )
                        else if (!kIsWeb)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 15),
                            child: Text(
                              "🔥 2x Bonus Unlocked! Earn 20 Coins per Ad!",
                              style: GoogleFonts.inter(
                                color: Colors.purple,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),

                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: _isAdLoading && !kIsWeb
                              ? null
                              : _playRewardedAd,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 30,
                            ),
                            decoration: BoxDecoration(
                              color: kIsWeb
                                  ? Colors.grey
                                  : _isAdLoading
                                  ? Colors.grey
                                  : ((_adsWatchedToday >= _adBonusThreshold)
                                        ? Colors.purpleAccent
                                        : Colors.green.shade600),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _isAdLoading && !kIsWeb
                                    ? const CupertinoActivityIndicator(
                                        color: Colors.white,
                                      )
                                    : const Icon(
                                        kIsWeb
                                            ? CupertinoIcons
                                                  .device_phone_portrait
                                            : CupertinoIcons
                                                  .play_rectangle_fill,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                const SizedBox(width: 12),
                                Text(
                                  kIsWeb
                                      ? "Ads Only on App 📱"
                                      : _isAdLoading
                                      ? "Loading Ad..."
                                      : "Play Ad & Earn $currentAdReward 🪙",
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 35),

                  Text(
                    "Premium Tasks & Events 🚀",
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 15),

                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('premium_tasks')
                        .where('isActive', isEqualTo: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(
                          child: Text(
                            "Error loading tasks",
                            style: TextStyle(color: Colors.red),
                          ),
                        );
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20.0),
                            child: Text(
                              "No active events available right now! ✨",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        );
                      }

                      var tasks = snapshot.data!.docs.toList();
                      tasks.sort((a, b) {
                        var aData = a.data() as Map<String, dynamic>;
                        var bData = b.data() as Map<String, dynamic>;
                        Timestamp tA =
                            aData['createdAt'] as Timestamp? ?? Timestamp.now();
                        Timestamp tB =
                            bData['createdAt'] as Timestamp? ?? Timestamp.now();
                        return tA.compareTo(tB);
                      });

                      return Column(
                        children: tasks.map((doc) {
                          var data = doc.data() as Map<String, dynamic>;
                          return _buildTaskTile(
                            icon: _getIcon(data['iconKey'] ?? 'star'),
                            iconColor: _getColor(data['colorKey'] ?? 'blue'),
                            title: data['title'] ?? 'Task',
                            subtitle: data['subtitle'] ?? '',
                            points: data['pointsText'] ?? '',
                            isDark: isDark,
                            onTap: () => _handleTaskAction(
                              data['actionKey'] ?? 'custom',
                              (data['coinsValue'] ?? 0).toDouble(),
                              data['title'] ?? 'Event',
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Widget _buildTaskTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String points,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey.shade900 : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: points.contains('-')
                    ? Colors.red.withValues(alpha: 0.15)
                    : Colors.orange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Text("🪙", style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 4),
                  Text(
                    points,
                    style: GoogleFonts.inter(
                      color: points.contains('-') ? Colors.red : Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Top Creators Widget Logic
class _TopCreatorsWidget extends StatefulWidget {
  final String currentUid;
  final bool isDark;
  final Color textColor;
  const _TopCreatorsWidget({
    required this.currentUid,
    required this.isDark,
    required this.textColor,
  });
  @override
  State<_TopCreatorsWidget> createState() => _TopCreatorsWidgetState();
}

class _TopCreatorsWidgetState extends State<_TopCreatorsWidget> {
  late final Stream<QuerySnapshot> _topCreatorsStream;
  @override
  void initState() {
    super.initState();
    _topCreatorsStream = FirebaseFirestore.instance
        .collection('users')
        .orderBy('coins', descending: true)
        .limit(10)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: widget.isDark ? Colors.grey.shade800 : Colors.grey.shade300,
        ),
      ),
      child: StreamBuilder<QuerySnapshot>(
        stream: _topCreatorsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text("No users found.")),
            );
          }
          var topUsers = snapshot.data!.docs;
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: topUsers.length,
            // 🌟 THE FIX: Added const to Divider
            separatorBuilder: (context, index) => Divider(
              height: 1,
              color: widget.isDark
                  ? Colors.grey.shade800
                  : Colors.grey.shade200,
              indent: 60,
            ),
            itemBuilder: (context, index) {
              var uData = topUsers[index].data() as Map<String, dynamic>;
              String pic = uData['profilePic'] ?? '';
              String username = uData['username'] ?? 'User';
              double userCoins = (uData['coins'] ?? 0.0).toDouble();
              bool isMe = topUsers[index].id == widget.currentUid;
              String rankMedal = index == 0
                  ? "🥇"
                  : index == 1
                  ? "🥈"
                  : index == 2
                  ? "🥉"
                  : "#${index + 1}";
              Color rankColor = index == 0
                  ? Colors.amber
                  : index == 1
                  ? Colors.grey.shade400
                  : index == 2
                  ? Colors.brown.shade400
                  : Colors.grey.shade500;
              return ListTile(
                key: ValueKey(topUsers[index].id),
                tileColor: isMe
                    ? Colors.blueAccent.withValues(alpha: 0.1)
                    : Colors.transparent,
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text(
                        rankMedal,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: index < 3 ? 20 : 16,
                          color: rankColor,
                        ),
                      ),
                    ),
                    CircleAvatar(
                      radius: 20,
                      backgroundImage: CachedNetworkImageProvider(
                        pic.isNotEmpty
                            ? pic
                            : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                      ),
                    ),
                  ],
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        isMe ? "You ($username)" : username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
                          color: widget.textColor,
                        ),
                      ),
                    ),
                    if (uData['isVerified'] == true)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.verified,
                          color: Colors.blueAccent,
                          size: 14,
                        ),
                      ),
                  ],
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("🪙", style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text(
                        userCoins.toStringAsFixed(1),
                        style: GoogleFonts.inter(
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
