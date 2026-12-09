// lib/screens/profile/family_tree_screen.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import 'package:google_fonts/google_fonts.dart';

class FamilyTreeScreen extends StatefulWidget {
  final String userId;
  const FamilyTreeScreen({super.key, required this.userId});

  @override
  State<FamilyTreeScreen> createState() => _FamilyTreeScreenState();
}

class _FamilyTreeScreenState extends State<FamilyTreeScreen> {
  final String currentUid = FirebaseAuth.instance.currentUser!.uid;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, Map<String, dynamic>> _familyNodes = {};
  bool _isLoading = true;

  final double _canvasSize = 6000.0;
  final double _nodeWidth = 140.0;
  final double _nodeHeight = 160.0;

  late TransformationController _transformationController;

  @override
  void initState() {
    super.initState();
    double initialTranslation = (_canvasSize / 2) - 200;
    _transformationController = TransformationController(
      Matrix4.translationValues(-initialTranslation, -initialTranslation, 0.0),
    );
    _loadFamilyTree();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  Future<void> _loadFamilyTree() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      var snap = await _firestore
          .collection('users')
          .doc(widget.userId)
          .collection('family_tree_v2')
          .get();

      Map<String, Map<String, dynamic>> tempNodes = {};
      bool hasRoot = false;

      for (var doc in snap.docs) {
        var data = doc.data();
        data['docId'] = doc.id;
        tempNodes[doc.id] = data;
        if (data['isRoot'] == true) hasRoot = true;
      }

      if (tempNodes.isEmpty || !hasRoot) {
        var userDoc = await _firestore
            .collection('users')
            .doc(widget.userId)
            .get();
        if (userDoc.exists) {
          var userData = userDoc.data() as Map<String, dynamic>;
          String name = userData['username'] ?? "Me";
          String pic =
              userData['profilePic'] ?? userData['profilePicture'] ?? "";

          var initialNode = {
            'docId': 'root_me',
            'name': name,
            'profilePic': pic,
            'relation': 'Me (నేను)',
            'x': 0,
            'y': 0,
            'linkedTo': '',
            'isRoot': true,
            'isAppUser': true,
            'appUid': widget.userId,
          };

          await _firestore
              .collection('users')
              .doc(widget.userId)
              .collection('family_tree_v2')
              .doc('root_me')
              .set(initialNode);
          tempNodes['root_me'] = initialNode;
        }
      }

      List<Map<String, dynamic>> appUserNodes = tempNodes.values
          .where(
            (n) =>
                n['isAppUser'] == true &&
                n['appUid'] != null &&
                n['appUid'].toString().isNotEmpty &&
                n['appUid'] != widget.userId,
          )
          .toList();

      for (var linkedUser in appUserNodes) {
        try {
          String friendUid = linkedUser['appUid'];
          var friendSnap = await _firestore
              .collection('users')
              .doc(friendUid)
              .collection('family_tree_v2')
              .get();

          Map<String, dynamic>? friendRoot;
          List<Map<String, dynamic>> friendOthers = [];
          Map<String, String> idMapping = {};

          for (var doc in friendSnap.docs) {
            var d = doc.data();
            String originalDocId = doc.id;

            if (d['isRoot'] == true) {
              friendRoot = d;
              idMapping[originalDocId] = linkedUser['docId'];
            } else {
              d['docId'] = "merged_${linkedUser['docId']}_$originalDocId";
              d['isMergedNode'] = true;
              d['mergedFromName'] = linkedUser['name'];
              idMapping[originalDocId] = d['docId'];
              friendOthers.add(d);
            }
          }

          if (friendRoot != null) {
            int offsetX = linkedUser['x'] - friendRoot['x'];
            int offsetY = linkedUser['y'] - friendRoot['y'];

            for (var fNode in friendOthers) {
              fNode['x'] = (fNode['x'] as int) + offsetX;
              fNode['y'] = (fNode['y'] as int) + offsetY;

              String oldLinkedTo = fNode['linkedTo'] ?? '';
              if (idMapping.containsKey(oldLinkedTo)) {
                fNode['linkedTo'] = idMapping[oldLinkedTo];
              }

              tempNodes[fNode['docId']] = fNode;
            }
          }
        } catch (e) {
          debugPrint("Merge error for ${linkedUser['name']}: $e");
        }
      }

      if (mounted) {
        setState(() {
          _familyNodes = tempNodes;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading family tree: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, int> _findEmptyPosition(int targetX, int targetY) {
    int checkX = targetX;

    bool isTaken(int cx, int cy) {
      for (var node in _familyNodes.values) {
        if (node['x'] == cx && node['y'] == cy) return true;
      }
      return false;
    }

    int step = 1;
    while (isTaken(checkX, targetY)) {
      checkX = targetX + (step.isEven ? (step ~/ 2) : -(step ~/ 2));
      step++;
    }
    return {'x': checkX, 'y': targetY};
  }

  void _showMasterAddDialog() {
    if (_familyNodes.isEmpty) return;

    var myOriginalNodes = _familyNodes.values
        .where((n) => n['isMergedNode'] != true)
        .toList();

    String selectedReferenceId = myOriginalNodes.firstWhere(
      (n) => n['isRoot'] == true,
      orElse: () => myOriginalNodes.first,
    )['docId'];

    String category = "Parent";
    String relationLabel = "Father (నాన్న)";
    bool isSearchMode = true;

    String searchQuery = "";
    List<DocumentSnapshot> searchResults = [];
    Map<String, dynamic>? selectedSearchUser;
    File? manualImage;
    final nameController = TextEditingController();

    List<String> getRelationOptions(String cat) {
      if (cat == "Parent") return ["Father (నాన్న)", "Mother (అమ్మ)"];
      if (cat == "Sibling")
        return ["Brother (అన్న/తమ్ముడు)", "Sister (అక్క/చెల్లి)"];
      if (cat == "Spouse") return ["Husband (భర్త)", "Wife (భార్య)"];
      if (cat == "Child") return ["Son (కొడుకు)", "Daughter (కూతురు)"];
      return ["Other"];
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            "Add Relation 🌳",
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: Colors.green.shade800,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Related To (ఎవరికి బంధువు?)",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButton<String>(
                    value: selectedReferenceId,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: myOriginalNodes.map((node) {
                      return DropdownMenuItem<String>(
                        value: node['docId'],
                        child: Text("${node['name']} (${node['relation']})"),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null)
                        setModalState(() => selectedReferenceId = val);
                    },
                  ),
                ),
                const SizedBox(height: 15),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Type",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButton<String>(
                              value: category,
                              isExpanded: true,
                              underline: const SizedBox(),
                              items: const [
                                DropdownMenuItem(
                                  value: "Parent",
                                  child: Text("Parent"),
                                ),
                                DropdownMenuItem(
                                  value: "Sibling",
                                  child: Text("Sibling"),
                                ),
                                DropdownMenuItem(
                                  value: "Spouse",
                                  child: Text("Spouse"),
                                ),
                                DropdownMenuItem(
                                  value: "Child",
                                  child: Text("Child"),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setModalState(() {
                                    category = val;
                                    relationLabel = getRelationOptions(
                                      val,
                                    ).first;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Exact Relation",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButton<String>(
                              value: relationLabel,
                              isExpanded: true,
                              underline: const SizedBox(),
                              items: getRelationOptions(category)
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(
                                        e,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null)
                                  setModalState(() => relationLabel = val);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),

                Wrap(
                  spacing: 10.0,
                  children: [
                    ChoiceChip(
                      label: const Text("Search App User 🔍"),
                      selected: isSearchMode,
                      selectedColor: Colors.green.shade100,
                      onSelected: (val) =>
                          setModalState(() => isSearchMode = true),
                    ),
                    ChoiceChip(
                      label: const Text("Manual Entry 📝"),
                      selected: !isSearchMode,
                      selectedColor: Colors.green.shade100,
                      onSelected: (val) =>
                          setModalState(() => isSearchMode = false),
                    ),
                  ],
                ),
                const Divider(height: 20),

                if (isSearchMode) ...[
                  TextField(
                    decoration: const InputDecoration(
                      hintText: "Enter username...",
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) async {
                      searchQuery = val.trim().toLowerCase();
                      if (searchQuery.isNotEmpty) {
                        var usersSnap = await _firestore
                            .collection('users')
                            .get();
                        var filtered = usersSnap.docs.where((doc) {
                          String uname = (doc.data()['username'] ?? "")
                              .toString()
                              .toLowerCase();
                          return uname.contains(searchQuery) &&
                              doc.id != widget.userId;
                        }).toList();
                        setModalState(() => searchResults = filtered);
                      } else {
                        setModalState(() => searchResults = []);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  if (selectedSearchUser != null)
                    Card(
                      color: Colors.green.shade50,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: NetworkImage(
                            selectedSearchUser!['profilePic'] ??
                                selectedSearchUser!['profilePicture'] ??
                                '',
                          ),
                        ),
                        title: Text(selectedSearchUser!['username'] ?? ''),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () =>
                              setModalState(() => selectedSearchUser = null),
                        ),
                      ),
                    ),
                  SizedBox(
                    height: searchResults.isEmpty ? 0 : 120,
                    child: ListView.builder(
                      itemCount: searchResults.length,
                      itemBuilder: (context, i) {
                        var uData =
                            searchResults[i].data() as Map<String, dynamic>;
                        uData['uid'] = searchResults[i].id;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: NetworkImage(
                              uData['profilePic'] ??
                                  uData['profilePicture'] ??
                                  '',
                            ),
                          ),
                          title: Text(uData['username'] ?? ''),
                          onTap: () {
                            setModalState(() {
                              selectedSearchUser = uData;
                              searchResults = [];
                            });
                          },
                        );
                      },
                    ),
                  ),
                ] else ...[
                  GestureDetector(
                    onTap: () async {
                      final pickedFile = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 50,
                      );
                      if (pickedFile != null)
                        setModalState(
                          () => manualImage = File(pickedFile.path),
                        );
                    },
                    child: CircleAvatar(
                      radius: 35,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: manualImage != null
                          ? FileImage(manualImage!)
                          : null,
                      child: manualImage == null
                          ? const Icon(Icons.add_a_photo, color: Colors.grey)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: "Full Name (పేరు)",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
              ),
              onPressed: () async {
                String finalName = "";
                String finalPic = "";
                String appUid = "";
                bool isAppUser = false;

                if (isSearchMode) {
                  if (selectedSearchUser == null) return;
                  finalName = selectedSearchUser!['username'] ?? "User";
                  finalPic =
                      selectedSearchUser!['profilePic'] ??
                      selectedSearchUser!['profilePicture'] ??
                      "";
                  appUid = selectedSearchUser!['uid'] ?? "";
                  isAppUser = true;
                } else {
                  finalName = nameController.text.trim();
                  if (finalName.isEmpty) return;
                  if (manualImage != null) {
                    try {
                      String imgId = const Uuid().v1();
                      var snap = await FirebaseStorage.instance
                          .ref()
                          .child('family_tree_pics')
                          .child(imgId)
                          .putFile(manualImage!);
                      finalPic = await snap.ref.getDownloadURL();
                    } catch (e) {
                      debugPrint("Upload Fail: $e");
                    }
                  }
                }

                Navigator.pop(ctx);
                setState(() => _isLoading = true);

                var refNode = _familyNodes[selectedReferenceId]!;
                int targetX = refNode['x'];
                int targetY = refNode['y'];

                if (category == "Parent")
                  targetY -= 1;
                else if (category == "Child")
                  targetY += 1;
                else if (category == "Spouse")
                  targetX += 1;
                else if (category == "Sibling")
                  targetX -= 1;

                var pos = _findEmptyPosition(targetX, targetY);

                String newDocId = const Uuid().v1();
                var newNode = {
                  'docId': newDocId,
                  'name': finalName,
                  'profilePic': finalPic,
                  'relation': relationLabel.split(' ')[0],
                  'x': pos['x'],
                  'y': pos['y'],
                  'linkedTo': selectedReferenceId,
                  'isRoot': false,
                  'isAppUser': isAppUser,
                  'appUid': appUid,
                };

                await _firestore
                    .collection('users')
                    .doc(widget.userId)
                    .collection('family_tree_v2')
                    .doc(newDocId)
                    .set(newNode);
                _loadFamilyTree();
              },
              child: const Text(
                "Grow Branch",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMemberOptionsBottomSheet(Map<String, dynamic> node) {
    bool isRoot = node['isRoot'] == true;
    bool isMerged = node['isMergedNode'] == true;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(20),
          color: isDark ? Colors.grey[900] : Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 15),
              CircleAvatar(
                radius: 35,
                backgroundColor: Colors.green.shade100,
                backgroundImage:
                    node['profilePic'] != null && node['profilePic'].isNotEmpty
                    ? NetworkImage(node['profilePic'])
                    : const NetworkImage(
                        'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                node['name'],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                node['relation'],
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Divider(height: 15),

              if (isMerged) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.link, color: Colors.blueAccent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Linked from ${node['mergedFromName']}'s Tree. You cannot edit this.",
                          style: const TextStyle(
                            color: Colors.blueAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ] else ...[
                ListTile(
                  leading: const Icon(Icons.edit, color: Colors.orange),
                  title: const Text(
                    "Edit Details",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showEditMemberDialog(node);
                  },
                ),
                if (!isRoot)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_forever,
                      color: Colors.red,
                    ),
                    title: const Text(
                      "Cut from Tree (Delete)",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      _confirmDeleteMember(node['docId'], node['name']);
                    },
                  ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showEditMemberDialog(Map<String, dynamic> node) {
    if (node['isMergedNode'] == true) return;

    final nameController = TextEditingController(text: node['name']);
    String currentPic = node['profilePic'] ?? '';
    bool isAppUser = node['isAppUser'] ?? false;
    File? newManualImage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            "📝 Edit Details",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isAppUser) ...[
                  GestureDetector(
                    onTap: () async {
                      final pickedFile = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 50,
                      );
                      if (pickedFile != null)
                        setModalState(
                          () => newManualImage = File(pickedFile.path),
                        );
                    },
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: newManualImage != null
                          ? FileImage(newManualImage!)
                          : (currentPic.isNotEmpty
                                ? NetworkImage(currentPic) as ImageProvider
                                : null),
                      child: (newManualImage == null && currentPic.isEmpty)
                          ? const Icon(
                              Icons.add_a_photo,
                              size: 28,
                              color: Colors.grey,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: "Full Name",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ] else ...[
                  const Text(
                    "📌 Note: This is an App User. Their name and profile picture are synced automatically.",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: () async {
                setState(() => _isLoading = true);
                Navigator.pop(ctx);

                String updatedName = isAppUser
                    ? node['name']
                    : nameController.text.trim();
                String updatedPic = currentPic;

                if (newManualImage != null && !isAppUser) {
                  try {
                    String imgId = const Uuid().v1();
                    var snap = await FirebaseStorage.instance
                        .ref()
                        .child('family_tree_pics')
                        .child(imgId)
                        .putFile(newManualImage!);
                    updatedPic = await snap.ref.getDownloadURL();
                  } catch (e) {
                    debugPrint("Upload Error: $e");
                  }
                }

                await _firestore
                    .collection('users')
                    .doc(widget.userId)
                    .collection('family_tree_v2')
                    .doc(node['docId'])
                    .update({'name': updatedName, 'profilePic': updatedPic});

                _loadFamilyTree();
              },
              child: const Text("SAVE", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteMember(String docId, String name) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Member?"),
        content: Text(
          "Are you sure you want to cut '$name' from your Family Tree?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _firestore
          .collection('users')
          .doc(widget.userId)
          .collection('family_tree_v2')
          .doc(docId)
          .delete();
      _loadFamilyTree();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 🌟 THE FIX: నేచర్ ఫీల్ కోసం బ్యాక్‌గ్రౌండ్ థీమ్
    final Color bgColor = isDark ? Colors.black : const Color(0xFFF4F1EA);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        title: Text(
          "వంశ వృక్షం (Family Tree)",
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.green.shade800,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.green))
          : InteractiveViewer(
              transformationController: _transformationController,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(50),
              minScale: 0.1,
              maxScale: 2.5,
              child: SizedBox(
                width: _canvasSize,
                height: _canvasSize,
                child: Stack(
                  children: [
                    // 🌟 ఒరిజినల్ చెట్టు లాంటి డిజైన్ గీసే ప్యాంటర్
                    CustomPaint(
                      size: Size(_canvasSize, _canvasSize),
                      painter: OrganicTreePainter(
                        familyNodes: _familyNodes,
                        canvasSize: _canvasSize,
                        nodeWidth: _nodeWidth,
                        nodeHeight: _nodeHeight,
                      ),
                    ),
                    ..._buildTreeNodes(),
                  ],
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showMasterAddDialog,
        backgroundColor: Colors.green.shade700,
        icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
        label: const Text(
          "Grow Tree",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  List<Widget> _buildTreeNodes() {
    List<Widget> widgets = [];
    double centerOffset = _canvasSize / 2;

    _familyNodes.forEach((docId, node) {
      int x = node['x'];
      int y = node['y'];
      bool isMerged = node['isMergedNode'] == true;

      double leftPosition = centerOffset + (x * 220) - (_nodeWidth / 2);
      double topPosition = centerOffset + (y * 220) - (_nodeHeight / 2);

      widgets.add(
        Positioned(
          left: leftPosition,
          top: topPosition,
          width: _nodeWidth,
          height: _nodeHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Card(
                elevation: node['isRoot'] == true ? 12 : 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    20,
                  ), // రౌండ్ గా లీఫ్ లాంటి కార్డ్
                  side: BorderSide(
                    color: node['isRoot'] == true
                        ? Colors.green.shade700
                        : (isMerged ? Colors.blueAccent : Colors.transparent),
                    width: node['isRoot'] == true || isMerged ? 3 : 0,
                  ),
                ),
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[900]
                    : Colors.white,
                child: InkWell(
                  onTap: () => _showMemberOptionsBottomSheet(node),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.green.shade200,
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.green.shade50,
                            backgroundImage: CachedNetworkImageProvider(
                              node['profilePic'] != null &&
                                      node['profilePic'].isNotEmpty
                                  ? node['profilePic']
                                  : 'https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          node['name'],
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isMerged
                                ? Colors.blue.shade50
                                : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            node['relation'],
                            style: TextStyle(
                              color: isMerged
                                  ? Colors.blueAccent
                                  : Colors.green.shade700,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (!isMerged)
                Positioned(
                  top: -5,
                  right: -5,
                  child: GestureDetector(
                    onTap: () => _showEditMemberDialog(node),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade400,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4),
                        ],
                      ),
                      child: const Icon(
                        CupertinoIcons.pencil,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });

    return widgets;
  }
}

// 🌟 THE FIX: ఒరిజినల్ చెట్టు లాంటి డిజైన్ (కాండం, కొమ్మలు, ఆకులు)
class OrganicTreePainter extends CustomPainter {
  final Map<String, Map<String, dynamic>> familyNodes;
  final double canvasSize;
  final double nodeWidth;
  final double nodeHeight;

  OrganicTreePainter({
    required this.familyNodes,
    required this.canvasSize,
    required this.nodeWidth,
    required this.nodeHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // కొమ్మలు (Branches)
    final branchPaint = Paint()
      ..color = Colors.brown.shade700
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // ఆకులు (Leaves)
    final leafPaint = Paint()
      ..color = Colors.green.shade600
      ..style = PaintingStyle.fill;

    double centerOffset = canvasSize / 2;

    // 🌟 మెయిన్ కాండం (Trunk) - Root నోడ్ కింద వస్తుంది
    var rootNode = familyNodes.values.firstWhere(
      (n) => n['isRoot'] == true,
      orElse: () => {},
    );
    if (rootNode.isNotEmpty) {
      double rootX = centerOffset + (rootNode['x'] * 220);
      double rootY = centerOffset + (rootNode['y'] * 220) + (nodeHeight / 2);

      Path trunkPath = Path();
      trunkPath.moveTo(rootX, rootY);
      trunkPath.lineTo(rootX, rootY + 180); // కిందికి వెళ్లే కాండం

      final trunkPaint = Paint()
        ..color = Colors.brown.shade800
        ..strokeWidth =
            24.0 // మందపాటి కాండం
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawPath(trunkPath, trunkPaint);

      // వేర్లు (Roots)
      canvas.drawLine(
        Offset(rootX, rootY + 160),
        Offset(rootX - 40, rootY + 220),
        trunkPaint..strokeWidth = 12,
      );
      canvas.drawLine(
        Offset(rootX, rootY + 160),
        Offset(rootX + 40, rootY + 220),
        trunkPaint..strokeWidth = 12,
      );
    }

    // మిగతా కొమ్మలు
    familyNodes.forEach((docId, node) {
      String linkedToId = node['linkedTo'] ?? '';

      if (linkedToId.isNotEmpty && familyNodes.containsKey(linkedToId)) {
        var parentNode = familyNodes[linkedToId]!;

        double startX = centerOffset + (parentNode['x'] * 220);
        double startY = centerOffset + (parentNode['y'] * 220);

        double endX = centerOffset + (node['x'] * 220);
        double endY = centerOffset + (node['y'] * 220);

        Path path = Path();

        if (parentNode['y'] != node['y']) {
          // నిలువుగా వచ్చే వంపు కొమ్మ (Vertical Curve)
          startY += (parentNode['y'] < node['y']
              ? (nodeHeight / 2)
              : -(nodeHeight / 2));
          endY += (parentNode['y'] < node['y']
              ? -(nodeHeight / 2)
              : (nodeHeight / 2));

          path.moveTo(startX, startY);
          path.cubicTo(
            startX,
            startY + (endY - startY) / 2,
            endX,
            startY + (endY - startY) / 2,
            endX,
            endY,
          );
        } else {
          // అడ్డంగా వచ్చే కొమ్మ (Horizontal Branch)
          startX += (parentNode['x'] < node['x']
              ? (nodeWidth / 2)
              : -(nodeWidth / 2));
          endX += (parentNode['x'] < node['x']
              ? -(nodeWidth / 2)
              : (nodeWidth / 2));

          path.moveTo(startX, startY);
          path.quadraticBezierTo(
            startX + (endX - startX) / 2,
            startY + 40, // వంపు తిరిగిన కొమ్మ
            endX,
            endY,
          );
        }

        canvas.drawPath(path, branchPaint);

        // 🌟 కొమ్మల దగ్గర ఆకులు (Leaves)
        double midX = startX + (endX - startX) / 2;
        double midY = startY + (endY - startY) / 2;
        canvas.drawCircle(Offset(midX + 15, midY - 10), 10, leafPaint);
        canvas.drawCircle(
          Offset(midX - 15, midY + 15),
          8,
          leafPaint..color = Colors.green.shade400,
        );
      }
    });
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
