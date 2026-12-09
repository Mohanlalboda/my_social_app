// lib/screens/wallet/transaction_history_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;

  String _selectedTimeFilter = 'All Time';
  String _selectedCategory = 'All';

  final List<String> _timeFilters = [
    'All Time',
    'Today',
    'Yesterday',
    'This Week',
    'This Month',
  ];
  final List<String> _categories = [
    'All',
    'Earned',
    'Purchases',
    'Sent Gifts',
    'Received Gifts',
  ];

  bool _isDateInRange(DateTime date) {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime itemDate = DateTime(date.year, date.month, date.day);

    if (_selectedTimeFilter == 'Today') {
      return itemDate.isAtSameMomentAs(today);
    } else if (_selectedTimeFilter == 'Yesterday') {
      return itemDate.isAtSameMomentAs(today.subtract(const Duration(days: 1)));
    } else if (_selectedTimeFilter == 'This Week') {
      return now.difference(date).inDays <= 7;
    } else if (_selectedTimeFilter == 'This Month') {
      return date.month == now.month && date.year == now.year;
    }
    return true; // All Time
  }

  bool _isCategoryMatch(String? type, bool isCredit, String title) {
    if (_selectedCategory == 'All') return true;

    // పాత ట్రాన్సాక్షన్స్ కి టైప్ ఉండదు కాబట్టి, టైటిల్ బట్టి గెస్ చేస్తాం
    String actualType = type ?? '';
    if (actualType.isEmpty) {
      if (title.contains('Purchased'))
        actualType = 'purchase';
      else if (title.contains('Sent Gift'))
        actualType = 'gift_sent';
      else if (title.contains('Received'))
        actualType = 'gift_received';
      else
        actualType = 'system_reward';
    }

    if (_selectedCategory == 'Earned') return actualType == 'system_reward';
    if (_selectedCategory == 'Purchases') return actualType == 'purchase';
    if (_selectedCategory == 'Sent Gifts') return actualType == 'gift_sent';
    if (_selectedCategory == 'Received Gifts')
      return actualType == 'gift_received';

    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
        title: Text(
          "Transaction History",
          style: GoogleFonts.inter(
            color: isDark ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // 🌟 FILTERS UI
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: isDark ? Colors.black : Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Select Period:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.blueAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButton<String>(
                        value: _selectedTimeFilter,
                        underline: const SizedBox(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down,
                          color: Colors.blueAccent,
                        ),
                        dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                        items: _timeFilters.map((String value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Text(
                              value,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blueAccent,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setState(() => _selectedTimeFilter = val!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 35,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      String cat = _categories[index];
                      bool isSelected = _selectedCategory == cat;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedCategory = cat),
                        child: Container(
                          margin: const EdgeInsets.only(right: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.purpleAccent
                                : (isDark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: Text(
                              cat,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : (isDark ? Colors.white : Colors.black87),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // 🌟 TRANSACTIONS LIST
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUid)
                  .collection('transactions')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting)
                  return const Center(child: CupertinoActivityIndicator());

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState();
                }

                // 🌟 ఫిల్టర్ అప్లై చేస్తున్నాం
                List<DocumentSnapshot> filteredDocs = snapshot.data!.docs.where(
                  (doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    if (data['timestamp'] == null) return false;
                    DateTime dt = (data['timestamp'] as Timestamp).toDate();
                    bool timeMatch = _isDateInRange(dt);
                    bool catMatch = _isCategoryMatch(
                      data['type'],
                      data['isCredit'] ?? true,
                      data['title'] ?? '',
                    );
                    return timeMatch && catMatch;
                  },
                ).toList();

                if (filteredDocs.isEmpty) return _buildEmptyState();

                // 🌟 SUMMARY CALCULATION
                double totalIn = 0;
                double totalOut = 0;
                for (var doc in filteredDocs) {
                  var d = doc.data() as Map<String, dynamic>;
                  if (d['isCredit'] == true)
                    totalIn += (d['amount'] ?? 0.0);
                  else
                    totalOut += (d['amount'] ?? 0.0);
                }

                return Column(
                  children: [
                    // Summary Box
                    Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.grey.shade900 : Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text(
                                "Total Received ⬇️",
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                "+${totalIn.toStringAsFixed(1)} 🪙",
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: Colors.grey.shade300,
                          ),
                          Column(
                            children: [
                              const Text(
                                "Total Spent ⬆️",
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                "-${totalOut.toStringAsFixed(1)} 🪙",
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filteredDocs.length,
                        itemBuilder: (context, index) {
                          var tData =
                              filteredDocs[index].data()
                                  as Map<String, dynamic>;
                          String title = tData['title'] ?? 'Unknown';
                          double amount = (tData['amount'] ?? 0.0).toDouble();
                          bool isCredit = tData['isCredit'] ?? true;
                          String? otherUser = tData['otherUser'];

                          DateTime dt = (tData['timestamp'] as Timestamp)
                              .toDate();
                          String timeString = DateFormat(
                            'dd MMM yyyy, hh:mm a',
                          ).format(dt);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.grey.shade900
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? Colors.grey.shade800
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isCredit
                                        ? Colors.green.withAlpha(20)
                                        : Colors.red.withAlpha(20),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCredit
                                        ? CupertinoIcons
                                              .arrow_down_left_circle_fill
                                        : CupertinoIcons
                                              .arrow_up_right_circle_fill,
                                    color: isCredit
                                        ? Colors.green
                                        : Colors.redAccent,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                        ),
                                      ),
                                      if (otherUser != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          isCredit
                                              ? "From: $otherUser"
                                              : "To: $otherUser",
                                          style: TextStyle(
                                            color: isCredit
                                                ? Colors.green.shade400
                                                : Colors.orangeAccent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 4),
                                      Text(
                                        timeString,
                                        style: TextStyle(
                                          color: Colors.grey.shade500,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  "${isCredit ? '+' : '-'}${amount.toStringAsFixed(1)}",
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: isCredit
                                        ? Colors.green
                                        : Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            CupertinoIcons.doc_text_search,
            size: 60,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 15),
          Text(
            "No transactions found!",
            style: GoogleFonts.inter(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 5),
          const Text(
            "Try changing the filters above.",
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
