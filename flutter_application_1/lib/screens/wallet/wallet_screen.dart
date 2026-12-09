// lib/screens/wallet/wallet_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'rewards_screen.dart';
import '../store/premium_store_screen.dart';
import '../profile/edit_profile_screen.dart';
import 'creator_dashboard_screen.dart';
import 'transaction_history_screen.dart';
import 'withdrawal_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen>
    with SingleTickerProviderStateMixin {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  double _currentCoins = 0.0;
  bool _isDocVerified = false;
  Map<String, dynamic>? _userData;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _fetchBalance();
  }

  void _fetchBalance() {
    FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .snapshots()
        .listen((doc) {
          if (doc.exists && mounted) {
            setState(() {
              _userData = doc.data();
              _currentCoins = (_userData?['coins'] ?? 0.0).toDouble();
              _isDocVerified = _userData?['isDocVerified'] == true;
            });
          }
        });
  }

  void _showWithdrawalPolicy() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    bool isAdmin = _userData?['isAdmin'] == true;

    // 1. Minimum 1000 Coins (₹10) check
    bool isMinBalanceMet = _currentCoins >= 1000;

    // 2. Phone & Email Verification check
    bool isPhoneVerified =
        _userData?['phone'] != null &&
        _userData!['phone'].toString().trim().isNotEmpty;
    bool isEmailVerified =
        FirebaseAuth.instance.currentUser?.emailVerified == true ||
        (_userData?['email'] != null &&
            _userData!['email'].toString().trim().isNotEmpty);
    bool isContactVerified = isPhoneVerified && isEmailVerified;

    // 3. Account 30 Days Age Check
    bool is30DaysOld = false;
    if (_userData?['createdAt'] != null) {
      DateTime createdAt = (_userData!['createdAt'] as Timestamp).toDate();
      is30DaysOld = DateTime.now().difference(createdAt).inDays >= 30;
    } else if (_userData?['timestamp'] != null) {
      DateTime timestamp = (_userData!['timestamp'] as Timestamp).toDate();
      is30DaysOld = DateTime.now().difference(timestamp).inDays >= 30;
    }

    bool canWithdraw =
        isAdmin || (isMinBalanceMet && isContactVerified && is30DaysOld);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey[900] : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.blueAccent,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  "Withdrawal Eligibility Check",
                  style: GoogleFonts.inter(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              "To withdraw your earnings, all the following criteria must be fulfilled:",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
            ),
            const SizedBox(height: 20),

            _policyCheckItem(
              "Minimum 1,000 Coins (₹10) Balance",
              isAdmin || isMinBalanceMet,
              isAdmin
                  ? "Admin Bypass 🛡️"
                  : "${_currentCoins.toInt()} / 1000 Coins",
            ),
            _policyCheckItem(
              "Phone Number & Gmail Verified",
              isAdmin || isContactVerified,
              isAdmin
                  ? "Admin Bypass 🛡️"
                  : (isContactVerified
                        ? "Verified ✅"
                        : "Phone/Gmail Pending ❌"),
            ),
            _policyCheckItem(
              "Account Age 30+ Days Completed",
              isAdmin || is30DaysOld,
              isAdmin
                  ? "Admin Bypass 🛡️"
                  : (is30DaysOld
                        ? "30 Days Completed ✅"
                        : "Account is New (< 30 Days)"),
            ),

            const SizedBox(height: 25),

            if (!isContactVerified && !isAdmin)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                child: ElevatedButton.icon(
                  icon: const Icon(
                    Icons.verified_user_rounded,
                    color: Colors.white,
                  ),
                  label: const Text(
                    "Verify Phone & Profile",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (_userData != null)
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              EditProfileScreen(userData: _userData!),
                        ),
                      );
                  },
                ),
              ),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: canWithdraw ? Colors.green : Colors.grey,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: canWithdraw
                    ? () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => WithdrawalScreen(
                              currentCoins: _currentCoins,
                              isDocVerified: _isDocVerified,
                            ),
                          ),
                        );
                      }
                    : null,
                child: Text(
                  canWithdraw ? "Proceed to Withdraw 💸" : "Criteria Not Met",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _policyCheckItem(String title, bool isCompleted, String statusText) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Icon(
            isCompleted ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: isCompleted ? Colors.green : Colors.redAccent,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  statusText,
                  style: TextStyle(
                    color: isCompleted ? Colors.green : Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "My Wallet",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 35,
                    horizontal: 25,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [
                              Colors.amber.shade900.withAlpha(150),
                              Colors.black87,
                            ]
                          : [Colors.amber.shade400, Colors.orange.shade300],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withAlpha(50),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber.withAlpha(70),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        "Total Balance",
                        style: GoogleFonts.inter(
                          color: isDark ? Colors.white70 : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ScaleTransition(
                            scale: _scaleAnimation,
                            child: const Text(
                              "🪙",
                              style: TextStyle(fontSize: 45),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // 🌟 THE FIX: కాయిన్స్ నెంబర్ పెరిగినా ఎర్రర్ రాకుండా Flexible + FittedBox వాడాము
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _currentCoins.toStringAsFixed(1),
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 55,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(50),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          "≈ ₹${(_currentCoins / 100).toStringAsFixed(2)} INR",
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 35),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionButton(
                  context: context,
                  icon: CupertinoIcons.gift_fill,
                  label: "Earn Coins",
                  color: Colors.purpleAccent,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RewardsScreen()),
                  ),
                ),
                _buildActionButton(
                  context: context,
                  icon: CupertinoIcons.money_dollar_circle_fill,
                  label: "Withdraw",
                  color: Colors.green,
                  onTap: _showWithdrawalPolicy,
                ),
                _buildActionButton(
                  context: context,
                  icon: CupertinoIcons.cart_fill,
                  label: "Store",
                  color: Colors.orangeAccent,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PremiumStoreScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            Text(
              "Insights & History",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _buildMenuCard(
                    context: context,
                    title: "Creator Studio",
                    subtitle: "Analytics & Levels",
                    icon: CupertinoIcons.chart_bar_alt_fill,
                    color: Colors.blueAccent,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CreatorDashboardScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: _buildMenuCard(
                    context: context,
                    title: "Transactions",
                    subtitle: "Real-time logs",
                    icon: CupertinoIcons.clock_fill,
                    color: Colors.pinkAccent,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TransactionHistoryScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withAlpha(50),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey.shade900 : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withAlpha(30), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withAlpha(20),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 15),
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
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
