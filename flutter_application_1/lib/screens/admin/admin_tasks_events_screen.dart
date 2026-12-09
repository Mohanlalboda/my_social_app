// lib/screens/admin/admin_tasks_events_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminTasksEventsScreen extends StatefulWidget {
  const AdminTasksEventsScreen({super.key});

  @override
  State<AdminTasksEventsScreen> createState() => _AdminTasksEventsScreenState();
}

class _AdminTasksEventsScreenState extends State<AdminTasksEventsScreen> {
  // 🌟 డీఫాల్ట్ టాస్క్‌లను ఒకే క్లిక్ తో క్రియేట్ చేయడానికి
  void _initializeDefaultTasks() async {
    final batch = FirebaseFirestore.instance.batch();
    final coll = FirebaseFirestore.instance.collection('premium_tasks');

    List<Map<String, dynamic>> defaultTasks = [
      {
        'title': 'Festival Contest 🎪',
        'subtitle': 'Join limited event (Entry: 5 Coins)',
        'pointsText': 'Join -5',
        'coinsValue': 5.0,
        'actionKey': 'festival_contest',
        'iconKey': 'festival',
        'colorKey': 'pink',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Upload First Reel 🎥',
        'subtitle': 'Share a short video with the community',
        'pointsText': '+10',
        'coinsValue': 10.0,
        'actionKey': 'upload_reel',
        'iconKey': 'play',
        'colorKey': 'blue',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Upload First Post 🖼️',
        'subtitle': 'Share a beautiful photo',
        'pointsText': '+5',
        'coinsValue': 5.0,
        'actionKey': 'upload_post',
        'iconKey': 'photo',
        'colorKey': 'green',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Upload First Audio 🎵',
        'subtitle': 'Share your voice or music',
        'pointsText': '+5',
        'coinsValue': 5.0,
        'actionKey': 'upload_audio',
        'iconKey': 'mic',
        'colorKey': 'purple',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Upload First Story ⏳',
        'subtitle': 'Share your daily moments',
        'pointsText': '+5',
        'coinsValue': 5.0,
        'actionKey': 'upload_story',
        'iconKey': 'time',
        'colorKey': 'orange',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'title': 'Invite a Friend 🤝',
        'subtitle': 'Tap to copy your referral link',
        'pointsText': '+100',
        'coinsValue': 100.0,
        'actionKey': 'invite_friend',
        'iconKey': 'person',
        'colorKey': 'red',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    for (var task in defaultTasks) {
      batch.set(coll.doc(), task);
    }
    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Default Tasks Created Successfully! ✅")),
      );
    }
  }

