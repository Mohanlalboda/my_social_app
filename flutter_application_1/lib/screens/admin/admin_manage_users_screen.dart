// lib/screens/admin/admin_manage_users_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/fcm_sender_service.dart';

class UsersManagerScreen extends StatefulWidget {
  const UsersManagerScreen({super.key});

  @override
  State<UsersManagerScreen> createState() => _UsersManagerScreenState();
}

class _UsersManagerScreenState extends State<UsersManagerScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // 🌟 అడ్మిన్ యాక్షన్స్ (Bottom Sheet)
  void _showAdminActionSheet(String targetUid, Map<String, dynamic> userData) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String username = userData['username'] ?? userData['name'] ?? 'User';
    String phone =
        userData['phone'] ?? userData['phoneNumber'] ?? 'Not provided';
    double coins = (userData['coins'] ?? 0.0).toDouble();
    bool isBanned = userData['isBanned'] == true;
    bool isVerified = userData['isVerified'] == true;
    bool isWalletFrozen = userData['isWalletFrozen'] == true;
    String vipPlan = userData['vipPlan'] ?? 'none';
    bool isBoosted = false;

    if (userData['profileBoostEndsAt'] != null) {
      DateTime endsAt = (userData['profileBoostEndsAt'] as Timestamp).toDate();
      isBoosted = endsAt.isAfter(DateTime.now());
    }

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
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 👤 యూజర్ ఇన్ఫో
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundImage: CachedNetworkImageProvider(
                      userData['profilePic']?.isNotEmpty == true
                          ? userData['profilePic']
                          : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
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
                                username,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isVerified)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.verified,
                                  color: Colors.blueAccent,
                                  size: 18,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          "📱 $phone | 🪙 ${coins.toStringAsFixed(1)}",
                          style: const TextStyle(
                            color: Colors.blueAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          "UID: $targetUid",
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 🌟 Active Status Badges
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (vipPlan != 'none')
                    Chip(
                      label: Text(
                        "VIP: ${vipPlan.toUpperCase()}",
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: Colors.purple,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (isBoosted)
                    const Chip(
                      label: Text(
                        "🔥 BOOSTED",
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: Colors.orange,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),

              const Divider(height: 30),
              Text(
                "Admin Controls ⚙️",
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),

              // 🛠️ అడ్మిన్ పవర్స్
              ListTile(
                leading: const Icon(
                  Icons.workspace_premium,
                  color: Colors.purpleAccent,
                ),
                title: const Text(
                  "Assign VIP Plan",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text("Current: ${vipPlan.toUpperCase()}"),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAssignVIPDialog(targetUid, vipPlan);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.rocket_launch,
                  color: Colors.deepOrange,
                ),
                title: const Text(
                  "Grant Power-Ups",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text("Boost Profile, Matrimony etc."),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.pop(ctx);
                  _showGrantPowerUpDialog(targetUid);
                },
              ),
              ListTile(
                leading: const Icon(Icons.monetization_on, color: Colors.amber),
                title: const Text(
                  "Add / Deduct Coins",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCoinManagerDialog(targetUid, username);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                ),
                title: const Text(
                  "Send Warning Alert",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.pop(ctx);
                  _showWarningDialog(targetUid);
                },
              ),
              ListTile(
                leading: Icon(
                  isVerified ? Icons.verified : Icons.verified_outlined,
                  color: Colors.blueAccent,
                ),
                title: Text(
                  isVerified ? "Remove Blue Tick" : "Give Blue Tick (Verify)",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () async {
                  final navigator = Navigator.of(ctx);
                  final messenger = ScaffoldMessenger.of(context);
                  navigator.pop();

                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(targetUid)
                      .update({'isVerified': !isVerified});
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isVerified
                            ? "Verification Removed!"
                            : "User Verified! ✅",
                      ),
                      backgroundColor: isVerified
                          ? Colors.orange
                          : Colors.green,
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  isWalletFrozen ? Icons.ac_unit : Icons.ac_unit_outlined,
                  color: Colors.blueGrey,
                ),
                title: Text(
                  isWalletFrozen ? "Unfreeze Wallet" : "Freeze Wallet",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () async {
                  final navigator = Navigator.of(ctx);
                  final messenger = ScaffoldMessenger.of(context);
                  navigator.pop();

                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(targetUid)
                      .update({'isWalletFrozen': !isWalletFrozen});
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isWalletFrozen
                            ? "Wallet Unfrozen! 🟢"
                            : "Wallet Frozen! ❄️",
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  isBanned ? Icons.lock_open : Icons.block,
                  color: isBanned ? Colors.green : Colors.redAccent,
                ),
                title: Text(
                  isBanned ? "Unban User Account" : "Ban User Account",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isBanned ? Colors.green : Colors.redAccent,
                  ),
                ),
                onTap: () async {
                  final navigator = Navigator.of(ctx);
                  final messenger = ScaffoldMessenger.of(context);
                  navigator.pop();

                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(targetUid)
                      .update({'isBanned': !isBanned});
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isBanned ? "User Unbanned! 🟢" : "User Banned! 🛑",
                      ),
                      backgroundColor: isBanned ? Colors.green : Colors.red,
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  void _showAssignVIPDialog(String targetUid, String currentPlan) {
    String selectedPlan = currentPlan.isNotEmpty ? currentPlan : 'none';
    List<String> plans = ['none', 'bronze', 'silver', 'gold', 'platinum'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            title: const Text("Assign VIP Plan 👑"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: plans.map((plan) {
                return RadioListTile<String>(
                  title: Text(
                    plan.toUpperCase(),
                    style: TextStyle(
                      fontWeight: plan == selectedPlan
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  value: plan,
                  groupValue: selectedPlan,
                  activeColor: Colors.purple,
                  onChanged: (val) {
                    setModalState(() => selectedPlan = val!);
                  },
                );
              }).toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                onPressed: () async {
                  final navigator = Navigator.of(ctx);
                  final messenger = ScaffoldMessenger.of(context);
                  navigator.pop();

                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(targetUid)
                      .update({'vipPlan': selectedPlan});
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        "VIP Plan updated to ${selectedPlan.toUpperCase()}! 👑",
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text(
                  "Save Plan",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showGrantPowerUpDialog(String targetUid) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Grant Power-Up 🚀"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.rocket_launch, color: Colors.orange),
              title: const Text("Profile Boost (24 Hrs)"),
              onTap: () async {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                navigator.pop();

                DateTime endsAt = DateTime.now().add(const Duration(hours: 24));
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(targetUid)
                    .update({
                      'isProfileBoosted': true,
                      'profileBoostEndsAt': endsAt,
                    });
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text("Profile Boosted for 24 Hrs! 🔥"),
                    backgroundColor: Colors.orange,
                  ),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.favorite, color: Colors.pink),
              title: const Text("Matrimony Premium"),
              onTap: () async {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                navigator.pop();

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(targetUid)
                    .update({'hasMatrimonyPremium': true});
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text("Matrimony Premium Granted! 💖"),
                    backgroundColor: Colors.pink,
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  void _showCoinManagerDialog(String targetUid, String username) {
    TextEditingController coinController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Manage Coins - $username"),
        content: TextField(
          controller: coinController,
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: "Amount (Use '-' to deduct)",
            hintText: "e.g. 500 or -100",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
            onPressed: () async {
              double amount =
                  double.tryParse(coinController.text.trim()) ?? 0.0;
              if (amount != 0) {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                navigator.pop();

                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(targetUid)
                    .update({'coins': FieldValue.increment(amount)});
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(targetUid)
                    .collection('transactions')
                    .add({
                      'title': amount > 0
                          ? 'Bonus from Admin 🎁'
                          : 'Admin Deduction 🛑',
                      'amount': amount.abs(),
                      'isCredit': amount > 0,
                      'type': 'admin_action',
                      'timestamp': FieldValue.serverTimestamp(),
                    });
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text("Coins Updated! ✅"),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text(
              "Update Coins",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showWarningDialog(String targetUid) {
    TextEditingController msgController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Send Warning 🚨"),
        content: TextField(
          controller: msgController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: "Enter warning message...",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              if (msgController.text.trim().isNotEmpty) {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                navigator.pop();

                await FcmSenderService.sendNotification(
                  receiverId: targetUid,
                  title: "⚠️ Admin Warning",
                  body: msgController.text.trim(),
                );
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(targetUid)
                    .update({'pendingWarning': msgController.text.trim()});

                messenger.showSnackBar(
                  const SnackBar(
                    content: Text("Warning Sent Successfully! ⚠️"),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text("Send", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          "Manage Users 👥",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // 🔍 SEARCH BAR
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: CupertinoSearchTextField(
              controller: _searchController,
              backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
              placeholder: "Search by Name, Phone, Email or UID...",
              placeholderStyle: const TextStyle(color: Colors.grey),
              style: TextStyle(color: textColor),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.trim().toLowerCase();
                });
              },
            ),
          ),

          // 📜 USERS LIST WITH ROBUST MULTI-FIELD SEARCH LOGIC
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CupertinoActivityIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text("No users found in database."),
                  );
                }

                // 🌟 అడ్వాన్స్‌డ్ ఫిల్టరింగ్ లాజిక్ (వివిధ రకాల ఫీల్డ్ నేమ్స్‌ని కవర్ చేస్తుంది)
                var users = snapshot.data!.docs.where((doc) {
                  if (_searchQuery.isEmpty) return true;

                  var data = doc.data() as Map<String, dynamic>;
                  String uid = doc.id.toLowerCase();

                  // వివిధ రకాల ఫీల్డ్ నేమ్స్ (username, name, email, phone, phoneNumber) ని చెక్ చేస్తుంది
                  String username = (data['username'] ?? data['name'] ?? '')
                      .toString()
                      .toLowerCase();
                  String email = (data['email'] ?? '').toString().toLowerCase();
                  String phone = (data['phone'] ?? data['phoneNumber'] ?? '')
                      .toString()
                      .toLowerCase();

                  return username.contains(_searchQuery) ||
                      email.contains(_searchQuery) ||
                      phone.contains(_searchQuery) ||
                      uid.contains(_searchQuery);
                }).toList();

                if (users.isEmpty) {
                  return Center(
                    child: Text(
                      "No user matched your search 🏜️",
                      style: GoogleFonts.inter(color: Colors.grey),
                    ),
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    var uData = users[index].data() as Map<String, dynamic>;
                    String targetUid = users[index].id;
                    bool isBanned = uData['isBanned'] == true;
                    bool isVerified = uData['isVerified'] == true;
                    bool isWalletFrozen = uData['isWalletFrozen'] == true;

                    String displayName =
                        uData['username'] ?? uData['name'] ?? 'User';
                    String displayContact =
                        uData['phone'] ??
                        uData['phoneNumber'] ??
                        uData['email'] ??
                        'No Contact';

                    return Card(
                      color: isDark ? Colors.grey.shade900 : Colors.white,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(
                          color: isBanned
                              ? Colors.redAccent.withAlpha(50)
                              : Colors.transparent,
                        ),
                      ),
                      elevation: 0,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        onTap: () => _showAdminActionSheet(targetUid, uData),
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: Colors.grey.shade300,
                              backgroundImage: CachedNetworkImageProvider(
                                uData['profilePic']?.isNotEmpty == true
                                    ? uData['profilePic']
                                    : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                              ),
                            ),
                            if (isWalletFrozen)
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.ac_unit,
                                    size: 14,
                                    color: Colors.blue,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayName,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  color: isBanned ? Colors.red : textColor,
                                  decoration: isBanned
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isVerified)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.verified,
                                  color: Colors.blueAccent,
                                  size: 16,
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              displayContact,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "🪙 Coins: ${(uData['coins'] ?? 0.0).toStringAsFixed(1)}",
                              style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        trailing: const Icon(
                          CupertinoIcons.settings,
                          color: Colors.grey,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
