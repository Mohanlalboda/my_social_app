// lib/screens/wallet/user_surveys_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/coin_economy_service.dart';
import 'rewards_store_screen.dart';

class UserSurveysScreen extends StatefulWidget {
  const UserSurveysScreen({super.key});

  @override
  State<UserSurveysScreen> createState() => _UserSurveysScreenState();
}

class _UserSurveysScreenState extends State<UserSurveysScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  void _submitVote(
    String surveyId,
    String selectedOption,
    double reward,
  ) async {
    bool success = true;
    if (reward > 0) {
      success = await CoinEconomyService.safeAddCoins(
        context,
        reward,
        "Survey Completed",
      );
    }

    if (success && mounted) {
      await FirebaseFirestore.instance
          .collection('surveys')
          .doc(surveyId)
          .update({
            'votedUsers': FieldValue.arrayUnion([currentUid]),
            'results.$selectedOption': FieldValue.increment(1),
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reward > 0
                  ? "Vote Submitted! You earned $reward Coins 🪙"
                  : "Vote Submitted Successfully! ✅",
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  void _showCreateContestSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    TextEditingController qCtrl = TextEditingController();
    TextEditingController opt1Ctrl = TextEditingController();
    TextEditingController opt2Ctrl = TextEditingController();
    TextEditingController rewardCtrl = TextEditingController(text: "0");

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          top: 20,
          left: 20,
          right: 20,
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
            Text(
              "Create Your Contest 📊",
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: qCtrl,
              decoration: const InputDecoration(
                labelText: "Question / Topic",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: opt1Ctrl,
                    decoration: const InputDecoration(
                      labelText: "Option 1",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: opt2Ctrl,
                    decoration: const InputDecoration(
                      labelText: "Option 2",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: rewardCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "Reward Coins (0 for No Coins)",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.monetization_on, color: Colors.amber),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  if (qCtrl.text.isEmpty ||
                      opt1Ctrl.text.isEmpty ||
                      opt2Ctrl.text.isEmpty)
                    return;
                  double setReward = double.tryParse(rewardCtrl.text) ?? 0.0;
                  await FirebaseFirestore.instance.collection('surveys').add({
                    'question': qCtrl.text.trim(),
                    'options': [opt1Ctrl.text.trim(), opt2Ctrl.text.trim()],
                    'reward': setReward,
                    'isActive': true,
                    'createdBy': currentUid,
                    'createdAt': FieldValue.serverTimestamp(),
                    'votedUsers': [],
                    'results': {
                      opt1Ctrl.text.trim(): 0,
                      opt2Ctrl.text.trim(): 0,
                    },
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Contest Live Now! 🚀"),
                        backgroundColor: Colors.green,
                      ),
                    );
                },
                child: const Text(
                  "Publish Contest",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUid)
          .snapshots(),
      builder: (context, userSnap) {
        if (!userSnap.hasData)
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );

        var userData = userSnap.data!.data() as Map<String, dynamic>? ?? {};

        // 🌟 NEW: Admin అయితే ఆటోమేటిక్ గా ప్రీమియం ఫీచర్స్ అన్నీ వస్తాయి
        bool isAdmin = userData['isAdmin'] == true;
        bool isPremium =
            isAdmin ||
            userData['isPremium'] == true ||
            (userData['active_packages'] != null &&
                (userData['active_packages'] as List).isNotEmpty);

        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            iconTheme: IconThemeData(color: textColor),
            title: Text(
              "Opinion Polls 📊",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ),
          body: !isPremium
              ? _buildLockScreen(isDark, textColor)
              : _buildPremiumSurveysView(isDark),
          floatingActionButton: isPremium
              ? FloatingActionButton.extended(
                  onPressed: _showCreateContestSheet,
                  backgroundColor: Colors.purpleAccent,
                  icon: const Icon(
                    Icons.add_chart_rounded,
                    color: Colors.white,
                  ),
                  label: const Text(
                    "Create Contest",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildLockScreen(bool isDark, Color textColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: Colors.amber.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.lock_shield_fill,
                size: 80,
                color: Colors.amber,
              ),
            ),
            const SizedBox(height: 25),
            Text(
              "Premium Feature Only! 👑",
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "Subscribe to unlock exclusive community polls, earn big coins, and create your own contests!",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(CupertinoIcons.star_fill, color: Colors.white),
                label: const Text(
                  "Get Subscription Now",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RewardsStoreScreen(currentCoins: 0),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumSurveysView(bool isDark) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('surveys')
          .where('isActive', isEqualTo: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        var surveys = snapshot.data!.docs;
        if (surveys.isEmpty)
          return const Center(
            child: Text(
              "No active contests right now. Create one!",
              style: TextStyle(color: Colors.grey),
            ),
          );

        return ListView.builder(
          padding: const EdgeInsets.all(16).copyWith(bottom: 100),
          itemCount: surveys.length,
          itemBuilder: (context, index) {
            var sData = surveys[index].data() as Map<String, dynamic>;
            String surveyId = surveys[index].id;
            List<dynamic> votedUsers = sData['votedUsers'] ?? [];
            bool hasVoted = votedUsers.contains(currentUid);
            String question = sData['question'] ?? 'No Question';
            List<dynamic> options = sData['options'] ?? [];
            double reward = (sData['reward'] ?? 0).toDouble();

            return Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blueAccent.withAlpha(50)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: reward > 0
                              ? Colors.amber.withAlpha(40)
                              : Colors.blue.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          reward > 0 ? "Reward: $reward 🪙" : "Community Poll",
                          style: TextStyle(
                            color: reward > 0 ? Colors.orange : Colors.blue,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (hasVoted)
                        const Text(
                          "Completed ✅",
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    question,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ...options.map((option) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hasVoted
                                ? Colors.grey.shade300
                                : Colors.blueAccent.withAlpha(20),
                            foregroundColor: hasVoted
                                ? Colors.grey
                                : Colors.blueAccent,
                            elevation: 0,
                            alignment: Alignment.centerLeft,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: hasVoted
                              ? null
                              : () => _submitVote(
                                  surveyId,
                                  option.toString(),
                                  reward,
                                ),
                          child: Text(
                            option.toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