  void _showTaskDialog({DocumentSnapshot? doc}) {
    final titleCtrl = TextEditingController(
      text: doc != null ? doc['title'] : '',
    );
    final subtitleCtrl = TextEditingController(
      text: doc != null ? doc['subtitle'] : '',
    );
    final pointsTextCtrl = TextEditingController(
      text: doc != null ? doc['pointsText'] : '',
    );
    final coinsValueCtrl = TextEditingController(
      text: doc != null ? doc['coinsValue'].toString() : '',
    );

    String actionKey = doc != null ? doc['actionKey'] : 'festival_contest';
    String iconKey = doc != null ? doc['iconKey'] : 'star';
    String colorKey = doc != null ? doc['colorKey'] : 'blue';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey[900]
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                doc == null ? "Add New Task" : "Edit Task",
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: "Task Title (e.g., Festival Contest 🎪)",
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subtitleCtrl,
                decoration: const InputDecoration(
                  labelText: "Subtitle (e.g., Join limited event)",
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: pointsTextCtrl,
                      decoration: const InputDecoration(
                        labelText: "Points Text (e.g. Join -5)",
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: coinsValueCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: "Coins Value (e.g. 5)",
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: actionKey,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: "Action/Logic Link",
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'festival_contest',
                    child: Text("Festival Contest Logic"),
                  ),
                  DropdownMenuItem(
                    value: 'invite_friend',
                    child: Text("Invite Friend Logic"),
                  ),
                  DropdownMenuItem(
                    value: 'upload_reel',
                    child: Text("Upload Reel Nav"),
                  ),
                  DropdownMenuItem(
                    value: 'upload_post',
                    child: Text("Upload Post Nav"),
                  ),
                  DropdownMenuItem(
                    value: 'upload_audio',
                    child: Text("Upload Audio Nav"),
                  ),
                  DropdownMenuItem(
                    value: 'upload_story',
                    child: Text("Upload Story Nav"),
                  ),
                  DropdownMenuItem(value: 'custom', child: Text("Custom/None")),
                ],
                onChanged: (v) => setModalState(() => actionKey = v!),
              ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: iconKey,
                      decoration: const InputDecoration(labelText: "Icon"),
                      items: const [
                        DropdownMenuItem(
                          value: 'festival',
                          child: Text("Festival 🎪"),
                        ),
                        DropdownMenuItem(value: 'play', child: Text("Play 🎥")),
                        DropdownMenuItem(
                          value: 'photo',
                          child: Text("Photo 🖼️"),
                        ),
                        DropdownMenuItem(value: 'mic', child: Text("Mic 🎵")),
                        DropdownMenuItem(value: 'time', child: Text("Time ⏳")),
                        DropdownMenuItem(
                          value: 'person',
                          child: Text("Person 🤝"),
                        ),
                        DropdownMenuItem(value: 'star', child: Text("Star ⭐")),
                      ],
                      onChanged: (v) => setModalState(() => iconKey = v!),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: colorKey,
                      decoration: const InputDecoration(labelText: "Color"),
                      items: const [
                        DropdownMenuItem(value: 'pink', child: Text("Pink")),
                        DropdownMenuItem(value: 'blue', child: Text("Blue")),
                        DropdownMenuItem(value: 'green', child: Text("Green")),
                        DropdownMenuItem(
                          value: 'purple',
                          child: Text("Purple"),
                        ),
                        DropdownMenuItem(
                          value: 'orange',
                          child: Text("Orange"),
                        ),
                        DropdownMenuItem(value: 'red', child: Text("Red")),
                      ],
                      onChanged: (v) => setModalState(() => colorKey = v!),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.isEmpty) return;
                    Navigator.pop(ctx);

                    Map<String, dynamic> taskData = {
                      'title': titleCtrl.text.trim(),
                      'subtitle': subtitleCtrl.text.trim(),
                      'pointsText': pointsTextCtrl.text.trim(),
                      'coinsValue': double.tryParse(coinsValueCtrl.text) ?? 0.0,
                      'actionKey': actionKey,
                      'iconKey': iconKey,
                      'colorKey': colorKey,
                    };

                    if (doc == null) {
                      taskData['isActive'] = true;
                      taskData['createdAt'] = FieldValue.serverTimestamp();
                      await FirebaseFirestore.instance
                          .collection('premium_tasks')
                          .add(taskData);
                    } else {
                      await FirebaseFirestore.instance
                          .collection('premium_tasks')
                          .doc(doc.id)
                          .update(taskData);
                    }
                  },
                  child: Text(doc == null ? "Add Task" : "Save Changes"),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Premium Tasks & Events"),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: "Load Default Tasks",
            onPressed: _initializeDefaultTasks,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTaskDialog(),
        icon: const Icon(Icons.add),
        label: const Text("Add Task"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('premium_tasks')
            .orderBy('createdAt')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          var docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("No tasks found."),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _initializeDefaultTasks,
                    child: const Text("Initialize Default Tasks"),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              bool isActive = data['isActive'] ?? false;

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(
                    data['title'] ?? 'Task',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    "${data['actionKey']} | ${data['pointsText']}",
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: isActive,
                        activeThumbColor: Colors.green,
                        onChanged: (val) {
                          FirebaseFirestore.instance
                              .collection('premium_tasks')
                              .doc(docs[index].id)
                              .update({'isActive': val});
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showTaskDialog(doc: docs[index]),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          FirebaseFirestore.instance
                              .collection('premium_tasks')
                              .doc(docs[index].id)
                              .delete();
                        },
                      ),
                    ],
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
