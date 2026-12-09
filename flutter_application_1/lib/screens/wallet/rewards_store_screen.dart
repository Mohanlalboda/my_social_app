// lib/screens/wallet/rewards_store_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../services/coin_economy_service.dart';
import '../../../services/fcm_sender_service.dart'; // 🌟 NEW: FCM Notification Service

class RewardsStoreScreen extends StatefulWidget {
  final double currentCoins;
  const RewardsStoreScreen({super.key, required this.currentCoins});

  @override
  State<RewardsStoreScreen> createState() => _RewardsStoreScreenState();
}

class _RewardsStoreScreenState extends State<RewardsStoreScreen> {
  late double _myCoins;
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _myCoins = widget.currentCoins;
  }

  void _showComingSoonPurchaseDialog(String packName, String priceOrCost) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 25),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.cart_fill,
                  color: Colors.amber,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "Coming Soon! 🚀",
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Direct purchasing of '$packName' ($priceOrCost) is currently under upgradation.",
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: Colors.grey.shade500,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Got it! 👍',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _buyPremiumPackage(Map<String, dynamic> package) async {
    int cost = package['cost'];
    String packName = package['name'];

    setState(() => _isProcessing = true);

    var userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    bool isAdmin = userDoc.data()?['isAdmin'] == true;

    if (!isAdmin && _myCoins < cost) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Insufficient Coins! 🪙 You need $cost coins."),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    bool success = await CoinEconomyService.deductCoinsForPurchase(
      packName,
      cost.toDouble(),
    );

    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (success) {
      if (!isAdmin) {
        setState(() => _myCoins -= cost);
      }

      FcmSenderService.sendNotification(
        receiverId: currentUid,
        title: "Package Unlocked! 🚀",
        body: "You have successfully activated $packName.",
      );

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            isAdmin ? "🚀 Unlocked Free (Admin)!" : "🚀 Pack Activated!",
          ),
          content: Text(
            "You have successfully unlocked $packName. Check Transaction History!",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Awesome!"),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Purchase Failed! Try again."),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        Navigator.pop(context, _myCoins);
      },
      child: Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
        appBar: AppBar(
          backgroundColor: isDark ? Colors.black : Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: Icon(CupertinoIcons.back, color: textColor),
            onPressed: () => Navigator.pop(context, _myCoins),
          ),
          title: Text(
            "Banjara Store 🛒",
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('admin_settings')
              .doc('store_config')
              .snapshots(),
          builder: (context, snapshot) {
            Map<String, dynamic> config = {};
            if (snapshot.hasData && snapshot.data!.exists) {
              config = snapshot.data!.data() as Map<String, dynamic>;
            }

            int c10 = config['coin_10_price'] ?? 10;
            int c50 = config['coin_50_price'] ?? 45;
            int c100 = config['coin_100_price'] ?? 80;
            int c500 = config['coin_500_price'] ?? 350;
            int pBoost = config['premium_boost_cost'] ?? 5000;

            int pVerify = config['premium_verified_cost'] ?? 25000;

            final List<Map<String, dynamic>> coinPackages = [
              {"coins": 10, "price": "₹$c10", "bonus": "Standard Pack"},
              {"coins": 50, "price": "₹$c50", "bonus": "Save 10% 🔥"},
              {"coins": 100, "price": "₹$c100", "bonus": "Best Value ⭐"},
              {"coins": 500, "price": "₹$c500", "bonus": "Super Saver 👑"},
            ];

            final List<Map<String, dynamic>> premiumPackages = [
              {
                "id": "profile_boost",
                "name": "Profile Boost Pack",
                "desc":
                    "Show your posts & profile to everyone in the village on top!",
                "cost": pBoost,
                "icon": CupertinoIcons.rocket_fill,
                "color": Colors.orangeAccent,
              },

              {
                "id": "verified_badge",
                "name": "Verified Blue Tick",
                "desc":
                    "Get a verified blue badge next to your username instantly.",
                "cost": pVerify,
                "icon": Icons.verified,
                "color": Colors.blueAccent,
              },
            ];

            return _isProcessing
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1F1C2C), Color(0xFF928DAB)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    "Your Wallet Balance",
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Text(
                                        "🪙 ",
                                        style: TextStyle(fontSize: 24),
                                      ),
                                      // 🌟 THE FIX: Overflow రాకుండా Flexible + FittedBox వాడాము
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _myCoins.toStringAsFixed(1),
                                            style: GoogleFonts.poppins(
                                              color: Colors.white,
                                              fontSize: 32,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Icon(
                                CupertinoIcons.money_rubl_circle,
                                color: Colors.amber,
                                size: 50,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 25),

                        Text(
                          "Buy Coins Packs 🪙",
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.1,
                              ),
                          itemCount: coinPackages.length,
                          itemBuilder: (context, index) {
                            var pack = coinPackages[index];
                            return Container(
                              padding: const EdgeInsets.all(12),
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
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Text(
                                            "🪙 ",
                                            style: TextStyle(fontSize: 16),
                                          ),
                                          Text(
                                            "${pack['coins']}",
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 18,
                                              color: textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.orange.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            pack['bonus'],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.orange,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 38,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blueAccent,
                                        elevation: 0,
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _showComingSoonPurchaseDialog(
                                            pack['bonus'],
                                            pack['price'],
                                          ),
                                      child: Text(
                                        "Buy for ${pack['price']}",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 35),

                        Text(
                          "Unlock Premium Packages 🚀",
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: premiumPackages.length,
                          itemBuilder: (context, index) {
                            var pack = premiumPackages[index];
                            Color packColor = pack['color'];

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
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
                                    radius: 22,
                                    backgroundColor: packColor.withValues(
                                      alpha: 0.15,
                                    ),
                                    child: Icon(
                                      pack['icon'],
                                      color: packColor,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          pack['name'],
                                          style: GoogleFonts.inter(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                            color: textColor,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          pack['desc'],
                                          style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.amber.shade700,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                    ),
                                    onPressed: () => _buyPremiumPackage(pack),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          "Unlock",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          "🪙 ${pack['cost']}",
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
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
                        const SizedBox(height: 20),
                      ],
                    ),
                  );
          },
        ),
      ),
    );
  }
}
