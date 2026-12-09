// lib/screens/store/premium_store_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../services/iap_service.dart';
import '../../../services/coin_economy_service.dart';
import '../../../services/fcm_sender_service.dart';

class PremiumStoreScreen extends StatefulWidget {
  const PremiumStoreScreen({super.key});

  @override
  State<PremiumStoreScreen> createState() => _PremiumStoreScreenState();
}

class _PremiumStoreScreenState extends State<PremiumStoreScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // 🌟 డ్యూరేషన్ ని బట్టి సరైన Product ID తయారు చేసే ఫంక్షన్
  String _buildFullProductId(String baseId, String duration) {
    if (duration == 'Lifetime') return baseId;
    switch (duration) {
      case '1 Month':
        return '${baseId}_1m';
      case '3 Months':
        return '${baseId}_3m';
      case '6 Months':
        return '${baseId}_6m';
      case '1 Year':
        return '${baseId}_1y';
      default:
        return baseId;
    }
  }

  // 🌟 1. REAL GOOGLE PLAY BILLING INTEGRATION
  void _initiatePurchase(String productId, String duration) {
    final String fullProductId = _buildFullProductId(productId, duration);

    try {
      if (!IAPService().isAvailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Play Store is not available. (Test Mode: Buy $fullProductId for $duration)",
            ),
            backgroundColor: Colors.orangeAccent,
          ),
        );
      }

      ProductDetails product = IAPService().products.firstWhere(
        (p) => p.id == fullProductId,
        orElse: () =>
            IAPService().products.firstWhere((p) => p.id == productId),
      );
      IAPService().buyProduct(product);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Product '$fullProductId' is not active on Play Store yet!",
          ),
          backgroundColor: Colors.blueAccent,
        ),
      );
    }
  }

  // 🌟 ఏ పోస్ట్ లేదా రీల్ బూస్ట్ చేయాలో సెలెక్ట్ చేసుకునే Bottom Sheet
  Future<Map<String, String>?> _showSelectContentBottomSheet(
    String boostName,
    int targetViews,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black;

    return await showModalBottomSheet<Map<String, String>>(
      context: context,
      backgroundColor: bgColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return DefaultTabController(
          length: 2,
          child: SizedBox(
            height: MediaQuery.of(sheetCtx).size.height * 0.65,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  "Select Content for $boostName 🚀",
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Get +$targetViews guaranteed reach on selected content",
                  style: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                const TabBar(
                  labelColor: Colors.blueAccent,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: Colors.blueAccent,
                  tabs: [
                    Tab(text: "📸 My Posts"),
                    Tab(text: "🎬 My Reels"),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // 1. User's Posts List
                      _buildUserContentList(
                        collection: 'posts',
                        contentType: 'post',
                        textColor: textColor,
                        sheetCtx: sheetCtx,
                      ),
                      // 2. User's Reels List
                      _buildUserContentList(
                        collection: 'reels',
                        contentType: 'reel',
                        textColor: textColor,
                        sheetCtx: sheetCtx,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserContentList({
    required String collection,
    required String contentType,
    required Color textColor,
    required BuildContext sheetCtx,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .where('uid', isEqualTo: currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              "No $collection found to boost.",
              style: const TextStyle(color: Colors.grey),
            ),
          );
        }

        var docs = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            var data = docs[index].data() as Map<String, dynamic>;
            String caption =
                data['description'] ?? data['caption'] ?? 'No Caption';
            String thumbUrl = '';
            if (data['postUrl'] is String) {
              thumbUrl = data['postUrl'];
            } else if (data['postUrls'] is List &&
                (data['postUrls'] as List).isNotEmpty) {
              thumbUrl = data['postUrls'][0];
            } else if (data['thumbnailUrl'] is String) {
              thumbUrl = data['thumbnailUrl'];
            }

            bool alreadyBoosted = data['isBoosted'] == true;

            return Card(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey.shade900
                  : Colors.grey.shade100,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: thumbUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: thumbUrl,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            width: 48,
                            height: 48,
                            color: Colors.blueAccent.withValues(alpha: 0.2),
                            child: Icon(
                              contentType == 'reel'
                                  ? CupertinoIcons.play_rectangle_fill
                                  : CupertinoIcons.photo,
                              color: Colors.blueAccent,
                            ),
                          ),
                        )
                      : Container(
                          width: 48,
                          height: 48,
                          color: Colors.blueAccent.withValues(alpha: 0.2),
                          child: Icon(
                            contentType == 'reel'
                                ? CupertinoIcons.play_rectangle_fill
                                : CupertinoIcons.photo,
                            color: Colors.blueAccent,
                          ),
                        ),
                ),
                title: Text(
                  caption.isEmpty
                      ? "Untitled ${contentType.toUpperCase()}"
                      : caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: textColor,
                  ),
                ),
                subtitle: Text(
                  alreadyBoosted ? "🔥 Currently Boosted" : "Tap to Boost 🚀",
                  style: TextStyle(
                    fontSize: 12,
                    color: alreadyBoosted ? Colors.orangeAccent : Colors.grey,
                  ),
                ),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetCtx, {
                      'collection': collection,
                      'docId': docs[index].id,
                    });
                  },
                  child: const Text(
                    "Select",
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // 🌟 2. BUY POWER-UPS (Verified Badge removed from here)
  void _buyPowerUp(Map<String, dynamic> package) async {
    if (currentUid.isEmpty) return;

    int cost = package['cost'] ?? 0;
    String packName = package['name'] ?? 'Power Up';
    String packId = package['id'] ?? '';
    int targetViews = package['targetViews'] ?? 0;

    setState(() => _isProcessing = true);

    try {
      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .get();

      Map<String, dynamic> userData = userDoc.data() ?? {};
      bool isAdmin = userData['isAdmin'] == true;
      double myCoins = (userData['coins'] ?? 0.0).toDouble();

      if (!isAdmin && myCoins < cost) {
        setState(() => _isProcessing = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Insufficient Coins! 🪙 You need $cost coins."),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      Map<String, String>? selectedContent;
      bool isReachBoost = packId.startsWith("boost_");

      if (isReachBoost) {
        setState(() => _isProcessing = false);
        selectedContent = await _showSelectContentBottomSheet(
          packName,
          targetViews,
        );
        if (selectedContent == null) {
          return;
        }
        setState(() => _isProcessing = true);
      }

      bool success = isAdmin
          ? true
          : await CoinEconomyService.deductCoinsForPurchase(
              packName,
              cost.toDouble(),
            );

      if (!mounted) return;

      if (success) {
        Map<String, dynamic> updateData = {};

        if (packId == "profile_top_3" || packId == "profile_top_7") {
          int daysToAdd = packId == "profile_top_3" ? 3 : 7;
          DateTime baseDate = DateTime.now();

          if (userData['profileBoostEndsAt'] != null &&
              userData['profileBoostEndsAt'] is Timestamp) {
            DateTime existingEnd = (userData['profileBoostEndsAt'] as Timestamp)
                .toDate();
            if (existingEnd.isAfter(baseDate)) {
              baseDate = existingEnd;
            }
          }

          updateData['isProfileBoosted'] = true;
          updateData['profileBoostEndsAt'] = Timestamp.fromDate(
            baseDate.add(Duration(days: daysToAdd)),
          );
        } else if (isReachBoost && selectedContent != null) {
          await FirebaseFirestore.instance
              .collection(selectedContent['collection']!)
              .doc(selectedContent['docId']!)
              .update({
                'isBoosted': true,
                'boostTargetViews': FieldValue.increment(targetViews),
                'boostedAt': FieldValue.serverTimestamp(),
                'boostPackId': packId,
              });

          updateData['totalBoostsPurchased'] = FieldValue.increment(1);
        }

        if (updateData.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUid)
              .update(updateData);
        }

        setState(() => _isProcessing = false);

        FcmSenderService.sendNotification(
          receiverId: currentUid,
          title: "Feature Unlocked! 🚀",
          body: "You have successfully activated $packName.",
        );

        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              isAdmin ? "🚀 Unlocked Free (Admin)!" : "🚀 Feature Activated!",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Text(
              isReachBoost
                  ? "Your selected content is now boosted with $packName (+$targetViews views target)!"
                  : "You have successfully unlocked $packName. The feature is now active on your profile!",
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  "Awesome!",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      } else {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Purchase Failed! Try again."),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final bgColor = isDark ? Colors.black : Colors.white;

    final List<Map<String, dynamic>> coinPackages = [
      {
        "coins": 1000,
        "price": "10",
        "bonus": "Standard",
        "color": Colors.orangeAccent,
      },
      {
        "coins": 5000,
        "price": "45",
        "bonus": "Save 10%",
        "color": Colors.blueAccent,
      },
      {
        "coins": 10000,
        "price": "80",
        "bonus": "Best Value",
        "color": Colors.purpleAccent,
      },
      {
        "coins": 50000,
        "price": "350",
        "bonus": "Super Saver",
        "color": Colors.green,
      },
    ];

    final List<Map<String, dynamic>> vipPlans = [
      {
        "id": "vip_bronze",
        "name": "Bronze Plan",
        "prices": {
          "1 Month": "99",
          "3 Months": "249",
          "6 Months": "449",
          "1 Year": "799",
        },
        "color1": const Color(0xFFCD7F32),
        "color2": const Color(0xFFA0522D),
        "features": [
          "No Banner & Interstitial Ads",
          "Bronze Profile Badge",
          "2x Daily Check-in Bonus",
        ],
      },
      {
        "id": "vip_silver",
        "name": "Silver Plan",
        "prices": {
          "1 Month": "199",
          "3 Months": "499",
          "6 Months": "899",
          "1 Year": "1599",
        },
        "color1": const Color(0xFFB0C4DE),
        "color2": const Color(0xFF778899),
        "features": [
          "Bronze Features +",
          "Silver Profile Badge",
          "Ghost Mode (Radar Stealth)",
          "1 Free Boost / Month",
        ],
      },
      {
        "id": "vip_gold",
        "name": "Gold Plan",
        "prices": {
          "1 Month": "249",
          "3 Months": "649",
          "6 Months": "1199",
          "1 Year": "2199",
        },
        "color1": const Color(0xFFFFD700),
        "color2": const Color(0xFFDAA520),
        "features": [
          "Silver Features +",
          "Creator Studio Access",
          "Live Streaming (Soon)",
          "4 Free Boosts / Month",
          "100 Coins Welcome Bonus",
        ],
      },
      {
        "id": "vip_platinum",
        "name": "Platinum Plan",
        "prices": {
          "1 Month": "499",
          "3 Months": "1299",
          "6 Months": "2399",
          "1 Year": "3999",
        },
        "color1": const Color(0xFF9400D3),
        "color2": const Color(0xFF4B0082),
        "features": [
          "Gold Features +",
          "Platinum Crown (👑)",
          "Unlimited Radar Pins",
          "Matrimony Premium Access",
          "Priority Live Streaming",
          "1 Free Boost per Day! (Yearly)",
        ],
      },
    ];

    // 🌟 Power-Ups (Verified Badge successfully removed from here)
    final List<Map<String, dynamic>> powerUps = [
      {
        "id": "boost_basic",
        "name": "Basic Reach Boost",
        "desc": "Boost Reel/Post to +1,000 Views.",
        "cost": 5000,
        "targetViews": 1000,
        "icon": CupertinoIcons.rocket_fill,
        "color": Colors.blueAccent,
      },
      {
        "id": "boost_mega",
        "name": "Mega Reach Boost",
        "desc": "Boost Reel/Post to +5,000 Views.",
        "cost": 15000,
        "targetViews": 5000,
        "icon": CupertinoIcons.flame_fill,
        "color": Colors.orangeAccent,
      },
      {
        "id": "boost_viral",
        "name": "Viral Reach Boost",
        "desc": "Boost Reel/Post to +10,000 Views.",
        "cost": 35000,
        "targetViews": 10000,
        "icon": CupertinoIcons.bolt_fill,
        "color": Colors.redAccent,
      },
      {
        "id": "profile_top_3",
        "name": "Profile Top Rank (3 Days)",
        "desc": "Stay at the top of Radar & Search for 3 Days.",
        "cost": 1000,
        "icon": CupertinoIcons.person_alt_circle_fill,
        "color": Colors.green,
      },
      {
        "id": "profile_top_7",
        "name": "Profile Top Rank (7 Days)",
        "desc": "Dominate Radar & Search for a full week.",
        "cost": 2000,
        "icon": CupertinoIcons.star_circle_fill,
        "color": Colors.purpleAccent,
      },
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back, color: textColor),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        centerTitle: false,
        title: Text(
          'MyBanjara Store 🛍️',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            color: textColor,
          ),
        ),
      ),
      body: _isProcessing
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                StreamBuilder<DocumentSnapshot>(
                  stream: currentUid.isNotEmpty
                      ? FirebaseFirestore.instance
                            .collection('users')
                            .doc(currentUid)
                            .snapshots()
                      : null,
                  builder: (context, snapshot) {
                    double coins = 0.0;
                    if (snapshot.hasData &&
                        snapshot.data != null &&
                        snapshot.data!.exists) {
                      final data =
                          snapshot.data!.data() as Map<String, dynamic>?;
                      coins = (data?['coins'] ?? 0.0).toDouble();
                    }
                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blueAccent.withValues(alpha: 0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Wallet Balance",
                                  style: GoogleFonts.inter(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    const Text(
                                      "🪙",
                                      style: TextStyle(fontSize: 24),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          coins.toStringAsFixed(0),
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 28,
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
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.creditcard_fill,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[900] : Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicator: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                    labelColor: textColor,
                    unselectedLabelColor: Colors.grey,
                    labelStyle: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    tabs: const [
                      Tab(text: "🪙 Buy Coins"),
                      Tab(text: "👑 VIP Plans"),
                      Tab(text: "🚀 Power-Ups"),
                    ],
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // 1. BUY COINS
                      GridView.builder(
                        padding: const EdgeInsets.all(16),
                        physics: const BouncingScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 15,
                              mainAxisSpacing: 15,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: coinPackages.length,
                        itemBuilder: (context, index) {
                          var pack = coinPackages[index];
                          Color pColor = pack['color'];

                          return GestureDetector(
                            onTap: () => _initiatePurchase(
                              'coin_pack_${pack['coins']}',
                              'Lifetime',
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1C1C1E)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: pColor.withValues(alpha: 0.3),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: pColor.withValues(alpha: 0.1),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: pColor.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      "${pack['bonus']}",
                                      style: GoogleFonts.inter(
                                        color: pColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    CupertinoIcons.money_dollar_circle_fill,
                                    color: pColor,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    "${pack['coins']}",
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    "Coins",
                                    style: GoogleFonts.inter(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: pColor,
                                      borderRadius: const BorderRadius.only(
                                        bottomLeft: Radius.circular(18),
                                        bottomRight: Radius.circular(18),
                                      ),
                                    ),
                                    child: Text(
                                      "₹${pack['price']}",
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      // 2. VIP PLANS
                      ListView.builder(
                        padding: const EdgeInsets.all(16),
                        physics: const BouncingScrollPhysics(),
                        itemCount: vipPlans.length,
                        itemBuilder: (context, index) {
                          var plan = vipPlans[index];
                          Color pColor1 = plan['color1'];
                          Color pColor2 = plan['color2'];
                          List features = plan['features'];
                          Map<String, String> prices = plan['prices'];

                          return Container(
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [pColor1, pColor2],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: pColor2.withValues(alpha: 0.4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: -20,
                                  top: -20,
                                  child: Icon(
                                    CupertinoIcons.star_circle_fill,
                                    size: 120,
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(20.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        plan['name'],
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 15),
                                      ...List.generate(
                                        features.length,
                                        (i) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 6.0,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                CupertinoIcons
                                                    .check_mark_circled_solid,
                                                color: Colors.white,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  "${features[i]}",
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 15),
                                      const Divider(color: Colors.white54),
                                      const SizedBox(height: 5),
                                      Text(
                                        "Select Duration:",
                                        style: GoogleFonts.inter(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: prices.entries.map((entry) {
                                          return ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              foregroundColor: pColor2,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                              elevation: 0,
                                            ),
                                            onPressed: () => _initiatePurchase(
                                              plan['id'],
                                              entry.key,
                                            ),
                                            child: Text(
                                              "${entry.key} - ₹${entry.value}",
                                              style: GoogleFonts.inter(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      // 3. POWER-UPS (Without Verified Badge)
                      ListView.builder(
                        padding: const EdgeInsets.all(16),
                        physics: const BouncingScrollPhysics(),
                        itemCount: powerUps.length,
                        itemBuilder: (context, index) {
                          var pack = powerUps[index];
                          Color pColor = pack['color'];

                          return Container(
                            margin: const EdgeInsets.only(bottom: 15),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.grey.shade900
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? Colors.grey.shade800
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: pColor.withValues(
                                    alpha: 0.15,
                                  ),
                                  child: Icon(
                                    pack['icon'],
                                    color: pColor,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pack['name'],
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        pack['desc'],
                                        style: TextStyle(
                                          color: Colors.grey.shade500,
                                          fontSize: 12,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber.shade700,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: () => _buyPowerUp(pack),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        "Unlock",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "🪙 ${pack['cost']}",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
