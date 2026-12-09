// lib/screens/admin/admin_store_manager_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class StoreConfigScreen extends StatefulWidget {
  const StoreConfigScreen({super.key});
  @override
  State<StoreConfigScreen> createState() => _StoreConfigScreenState();
}

class _StoreConfigScreenState extends State<StoreConfigScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isUploadingDefaults = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  // 🌟 THE FIX: కొత్త రేట్స్ మరియు ప్లాన్స్ తో అప్డేట్ చేసిన ఫంక్షన్
  Future<void> _uploadDefaultPackages() async {
    setState(() => _isUploadingDefaults = true);
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();

      // 1. కొత్త కాయిన్ ప్యాకేజీలు (Coin Packages)
      final List<Map<String, dynamic>> defaultCoinPackages = [
        {"id": "coin_pack_10", "coins": 1000, "price": 10, "bonus": "Standard", "color": "orange"},
        {"id": "coin_pack_50", "coins": 5000, "price": 45, "bonus": "Save 10%", "color": "blue"},
        {"id": "coin_pack_100", "coins": 10000, "price": 80, "bonus": "Best Value", "color": "purple"},
        {"id": "coin_pack_500", "coins": 50000, "price": 350, "bonus": "Super Saver", "color": "green"},
      ];
      for (var pack in defaultCoinPackages) {
        batch.set(
          FirebaseFirestore.instance
              .collection('store_coin_packages')
              .doc(pack['id']),
          pack,
        );
      }

      // 2. కొత్త VIP ప్లాన్స్ (VIP Plans with Multiple Durations)
      final List<Map<String, dynamic>> defaultVipPlans = [
        {
          "id": "vip_bronze",
          "name": "Bronze Plan",
          "prices": {"1 Month": "99", "3 Months": "249", "6 Months": "449", "1 Year": "799"},
          "color1": "bronze",
          "color2": "orange",
          "features": [
            "No Banner & Interstitial Ads",
            "Bronze Profile Badge",
            "2x Daily Check-in Bonus"
          ],
        },
        {
          "id": "vip_silver",
          "name": "Silver Plan",
          "prices": {"1 Month": "199", "3 Months": "499", "6 Months": "899", "1 Year": "1599"},
          "color1": "silver",
          "color2": "blue",
          "features": [
            "Bronze Features +",
            "Silver Profile Badge",
            "Ghost Mode (Radar Stealth)",
            "1 Free Boost / Month"
          ],
        },
        {
          "id": "vip_gold",
          "name": "Gold Plan",
          "prices": {"1 Month": "249", "3 Months": "649", "6 Months": "1199", "1 Year": "2199"},
          "color1": "gold",
          "color2": "orange",
          "features": [
            "Silver Features +",
            "Verified Blue Tick (✔️)",
            "Creator Studio Access",
            "Live Streaming (Soon)",
            "4 Free Boosts / Month",
            "100 Coins Welcome Bonus"
          ],
        },
        {
          "id": "vip_platinum",
          "name": "Platinum Plan",
          "prices": {"1 Month": "499", "3 Months": "1299", "6 Months": "2399", "1 Year": "3999"},
          "color1": "purple",
          "color2": "blue",
          "features": [
            "Gold Features +",
            "Platinum Crown (👑)",
            "Unlimited Radar Pins",
            "Matrimony Premium Access",
            "Priority Live Streaming",
            "1 Free Boost per Day! (Yearly)"
          ],
        },
      ];
      for (var plan in defaultVipPlans) {
        batch.set(
          FirebaseFirestore.instance
              .collection('store_vip_plans')
              .doc(plan['id']),
          plan,
        );
      }

      // 3. కొత్త Power-Ups (Boosts with Views Logic)
      final List<Map<String, dynamic>> defaultPowerUps = [
        {
          "id": "boost_basic",
          "name": "Basic Reach Boost",
          "desc": "Boost Reel/Post/Story to 1,000 Views.",
          "cost": 5000,
          "color": "blue",
        },
        {
          "id": "boost_mega",
          "name": "Mega Reach Boost",
          "desc": "Boost Reel/Post/Story to 5,000 Views.",
          "cost": 15000,
          "color": "orange",
        },
        {
          "id": "boost_viral",
          "name": "Viral Reach Boost",
          "desc": "Boost Reel/Post/Story to 10,000 Views.",
          "cost": 35000,
          "color": "red",
        },
        {
          "id": "profile_top_3",
          "name": "Profile Top Rank (3 Days)",
          "desc": "Stay at the top of Radar & Search for 3 Days.",
          "cost": 1000,
          "color": "green",
        },
        {
          "id": "profile_top_7",
          "name": "Profile Top Rank (7 Days)",
          "desc": "Dominate Radar & Search for a full week.",
          "cost": 2000,
          "color": "purple",
        },
      ];
      for (var pup in defaultPowerUps) {
        batch.set(
          FirebaseFirestore.instance
              .collection('store_power_ups')
              .doc(pup['id']),
          pup,
        );
      }

      await batch.commit();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ Defaults Added! (New Pricing applied)"),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Failed"),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      setState(() => _isUploadingDefaults = false);
    }
  }

  void _deletePackage(String collection, String docId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Package?"),
        content: const Text("Are you sure you want to remove this package?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection(collection)
                  .doc(docId)
                  .delete();
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showCoinPackDialog([DocumentSnapshot? doc]) {
    final Map<String, dynamic> data = doc != null
        ? doc.data() as Map<String, dynamic>
        : {};
    TextEditingController idCtrl = TextEditingController(
      text: data['id'] ?? '',
    );
    TextEditingController coinsCtrl = TextEditingController(
      text: (data['coins'] ?? '').toString(),
    );
    TextEditingController bonusCtrl = TextEditingController(
      text: (data['bonus'] ?? '0').toString(),
    );
    TextEditingController priceCtrl = TextEditingController(
      text: (data['price'] ?? '').toString(),
    );
    TextEditingController colorCtrl = TextEditingController(
      text: data['color'] ?? 'orange',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doc == null ? "Add Coin Pack" : "Edit Coin Pack"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                  labelText: "Play Store Product ID",
                ),
              ),
              TextField(
                controller: coinsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Coins Amount"),
              ),
              TextField(
                controller: bonusCtrl,
                keyboardType: TextInputType.text,
                decoration: const InputDecoration(labelText: "Bonus Label"),
              ),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Price (INR)"),
              ),
              TextField(
                controller: colorCtrl,
                decoration: const InputDecoration(labelText: "Color"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              Map<String, dynamic> saveData = {
                'id': idCtrl.text.trim(),
                'coins': int.tryParse(coinsCtrl.text) ?? 0,
                'bonus': bonusCtrl.text.trim(),
                'price': int.tryParse(priceCtrl.text) ?? 0,
                'color': colorCtrl.text.trim(),
              };
              if (doc == null)
                await FirebaseFirestore.instance
                    .collection('store_coin_packages')
                    .doc(saveData['id'])
                    .set(saveData);
              else
                await FirebaseFirestore.instance
                    .collection('store_coin_packages')
                    .doc(doc.id)
                    .update(saveData);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showVIPDialog([DocumentSnapshot? doc]) {
    final Map<String, dynamic> data = doc != null
        ? doc.data() as Map<String, dynamic>
        : {};
    TextEditingController idCtrl = TextEditingController(
      text: data['id'] ?? '',
    );
    TextEditingController nameCtrl = TextEditingController(
      text: data['name'] ?? '',
    );
    TextEditingController featuresCtrl = TextEditingController(
      text: (data['features'] as List<dynamic>? ?? []).join(', '),
    );
    TextEditingController color1Ctrl = TextEditingController(
      text: data['color1'] ?? 'gold',
    );
    TextEditingController color2Ctrl = TextEditingController(
      text: data['color2'] ?? 'orange',
    );

    // Dynamic Prices handling
    Map<String, dynamic> currentPrices = data['prices'] ?? {};
    TextEditingController p1MCtrl = TextEditingController(text: currentPrices['1 Month']?.toString() ?? '');
    TextEditingController p3MCtrl = TextEditingController(text: currentPrices['3 Months']?.toString() ?? '');
    TextEditingController p6MCtrl = TextEditingController(text: currentPrices['6 Months']?.toString() ?? '');
    TextEditingController p1YCtrl = TextEditingController(text: currentPrices['1 Year']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doc == null ? "Add VIP Plan" : "Edit VIP Plan"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: "Play Store Product ID"),
              ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: "Plan Name"),
              ),
              const SizedBox(height: 10),
              const Text("Prices (INR):", style: TextStyle(fontWeight: FontWeight.bold)),
              Row(
                children: [
                  Expanded(child: TextField(controller: p1MCtrl, decoration: const InputDecoration(labelText: "1 Month"))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: p3MCtrl, decoration: const InputDecoration(labelText: "3 Months"))),
                ],
              ),
              Row(
                children: [
                  Expanded(child: TextField(controller: p6MCtrl, decoration: const InputDecoration(labelText: "6 Months"))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: p1YCtrl, decoration: const InputDecoration(labelText: "1 Year"))),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: featuresCtrl,
                decoration: const InputDecoration(labelText: "Features (comma separated)"),
              ),
              TextField(
                controller: color1Ctrl,
                decoration: const InputDecoration(labelText: "Color 1"),
              ),
              TextField(
                controller: color2Ctrl,
                decoration: const InputDecoration(labelText: "Color 2"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              List<String> features = featuresCtrl.text
                  .split(',')
                  .map((e) => e.trim())
                  .toList();
              
              Map<String, String> updatedPrices = {};
              if (p1MCtrl.text.isNotEmpty) updatedPrices['1 Month'] = p1MCtrl.text.trim();
              if (p3MCtrl.text.isNotEmpty) updatedPrices['3 Months'] = p3MCtrl.text.trim();
              if (p6MCtrl.text.isNotEmpty) updatedPrices['6 Months'] = p6MCtrl.text.trim();
              if (p1YCtrl.text.isNotEmpty) updatedPrices['1 Year'] = p1YCtrl.text.trim();

              Map<String, dynamic> saveData = {
                'id': idCtrl.text.trim(),
                'name': nameCtrl.text.trim(),
                'prices': updatedPrices,
                'features': features,
                'color1': color1Ctrl.text.trim(),
                'color2': color2Ctrl.text.trim(),
              };
              if (doc == null)
                await FirebaseFirestore.instance
                    .collection('store_vip_plans')
                    .doc(saveData['id'])
                    .set(saveData);
              else
                await FirebaseFirestore.instance
                    .collection('store_vip_plans')
                    .doc(doc.id)
                    .update(saveData);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showPowerUpDialog([DocumentSnapshot? doc]) {
    final Map<String, dynamic> data = doc != null
        ? doc.data() as Map<String, dynamic>
        : {};
    TextEditingController idCtrl = TextEditingController(
      text: data['id'] ?? '',
    );
    TextEditingController nameCtrl = TextEditingController(
      text: data['name'] ?? '',
    );
    TextEditingController descCtrl = TextEditingController(
      text: data['desc'] ?? '',
    );
    TextEditingController costCtrl = TextEditingController(
      text: (data['cost'] ?? '').toString(),
    );
    TextEditingController colorCtrl = TextEditingController(
      text: data['color'] ?? 'orange',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doc == null ? "Add Power-Up" : "Edit Power-Up"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: "Unique ID"),
              ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: "Name"),
              ),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: "Description"),
              ),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Cost (in Coins 🪙)",
                ),
              ),
              TextField(
                controller: colorCtrl,
                decoration: const InputDecoration(labelText: "Color"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              Map<String, dynamic> saveData = {
                'id': idCtrl.text.trim(),
                'name': nameCtrl.text.trim(),
                'desc': descCtrl.text.trim(),
                'cost': int.tryParse(costCtrl.text) ?? 0,
                'color': colorCtrl.text.trim(),
              };
              if (doc == null)
                await FirebaseFirestore.instance
                    .collection('store_power_ups')
                    .doc(saveData['id'])
                    .set(saveData);
              else
                await FirebaseFirestore.instance
                    .collection('store_power_ups')
                    .doc(doc.id)
                    .update(saveData);
            },
            child: const Text("Save"),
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
        title: const Text("Store Manager"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: textColor),
        actions: [
          _isUploadingDefaults
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: CupertinoActivityIndicator(),
                )
              : IconButton(
                  tooltip: "Load Default Packages",
                  icon: const Icon(
                    CupertinoIcons.cloud_download_fill,
                    color: Colors.blueAccent,
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text("Load Defaults? 🚀"),
                        content: const Text(
                          "This will automatically create all new Coin Packs, VIP Plans, and Power-Ups in your database. Do you want to proceed?",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("Cancel"),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _uploadDefaultPackages();
                            },
                            child: const Text(
                              "Load Now",
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blueAccent,
          unselectedLabelColor: Colors.grey,
          indicatorColor: Colors.blueAccent,
          tabs: const [
            Tab(text: "Coin Packs"),
            Tab(text: "VIP Plans"),
            Tab(text: "Power-Ups"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCollectionList(
            'store_coin_packages',
            isDark,
            textColor,
            (doc) => _showCoinPackDialog(doc),
          ),
          _buildCollectionList(
            'store_vip_plans',
            isDark,
            textColor,
            (doc) => _showVIPDialog(doc),
          ),
          _buildCollectionList(
            'store_power_ups',
            isDark,
            textColor,
            (doc) => _showPowerUpDialog(doc),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.blueAccent,
        onPressed: () {
          if (_tabController.index == 0)
            _showCoinPackDialog();
          else if (_tabController.index == 1)
            _showVIPDialog();
          else
            _showPowerUpDialog();
        },
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildCollectionList(
    String collection,
    bool isDark,
    Color textColor,
    Function(DocumentSnapshot) onEdit,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection(collection).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.cube_box_fill,
                  size: 60,
                  color: Colors.grey,
                ),
                const SizedBox(height: 15),
                const Text(
                  "No packages found.",
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _uploadDefaultPackages,
                  icon: const Icon(Icons.flash_on),
                  label: const Text("Auto-Fill Defaults"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var doc = snapshot.data!.docs[index];
            var data = doc.data() as Map<String, dynamic>;

            return Card(
              color: isDark ? Colors.grey.shade900 : Colors.white,
              child: ListTile(
                title: Text(
                  data['name'] ?? '${data['coins']} Coins',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  "ID: ${data['id']}\nCost/Price: ${data['price'] ?? data['cost'] ?? 'Variable'}",
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () => onEdit(doc),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deletePackage(collection, doc.id),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}