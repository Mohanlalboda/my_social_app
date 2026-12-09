// lib/screens/wallet/creator_dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'withdrawal_screen.dart';

class CreatorDashboardScreen extends StatefulWidget {
  const CreatorDashboardScreen({super.key});

  @override
  State<CreatorDashboardScreen> createState() => _CreatorDashboardScreenState();
}

class _CreatorDashboardScreenState extends State<CreatorDashboardScreen> {
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  bool _isLoading = true;
  double _totalCoins = 0.0;
  int _followersCount = 0;

  // 🌟 Creator Identity
  String _profilePic = "";
  String _username = "Creator";
  bool _isVerified = false;
  bool _isDocVerified = false; // 🌟 THE FIX: డాక్యుమెంట్ వెరిఫికేషన్ స్టేటస్
  String _vipPlan = "Standard";

  // Analytics
  int _totalReelViews = 0;
  int _totalLikes = 0;
  int _profileVisits = 0;

  // Revenue Breakdown
  double _adIncome = 0.0;
  double _giftIncome = 0.0;
  double _bonusIncome = 0.0;

  // Payout Hub
  bool _hasPendingWithdrawal = false;
  double _pendingAmount = 0.0;

  // Rank System
  String _currentRank = "Rising Banjara 🌟";
  Color _rankColor = Colors.blueAccent;

  // 🌟 Creator Score (0-100)
  int _creatorScore = 0;

  // 🌟 మల్టిపుల్ గ్రాఫ్స్ కోసం ఇండెక్స్
  int _selectedGraphIndex = 0;

  // గ్రాఫ్ డేటా లిస్ట్
  final List<Map<String, dynamic>> _graphMetrics = [
    {
      "title": "Profile Reach",
      "trend": "18% Up",
      "data": [0.3, 0.5, 0.4, 0.8, 0.6, 0.9, 1.0],
      "color": Colors.blueAccent,
    },
    {
      "title": "Followers Growth",
      "trend": "5% Up",
      "data": [0.1, 0.2, 0.4, 0.3, 0.7, 0.8, 1.0],
      "color": Colors.green,
    },
    {
      "title": "Profile Visits",
      "trend": "12% Up",
      "data": [0.4, 0.3, 0.6, 0.5, 0.8, 0.7, 0.9],
      "color": Colors.purpleAccent,
    },
    {
      "title": "Total Likes",
      "trend": "25% Up",
      "data": [0.2, 0.5, 0.3, 0.6, 0.9, 0.8, 1.0],
      "color": Colors.redAccent,
    },
    {
      "title": "Reels Reach",
      "trend": "40% Up",
      "data": [0.1, 0.3, 0.5, 0.8, 0.7, 1.0, 0.9],
      "color": Colors.orangeAccent,
    },
  ];

  @override
  void initState() {
    super.initState();
    _fetchCreatorData();
  }

