// lib/screens/wallet/festival_events_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/coin_economy_service.dart';

class FestivalEventsScreen extends StatefulWidget {
  const FestivalEventsScreen({super.key});

  @override
  State<FestivalEventsScreen> createState() => _FestivalEventsScreenState();
}

class _FestivalEventsScreenState extends State<FestivalEventsScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  List<dynamic> _claimedEvents = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchClaimedEvents();
  }

  void _fetchClaimedEvents() async {
    var doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    if (!mounted) return;

    if (doc.exists && doc.data()!.containsKey('claimedFestivals')) {
      setState(() => _claimedEvents = doc.data()!['claimedFestivals'] ?? []);
    }
    setState(() => _isLoading = false);
  }

  void _claimFestivalBonus(String eventId, String title, double coins) async {
    setState(() => _isLoading = true);

    bool success = await CoinEconomyService.safeAddCoins(
      context,
      coins,
      "Festival Event: $title",
    );

    if (!mounted) return;

    if (success) {
      await FirebaseFirestore.instance.collection('users').doc(currentUid).set({
        'claimedFestivals': FieldValue.arrayUnion([eventId]),
      }, SetOptions(merge: true));

      if (mounted) {
        setState(() {
          _claimedEvents.add(eventId);
          _isLoading = false;
        });

        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text("🎉 Happy Festival!"),
            content: Text(
              "You successfully claimed $coins Coins for $title! 🪙",
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Awesome!"),
              ),
            ],
          ),
        );
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final List<Map<String, dynamic>> activeEvents = [
      {
        "id": "sevalal_jayanti_2026",
        "title": "Sant Sevalal Maharaj Jayanti 🚩",
        "desc":
            "Celebrate the great guru's jayanti with the Banjara community. Claim your special blessing coins!",
        "coins": 25.0,
        "color": Colors.orange,
        "icon": Icons.temple_hindu_rounded,
      },
      {
        "id": "teej_festival_2026",
        "title": "Teej Festival Special 🌾",
        "desc":
            "Join the beautiful 9-day celebration of Teej. Claim your festival bonus today!",
        "coins": 15.0,
        "color": Colors.green,
        "icon": Icons.nature_people_rounded,
      },
    ];

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          "Festival Events 🎪",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: activeEvents.length,
              itemBuilder: (context, index) {
                var event = activeEvents[index];
                bool isClaimed = _claimedEvents.contains(event['id']);
                Color eColor = event['color'];

                return Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade900 : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: eColor.withAlpha(30),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                    border: Border.all(color: eColor.withAlpha(50), width: 2),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: eColor.withAlpha(20),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(18),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(event['icon'], size: 40, color: eColor),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    event['title'],
                                    style: GoogleFonts.inter(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: eColor,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      "Reward: ${event['coins']} 🪙",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Text(
                              event['desc'],
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 45,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isClaimed
                                      ? Colors.grey
                                      : eColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: isClaimed
                                    ? null
                                    : () => _claimFestivalBonus(
                                        event['id'],
                                        event['title'],
                                        event['coins'],
                                      ),
                                child: Text(
                                  isClaimed ? "Claimed ✅" : "Claim Bonus 🎁",
                                  style: const TextStyle(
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
                    ],
                  ),
                );
              },
            ),
    );
  }
}
