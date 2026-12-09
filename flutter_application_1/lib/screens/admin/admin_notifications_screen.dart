// lib/screens/admin/admin_notifications_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/fcm_sender_service.dart';

class NotificationsManagerScreen extends StatefulWidget {
  const NotificationsManagerScreen({super.key});
  @override
  State<NotificationsManagerScreen> createState() =>
      _NotificationsManagerScreenState();
}

class _NotificationsManagerScreenState
    extends State<NotificationsManagerScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _targetValueController = TextEditingController();
  String _selectedTarget = 'all_users';
  bool _isSending = false;

  String _formatTopic(String prefix, String rawVal) {
    String clean = rawVal.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-zA-Z0-9-_.~%]'),
      '_',
    );
    return '${prefix}_$clean';
  }

  void _sendPushNotification() async {
    if (_titleController.text.trim().isEmpty ||
        _bodyController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Title and Message cannot be empty!")),
      );
      return;
    }

    if (_selectedTarget != 'all_users' &&
        _selectedTarget != 'premium_users' &&
        _targetValueController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter the location/pin/village value!"),
        ),
      );
      return;
    }

    setState(() => _isSending = true);
    String topic = _selectedTarget;

    if (_selectedTarget == 'city') {
      topic = _formatTopic('city', _targetValueController.text);
    } else if (_selectedTarget == 'village') {
      topic = _formatTopic('thanda', _targetValueController.text);
    } else if (_selectedTarget == 'state') {
      topic = _formatTopic('state', _targetValueController.text);
    } else if (_selectedTarget == 'pincode') {
      topic = _formatTopic('pincode', _targetValueController.text);
    }

    try {
      bool success = await FcmSenderService.sendNotificationToTopic(
        topic: topic,
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
      );

      await FirebaseFirestore.instance.collection('admin_notifications').add({
        'title': _titleController.text.trim(),
        'body': _bodyController.text.trim(),
        'targetTopic': topic,
        'sentAt': FieldValue.serverTimestamp(),
        'status': success ? 'sent' : 'failed',
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? "Notification Sent to Topic: $topic 🚀"
                : "Failed to send notification!",
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
      _titleController.clear();
      _bodyController.clear();
      _targetValueController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("Push Notifications"),
        backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
        iconTheme: IconThemeData(color: textColor),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Send Targeted Alerts 🔔",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Send notifications by All Users, City, Village/Thanda, State or Pincode.",
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 25),
            Text(
              "Target Audience",
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: textColor,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedTarget,
                  isExpanded: true,
                  dropdownColor: isDark ? Colors.grey.shade900 : Colors.white,
                  style: TextStyle(color: textColor, fontSize: 15),
                  items: const [
                    DropdownMenuItem(
                      value: 'all_users',
                      child: Text("Everyone (All Users)"),
                    ),
                    DropdownMenuItem(
                      value: 'premium_users',
                      child: Text("Premium Users Only"),
                    ),
                    DropdownMenuItem(
                      value: 'city',
                      child: Text("Specific City"),
                    ),
                    DropdownMenuItem(
                      value: 'village',
                      child: Text("Specific Village / Thanda"),
                    ),
                    DropdownMenuItem(
                      value: 'state',
                      child: Text("Specific State"),
                    ),
                    DropdownMenuItem(
                      value: 'pincode',
                      child: Text("Specific Pincode"),
                    ),
                  ],
                  onChanged: (val) => setState(() => _selectedTarget = val!),
                ),
              ),
            ),
            const SizedBox(height: 15),
            if (_selectedTarget != 'all_users' &&
                _selectedTarget != 'premium_users') ...[
              _buildTextField(
                "Enter ${_selectedTarget.toUpperCase()}",
                _targetValueController,
                isDark,
                textColor,
                "e.g. ${_selectedTarget == 'city' ? 'Hyderabad' : (_selectedTarget == 'village' ? 'Marrigudem' : (_selectedTarget == 'state' ? 'Telangana' : '500001'))}",
              ),
              const SizedBox(height: 15),
            ],
            _buildTextField(
              "Notification Title",
              _titleController,
              isDark,
              textColor,
              "e.g. Mega Festival Announcement!",
            ),
            const SizedBox(height: 15),
            _buildTextField(
              "Message Body",
              _bodyController,
              isDark,
              textColor,
              "e.g. Open the app to view community updates.",
              maxLines: 3,
            ),
            const SizedBox(height: 35),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isSending ? null : _sendPushNotification,
                icon: _isSending
                    ? const SizedBox()
                    : const Icon(
                        CupertinoIcons.paperplane_fill,
                        color: Colors.white,
                      ),
                label: _isSending
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(
                        "Send Notification",
                        style: GoogleFonts.inter(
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
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    bool isDark,
    Color textColor,
    String hint, {
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: textColor,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        CupertinoTextField(
          controller: controller,
          maxLines: maxLines,
          placeholder: hint,
          padding: const EdgeInsets.all(14),
          style: TextStyle(color: textColor),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ],
    );
  }
}