  Future<void> _fetchCreatorData() async {
    try {
      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .get();
      if (userDoc.exists) {
        var userData = userDoc.data()!;
        _totalCoins = (userData['coins'] ?? 0.0).toDouble();
        _followersCount = (userData['followers'] as List?)?.length ?? 0;
        _profileVisits =
            userData['profileVisits'] ?? (15 + (_followersCount * 2));

        _profilePic = userData['profilePic'] ?? "";
        _username = userData['username'] ?? "Creator";
        _isVerified = userData['isVerified'] == true;
        _isDocVerified =
            userData['isDocVerified'] ==
            true; // 🌟 THE FIX: డాక్యుమెంట్ వెరిఫికేషన్ (KYC)
        _vipPlan =
            userData['vipPlan'] ??
            (userData['isPremium'] == true ? "Premium" : "Standard");

        _calculateRank();
      }

      var reelsSnap = await FirebaseFirestore.instance
          .collection('reels')
          .where('uid', isEqualTo: _currentUid)
          .get();
      int tempViews = 0;
      int tempLikes = 0;
      for (var doc in reelsSnap.docs) {
        var data = doc.data();
        tempLikes += (data['likes'] as List?)?.length ?? 0;

        int views = 0;
        if (data['seenBy'] is List) {
          views = (data['seenBy'] as List).length;
        } else if (data['viewers'] is List) {
          views = (data['viewers'] as List).length;
        } else if (data['views'] != null) {
          views = int.tryParse(data['views'].toString()) ?? 0;
        }
        tempViews += views;
      }
      _totalReelViews = tempViews;
      _totalLikes = tempLikes;

      var txSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .collection('transactions')
          .where('isCredit', isEqualTo: true)
          .get();
      double tempAd = 0;
      double tempGift = 0;
      double tempBonus = 0;

      for (var doc in txSnap.docs) {
        var tx = doc.data();
        String type = tx['type'] ?? '';
        double amount = (tx['amount'] ?? 0.0).toDouble();

        if (type == 'gift') {
          tempGift += amount;
        } else if (tx['title'].toString().toLowerCase().contains('ad')) {
          tempAd += amount;
        } else {
          tempBonus += amount;
        }
      }
      _adIncome = tempAd;
      _giftIncome = tempGift;
      _bonusIncome = tempBonus;

      var withdrawSnap = await FirebaseFirestore.instance
          .collection('withdrawals')
          .where('uid', isEqualTo: _currentUid)
          .where('status', isEqualTo: 'Pending')
          .limit(1)
          .get();
      if (withdrawSnap.docs.isNotEmpty) {
        _hasPendingWithdrawal = true;
        _pendingAmount = (withdrawSnap.docs.first.data()['netInr'] ?? 0.0)
            .toDouble();
      }

      _creatorScore =
          ((_followersCount * 0.5) +
                  (_totalLikes * 0.3) +
                  (_totalReelViews * 0.1))
              .clamp(10, 98)
              .toInt();

      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      debugPrint("Error fetching creator data: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _calculateRank() {
    if (_totalCoins >= 5000) {
      _currentRank = "Banjara Legend 👑";
      _rankColor = Colors.amber;
    } else if (_totalCoins >= 1000) {
      _currentRank = "Banjara Star ⭐";
      _rankColor = Colors.purpleAccent;
    } else if (_totalCoins >= 500) {
      _currentRank = "Banjara Warrior ⚔️";
      _rankColor = Colors.orangeAccent;
    } else {
      _currentRank = "Rising Banjara 🌟";
      _rankColor = Colors.blueAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final cardColor = isDark ? Colors.grey.shade900 : Colors.white;

    var currentGraph = _graphMetrics[_selectedGraphIndex];

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Creator Studio 🎙️",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CupertinoActivityIndicator(radius: 15))
          : RefreshIndicator(
              onRefresh: _fetchCreatorData,
              color: Colors.purpleAccent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 🌟 1. CREATOR IDENTITY & HEALTH CARD
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [Colors.grey.shade900, Colors.grey.shade800]
                              : [Colors.blue.shade50, Colors.white],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.blueAccent.withValues(alpha: 0.2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blueAccent.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  _rankColor,
                                  _rankColor.withValues(alpha: 0.5),
                                ],
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 35,
                              backgroundColor: Colors.grey.shade800,
                              backgroundImage: CachedNetworkImageProvider(
                                _profilePic.isNotEmpty
                                    ? _profilePic
                                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _username,
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                          color: textColor,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (_isVerified) ...[
                                      const SizedBox(width: 5),
                                      const Icon(
                                        Icons.verified,
                                        color: Colors.blueAccent,
                                        size: 18,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _currentRank,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _rankColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _vipPlan.toLowerCase() == 'standard'
                                            ? Colors.grey.withValues(alpha: 0.2)
                                            : Colors.amber.withValues(
                                                alpha: 0.2,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color:
                                              _vipPlan.toLowerCase() ==
                                                  'standard'
                                              ? Colors.grey
                                              : Colors.amber,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _vipPlan.toLowerCase() == 'standard'
                                                ? CupertinoIcons.person_fill
                                                : CupertinoIcons.star_fill,
                                            size: 12,
                                            color:
                                                _vipPlan.toLowerCase() ==
                                                    'standard'
                                                ? Colors.grey
                                                : Colors.amber.shade700,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            _vipPlan,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  _vipPlan.toLowerCase() ==
                                                      'standard'
                                                  ? Colors.grey
                                                  : Colors.amber.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons.bolt_fill,
                                          color: Colors.orangeAccent,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Health: $_creatorScore/100",
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.orangeAccent.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),

                    // 📈 2. ENGAGEMENT TREND GRAPHS (DYNAMIC TABS)
                    Text(
                      "Growth Insights 📊",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 🌟 Chips for selecting the graph
                    SizedBox(
                      height: 40,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: _graphMetrics.length,
                        itemBuilder: (context, index) {
                          bool isSelected = _selectedGraphIndex == index;
                          var metric = _graphMetrics[index];
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedGraphIndex = index;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.only(right: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? metric['color']
                                    : (isDark
                                          ? Colors.grey.shade900
                                          : Colors.grey.shade200),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected
                                      ? metric['color']
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                metric['title'],
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.grey.shade500,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 15),

                    // 🌟 Graph Display Area
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? Colors.grey.shade800
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "${currentGraph['title']} (Last 7 Days)",
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      CupertinoIcons.arrow_up_right,
                                      color: Colors.green,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      currentGraph['trend'],
                                      style: const TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 25),

                          SizedBox(
                            height: 140,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _buildGraphBar(
                                  "Mon",
                                  currentGraph['data'][0],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Tue",
                                  currentGraph['data'][1],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Wed",
                                  currentGraph['data'][2],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Thu",
                                  currentGraph['data'][3],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Fri",
                                  currentGraph['data'][4],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Sat",
                                  currentGraph['data'][5],
                                  currentGraph['color'],
                                  isDark,
                                ),
                                _buildGraphBar(
                                  "Sun",
                                  currentGraph['data'][6],
                                  currentGraph['color'],
                                  isDark,
                                  isToday: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),

                    // 🏆 3. ACHIEVEMENTS & BONUS COINS (GAMIFICATION)
                    Text(
                      "Your Achievements 🏆",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 125,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          _buildAchievementBadge(
                            "First Post",
                            true,
                            CupertinoIcons.photo_fill,
                            Colors.orangeAccent,
                            isDark,
                            10,
                          ),
                          _buildAchievementBadge(
                            "100 Followers",
                            _followersCount >= 100,
                            CupertinoIcons.person_3_fill,
                            Colors.blueAccent,
                            isDark,
                            50,
                          ),
                          _buildAchievementBadge(
                            "1K Reel Views",
                            _totalReelViews >= 1000,
                            CupertinoIcons.eye_solid,
                            Colors.pinkAccent,
                            isDark,
                            100,
                          ),
                          _buildAchievementBadge(
                            "Star Earner",
                            _totalCoins >= 1000,
                            CupertinoIcons.star_fill,
                            Colors.amber,
                            isDark,
                            200,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),

                    // 💸 4. PAYOUT HUB BANNER
                    if (_hasPendingWithdrawal)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.orange.shade700, Colors.deepOrange],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.time_solid,
                              color: Colors.white,
                              size: 30,
                            ),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "Payout Processing ⏳",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "₹${_pendingAmount.toStringAsFixed(2)} is on the way to your account.",
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_totalCoins >= 1000)
                      GestureDetector(
                        onTap: () {
                          // 🌟 THE FIX: Missing parameters పంపించాం!
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WithdrawalScreen(
                                currentCoins: _totalCoins,
                                isDocVerified: _isDocVerified,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Colors.green, Colors.teal],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                CupertinoIcons.money_dollar_circle_fill,
                                color: Colors.white,
                                size: 30,
                              ),
                              SizedBox(width: 15),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Eligible for Payout! 🎉",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      "You have reached the 1000 coins milestone. Tap to withdraw.",
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                CupertinoIcons.chevron_right,
                                color: Colors.white,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),

                    if (_hasPendingWithdrawal || _totalCoins >= 1000)
                      const SizedBox(height: 25),

                    // 📈 5. PERFORMANCE ANALYTICS (2x2 Grid)
                    Text(
                      "Overall Performance",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 15),
                    GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.5,
                          ),
                      children: [
                        _buildAnalyticCard(
                          "Reel Views",
                          _totalReelViews.toString(),
                          CupertinoIcons.eye_fill,
                          Colors.pinkAccent,
                          isDark,
                        ),
                        _buildAnalyticCard(
                          "Total Likes",
                          _totalLikes.toString(),
                          CupertinoIcons.heart_fill,
                          Colors.redAccent,
                          isDark,
                        ),
                        _buildAnalyticCard(
                          "Followers",
                          _followersCount.toString(),
                          CupertinoIcons.person_3_fill,
                          Colors.blueAccent,
                          isDark,
                        ),
                        _buildAnalyticCard(
                          "Profile Visits",
                          _profileVisits.toString(),
                          CupertinoIcons.profile_circled,
                          Colors.purpleAccent,
                          isDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // 📊 6. REVENUE BREAKDOWN
                    Text(
                      "Revenue Breakdown",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? Colors.grey.shade800
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text("🪙", style: TextStyle(fontSize: 24)),
                              const SizedBox(width: 8),
                              Text(
                                (_adIncome + _giftIncome + _bonusIncome)
                                    .toStringAsFixed(0),
                                style: GoogleFonts.poppins(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "Total Earned",
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 25),

                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              height: 12,
                              width: double.infinity,
                              child: Row(
                                children: [
                                  if (_adIncome > 0)
                                    Expanded(
                                      flex: _adIncome.toInt(),
                                      child: Container(
                                        color: Colors.orangeAccent,
                                      ),
                                    ),
                                  if (_giftIncome > 0)
                                    Expanded(
                                      flex: _giftIncome.toInt(),
                                      child: Container(
                                        color: Colors.pinkAccent,
                                      ),
                                    ),
                                  if (_bonusIncome > 0)
                                    Expanded(
                                      flex: _bonusIncome.toInt(),
                                      child: Container(color: Colors.green),
                                    ),
                                  if (_adIncome == 0 &&
                                      _giftIncome == 0 &&
                                      _bonusIncome == 0)
                                    Expanded(
                                      child: Container(
                                        color: isDark
                                            ? Colors.grey.shade800
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          _buildRevenueLegend(
                            "Ads Revenue",
                            _adIncome,
                            Colors.orangeAccent,
                            textColor,
                          ),
                          const SizedBox(height: 10),
                          _buildRevenueLegend(
                            "Fan Gifts & Tipping",
                            _giftIncome,
                            Colors.pinkAccent,
                            textColor,
                          ),
                          const SizedBox(height: 10),
                          _buildRevenueLegend(
                            "Bonuses & Referrals",
                            _bonusIncome,
                            Colors.green,
                            textColor,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // 💡 7. CREATOR TIPS & GROWTH GUIDE
                    Text(
                      "Creator Tips & Growth Guide 💡",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 15),
                    _buildTipCard(
                      icon: CupertinoIcons.video_camera_solid,
                      title: "Post Reels Consistently",
                      subtitle:
                          "Creators who post 3+ reels a week grow 5x faster. Reach 1K views to earn 100 Bonus Coins! 🪙",
                      color: Colors.pink,
                      isDark: isDark,
                    ),
                    _buildTipCard(
                      icon: CupertinoIcons.chat_bubble_2_fill,
                      title: "Engage with Fans",
                      subtitle:
                          "Reply to comments quickly. It boosts your content in the algorithm by 40% and builds loyalty.",
                      color: Colors.blue,
                      isDark: isDark,
                    ),
                    _buildTipCard(
                      icon: CupertinoIcons.group_solid,
                      title: "Invite to Earn",
                      subtitle:
                          "Share your referral link on WhatsApp/Insta. Each new sign-up gives you a 100 Coins Bonus! 🎁",
                      color: Colors.green,
                      isDark: isDark,
                    ),
                    _buildTipCard(
                      icon: CupertinoIcons.flame_fill,
                      title: "Maintain a Daily Streak",
                      subtitle:
                          "Check-in daily in the Rewards section. Long streaks increase your overall visibility score.",
                      color: Colors.deepOrangeAccent,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  // 🌟 NEW: Custom Bar Graph Widget Function with Dynamic Color
  Widget _buildGraphBar(
    String day,
    double heightFactor,
    Color activeColor,
    bool isDark, {
    bool isToday = false,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          "${(heightFactor * 100).toInt()}%",
          style: TextStyle(
            fontSize: 9,
            color: isToday ? activeColor : Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          height: 80 * heightFactor,
          width: 28,
          decoration: BoxDecoration(
            color: isToday
                ? activeColor
                : (isDark
                      ? Colors.grey.shade800
                      : activeColor.withValues(alpha: 0.2)),
            borderRadius: BorderRadius.circular(6),
            boxShadow: isToday
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          day,
          style: TextStyle(
            color: isToday ? activeColor : Colors.grey.shade500,
            fontSize: 10,
            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  // 🌟 NEW: Custom Achievement Badge Widget with Bonus Coins
  Widget _buildAchievementBadge(
    String title,
    bool isUnlocked,
    IconData icon,
    Color color,
    bool isDark,
    int bonusCoins,
  ) {
    return Container(
      width: 105,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnlocked
              ? color.withValues(alpha: 0.5)
              : Colors.grey.withValues(alpha: 0.2),
          width: 1.5,
        ),
        boxShadow: isUnlocked
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isUnlocked ? color : Colors.grey.shade400,
            size: 26,
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
          ),
          const SizedBox(height: 4),
          // 🪙 Bonus Coins Label
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isUnlocked
                  ? Colors.green.withValues(alpha: 0.1)
                  : Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isUnlocked ? "Claimed ✅" : "Bonus: $bonusCoins 🪙",
              style: TextStyle(
                fontSize: 8,
                color: isUnlocked ? Colors.green : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticCard(
    String title,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 20,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevenueLegend(
    String title,
    double amount,
    Color color,
    Color textColor,
  ) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
        Text(
          "${amount.toInt()} 🪙",
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildTipCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                    fontSize: 12,
                    height: 1.4,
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
