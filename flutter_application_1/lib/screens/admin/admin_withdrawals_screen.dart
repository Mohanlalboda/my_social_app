// lib/screens/admin/admin_withdrawals_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

class WithdrawalsManagerScreen extends StatefulWidget {
  const WithdrawalsManagerScreen({super.key});
  @override
  State<WithdrawalsManagerScreen> createState() =>
      _WithdrawalsManagerScreenState();
}

class _WithdrawalsManagerScreenState extends State<WithdrawalsManagerScreen> {
  Future<void> _updateWithdrawalStatus(
    String docId,
    String status,
    String uid,
    double refundCoins,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('withdrawals')
          .doc(docId)
          .update({
            'status': status,
            'updatedAt': FieldValue.serverTimestamp(),
          });

      if (status == 'Rejected') {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'coins': FieldValue.increment(refundCoins),
        });
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('transactions')
            .add({
              'title': 'Withdrawal Rejected (Refunded)',
              'amount': refundCoins,
              'isCredit': true,
              'type': 'refund',
              'timestamp': FieldValue.serverTimestamp(),
            });
      } else if (status == 'Completed') {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'isDocVerified': true,
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Request marked as $status!"),
          backgroundColor: status == 'Completed'
              ? Colors.green
              : Colors.redAccent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to update status!"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showWithdrawalDetails(Map<String, dynamic> data, String docId) {
    String status = data['status'] ?? 'Pending';
    double netInr = (data['netInr'] ?? 0.0).toDouble();
    double grossInr = (data['grossInr'] ?? 0.0).toDouble();
    double tds = (data['tdsDeducted'] ?? 0.0).toDouble();
    double coins = (data['coinsWithdrawn'] ?? 0.0).toDouble();
    String uid = data['uid'] ?? '';
    bool isDocVerifiedUser = data['isDocVerifiedUser'] ?? false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          top: 20,
          left: 20,
          right: 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                "Payout Details 💸",
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Divider(height: 30),

              _detailRow("UPI ID:", data['upiId'] ?? 'N/A', Colors.blueAccent),

              if (isDocVerifiedUser) ...[
                _detailRow("PAN Number:", "Verified User ✅", Colors.green),
                _detailRow("Aadhaar Number:", "Verified User ✅", Colors.green),
              ] else ...[
                _detailRow(
                  "PAN Number:",
                  data['panNumber'] ?? 'N/A',
                  Colors.orange,
                ),
                _detailRow(
                  "Aadhaar Number:",
                  data['aadhaarNumber'] ?? 'N/A',
                  Colors.teal,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (data['panImageUrl'] != null)
                      Expanded(
                        child: CachedNetworkImage(
                          imageUrl: data['panImageUrl'],
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(width: 10),
                    if (data['aadhaarImageUrl'] != null)
                      Expanded(
                        child: CachedNetworkImage(
                          imageUrl: data['aadhaarImageUrl'],
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: 15),
              _detailRow(
                "Coins Deducted:",
                "${coins.toInt()} 🪙",
                Colors.grey.shade800,
              ),
              _detailRow("Gross INR:", "₹$grossInr", Colors.grey.shade800),
              _detailRow("TDS Deducted:", "₹$tds", Colors.redAccent),
              const Divider(height: 30),
              _detailRow(
                "Payable Amount:",
                "₹$netInr",
                Colors.green,
                isBold: true,
              ),
              const SizedBox(height: 30),

              if (status == 'Pending')
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _updateWithdrawalStatus(
                            docId,
                            'Rejected',
                            uid,
                            coins,
                          );
                        },
                        child: const Text(
                          "Reject & Refund",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _updateWithdrawalStatus(
                            docId,
                            'Completed',
                            uid,
                            coins,
                          );
                        },
                        child: const Text(
                          "Mark Paid ✅",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                Center(
                  child: Text(
                    "Status: $status",
                    style: TextStyle(
                      color: status == 'Completed' ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(
    String title,
    String value,
    Color valColor, {
    bool isBold = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              color: valColor,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("Withdrawals"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('withdrawals')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
            return const Center(child: Text("No Withdrawal Requests"));

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              var data = doc.data() as Map<String, dynamic>;
              String status = data['status'] ?? 'Pending';
              double netInr = (data['netInr'] ?? 0.0).toDouble();
              Color statusColor = status == 'Pending'
                  ? Colors.orange
                  : (status == 'Completed' ? Colors.green : Colors.red);
              DateTime dt =
                  (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
              String timeStr = DateFormat('dd MMM yyyy, hh:mm a').format(dt);

              return Card(
                color: isDark ? Colors.grey.shade900 : Colors.white,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: statusColor.withAlpha(30),
                    child: Icon(
                      status == 'Pending'
                          ? CupertinoIcons.clock
                          : (status == 'Completed' ? Icons.check : Icons.close),
                      color: statusColor,
                    ),
                  ),
                  title: Text(
                    "Pay: ₹$netInr",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Text(
                    "UPI: ${data['upiId']}\n$timeStr",
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: statusColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _showWithdrawalDetails(data, doc.id),
                    child: Text(
                      status,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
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
