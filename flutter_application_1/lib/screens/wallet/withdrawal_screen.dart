// lib/screens/wallet/withdrawal_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:local_auth/local_auth.dart'; // 🌟 బయోమెట్రిక్ వెరిఫికేషన్ కోసం

import '../../../services/fcm_sender_service.dart';

class WithdrawalScreen extends StatefulWidget {
  final double currentCoins;
  final bool isDocVerified;

  const WithdrawalScreen({
    super.key,
    required this.currentCoins,
    required this.isDocVerified,
  });

  @override
  State<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends State<WithdrawalScreen> {
  final TextEditingController _coinsController = TextEditingController();
  final TextEditingController _upiController = TextEditingController();
  final TextEditingController _reasonController =
      TextEditingController(); // 🌟 UPI మార్పు కోసం రీజన్
  final TextEditingController _panController = TextEditingController();
  final TextEditingController _aadhaarController = TextEditingController();

  File? _panImage;
  File? _aadhaarImage;
  final ImagePicker _picker = ImagePicker();
  final LocalAuthentication _auth = LocalAuthentication(); // 🌟 బయోమెట్రిక్ ఆథ్

  bool _isAgreed = false;
  bool _isProcessing = false;
  double _enteredCoins = 1000.0;

  // 🌟 సెక్యూరిటీ & లాకింగ్ స్టేట్స్
  bool _isUpiLocked = true;
  bool _hasExistingUpi = false;

  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _coinsController.text = "1000";
    _fetchExistingUpi();
  }

  // 🔒 యూజర్ యొక్క పాత UPI ID ని చెక్ చేయడం
  void _fetchExistingUpi() async {
    try {
      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .get();
      if (userDoc.exists && mounted) {
        var data = userDoc.data() as Map<String, dynamic>;
        String savedUpi = data['upiId'] ?? '';
        if (savedUpi.isNotEmpty) {
          setState(() {
            _upiController.text = savedUpi;
            _isUpiLocked = true; // పాత UPI ఉంటే లాక్ అయి ఉంటుంది
            _hasExistingUpi = true;
          });
        } else {
          setState(() {
            _isUpiLocked = false; // లేకపోతే కొత్తది టైప్ చేసుకోవచ్చు
            _hasExistingUpi = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching UPI: $e");
    }
  }

  // 🔒 బయోమెట్రిక్ వెరిఫికేషన్ (UPI మార్చడానికి)
  Future<void> _authenticateToUnlockUpi() async {
    try {
      bool canCheck = await _auth.canCheckBiometrics;
      bool isSupported = canCheck || await _auth.isDeviceSupported();

      if (!isSupported) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Biometrics not available on this device!"),
          ),
        );
        return;
      }

      // 🌟 Fixed: Removed undefined 'options' parameter to resolve compilation error
      bool didAuthenticate = await _auth.authenticate(
        localizedReason:
            'Please authenticate with your fingerprint or face to change UPI ID',
      );

      if (didAuthenticate && mounted) {
        setState(() {
          _isUpiLocked = false; // అన్‌లాక్ అవుతుంది
          _upiController.clear(); // కొత్తది ఎంటర్ చేయడానికి క్లియర్ అవుతుంది
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "UPI ID unlocked for editing. Please enter a reason below!",
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint("Auth error: $e");
    }
  }

  Future<void> _pickImage(bool isPan) async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      setState(() {
        if (isPan) {
          _panImage = File(pickedFile.path);
        } else {
          _aadhaarImage = File(pickedFile.path);
        }
      });
    }
  }

  Future<String> _uploadImageToStorage(File file, String folder) async {
    String fileName =
        "${_currentUid}_${DateTime.now().millisecondsSinceEpoch}.jpg";
    Reference ref = FirebaseStorage.instance
        .ref()
        .child('kyc_docs')
        .child(folder)
        .child(fileName);
    UploadTask uploadTask = ref.putFile(file);
    TaskSnapshot snap = await uploadTask;
    return await snap.ref.getDownloadURL();
  }

  void _submitWithdrawalRequest() async {
    double requestedCoins =
        double.tryParse(_coinsController.text.trim()) ?? 0.0;
    String upi = _upiController.text.trim();
    String reason = _reasonController.text.trim();

    if (requestedCoins < 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Minimum withdrawal is 1,000 Coins (₹10)!"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    if (requestedCoins > widget.currentCoins) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Cannot withdraw more than your balance (${widget.currentCoins.toInt()} Coins)!",
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    if (upi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter your UPI ID!"),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // 🌟 ఒకవేళ యూజర్ UPI మార్చి ఉంటే రీజన్ కచ్చితంగా అడగాలి
    if (_hasExistingUpi && !_isUpiLocked && reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please provide a reason (Note) for changing your UPI ID!",
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (!widget.isDocVerified) {
      if (_panController.text.trim().isEmpty ||
          _aadhaarController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Please fill PAN and Aadhaar Card numbers!"),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      if (_aadhaarController.text.trim().length != 12) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Aadhaar Number must be exactly 12 digits!"),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      if (_panImage == null || _aadhaarImage == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Please upload photos of both PAN Card & Aadhaar Card!",
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    if (!_isAgreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please agree to the terms and TDS deductions!"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    final String username =
        FirebaseAuth.instance.currentUser?.displayName ?? 'A user';

    double grossInr = requestedCoins / 100;
    double platformFee = grossInr * 0.05;
    double tds = grossInr * 0.10;
    double netInr = grossInr - platformFee - tds;

    try {
      String panUrl = "";
      String aadhaarUrl = "";

      if (!widget.isDocVerified) {
        panUrl = await _uploadImageToStorage(_panImage!, 'pan_cards');
        aadhaarUrl = await _uploadImageToStorage(
          _aadhaarImage!,
          'aadhaar_cards',
        );
      }

      // 1. యూజర్ బ్యాలెన్స్ అప్డేట్ మరియు UPI సేవ్ చేయడం
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .update({
            'coins': FieldValue.increment(-requestedCoins),
            'upiId': upi,
          });

      // 2. విత్డ్రాల్ రిక్వెస్ట్ సబ్మిట్ చేయడం
      await FirebaseFirestore.instance.collection('withdrawals').add({
        'uid': _currentUid,
        'coinsWithdrawn': requestedCoins,
        'grossInr': grossInr,
        'tdsDeducted': tds,
        'platformFee': platformFee,
        'netInr': netInr,
        'upiId': upi,
        'reasonForChange': reason.isNotEmpty ? reason : 'Standard Withdrawal',
        'isDocVerifiedUser': widget.isDocVerified,
        if (!widget.isDocVerified)
          'panNumber': _panController.text.trim().toUpperCase(),
        if (!widget.isDocVerified)
          'aadhaarNumber': _aadhaarController.text.trim(),
        if (!widget.isDocVerified) 'panImageUrl': panUrl,
        if (!widget.isDocVerified) 'aadhaarImageUrl': aadhaarUrl,
        'status': 'Pending',
        'timestamp': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUid)
          .collection('transactions')
          .add({
            'title': 'Withdrawal Request',
            'amount': requestedCoins,
            'isCredit': false,
            'type': 'withdrawal',
            'timestamp': FieldValue.serverTimestamp(),
          });

      // 3. అడ్మిన్ కి నోటిఫికేషన్
      FcmSenderService.sendNotificationToTopic(
        topic: 'admin_alerts',
        title: "New Withdrawal Request 💸",
        body: "$username requested ₹${netInr.toStringAsFixed(2)} to UPI: $upi",
      );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            "Request Submitted! ✅",
            textAlign: TextAlign.center,
          ),
          content: Text(
            "Your withdrawal request for ₹${netInr.toStringAsFixed(2)} has been submitted for Admin Verification. Amount will be credited upon approval.",
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text("OK"),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to submit request! Please try again."),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  void dispose() {
    _coinsController.dispose();
    _upiController.dispose();
    _reasonController.dispose();
    _panController.dispose();
    _aadhaarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    double grossInr = _enteredCoins / 100;
    double platformFee = grossInr * 0.05;
    double tds = grossInr * 0.10;
    double netInr = grossInr - platformFee - tds;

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
          "Withdraw Funds 💸",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isProcessing
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🪙 బ్యాలెన్స్ కార్డ్
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade900 : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.amber.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 🌟 Fixed: Replaced 'between' with 'spaceBetween'
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Withdrawal Amount",
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: textColor,
                              ),
                            ),
                            Text(
                              "Wallet: ${widget.currentCoins.toInt()} 🪙",
                              style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        TextField(
                          controller: _coinsController,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber,
                          ),
                          decoration: InputDecoration(
                            labelText: "Enter Coins (Min 1000)",
                            prefixIcon: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Text("🪙", style: TextStyle(fontSize: 20)),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onChanged: (val) {
                            setState(() {
                              _enteredCoins = double.tryParse(val) ?? 0.0;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 📊 రియల్‌టైమ్ సమ్మరీ
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade900 : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.blueAccent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "Realtime Summary",
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 15),
                        _buildBreakdownRow(
                          "Selected Coins",
                          "${_enteredCoins.toInt()} 🪙",
                          textColor,
                          isBold: true,
                        ),
                        _buildBreakdownRow(
                          "Conversion Rate",
                          "100 🪙 = ₹1",
                          Colors.grey.shade600,
                        ),
                        _buildBreakdownRow(
                          "Gross INR",
                          "₹${grossInr.toStringAsFixed(2)}",
                          textColor,
                          isBold: true,
                        ),
                        const SizedBox(height: 5),
                        _buildBreakdownRow(
                          "Platform Fee (5%)",
                          "- ₹${platformFee.toStringAsFixed(2)}",
                          Colors.redAccent,
                        ),
                        _buildBreakdownRow(
                          "TDS Deduction (10%)",
                          "- ₹${tds.toStringAsFixed(2)}",
                          Colors.redAccent,
                        ),
                        const Divider(height: 25, thickness: 1.5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Net Receivable Amount",
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            Text(
                              "₹${netInr.toStringAsFixed(2)}",
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 22,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),

                  // 💳 UPI ID Section with Permanent Lock & Biometric Unlock
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Payment Details",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: textColor,
                        ),
                      ),
                      if (_hasExistingUpi)
                        TextButton.icon(
                          onPressed: _authenticateToUnlockUpi,
                          icon: const Icon(Icons.lock_reset, size: 16),
                          label: const Text(
                            "Change UPI (Verify)",
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: _upiController,
                    readOnly: _isUpiLocked,
                    style: TextStyle(color: textColor),
                    decoration: InputDecoration(
                      labelText: "UPI ID (e.g., name@ybl)",
                      prefixIcon: const Icon(
                        Icons.payment,
                        color: Colors.blueAccent,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: _isUpiLocked,
                      fillColor: _isUpiLocked
                          ? (isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade200)
                          : null,
                    ),
                  ),
                  if (_isUpiLocked)
                    const Padding(
                      padding: EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        "🔒 UPI ID is locked securely. Tap 'Change UPI' to verify biometrics.",
                        style: TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                    ),
                  const SizedBox(height: 20),

                  // 📝 Reason Box (UPI మార్చాలనుకుంటే రీజన్ రాయడానికి)
                  if (!_isUpiLocked) ...[
                    Text(
                      "Reason / Note for UPI Change",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _reasonController,
                      maxLines: 2,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        hintText: "Why are you changing your UPI ID?",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 🪪 KYC సెక్షన్
                  if (widget.isDocVerified)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified, color: Colors.green, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "Your KYC is Verified ✅\nNo need to upload documents again.",
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Text(
                      "KYC Verification (One Time)",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 15),

                    TextField(
                      controller: _panController,
                      style: TextStyle(color: textColor),
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: "PAN Card Number",
                        prefixIcon: const Icon(
                          Icons.credit_card,
                          color: Colors.orangeAccent,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),

                    TextField(
                      controller: _aadhaarController,
                      style: TextStyle(color: textColor),
                      keyboardType: TextInputType.number,
                      maxLength: 12,
                      decoration: InputDecoration(
                        counterText: "",
                        labelText: "[Aadhaar Redacted]",
                        prefixIcon: const Icon(
                          Icons.fingerprint,
                          color: Colors.green,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Text(
                      "Upload KYC Documents Photo",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pickImage(true),
                            child: Container(
                              height: 100,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.grey.shade900
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.orange.withValues(alpha: 0.5),
                                ),
                              ),
                              child: _panImage != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.file(
                                        _panImage!,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_a_photo_rounded,
                                          color: Colors.orange,
                                        ),
                                        SizedBox(height: 5),
                                        Text(
                                          "PAN Photo 📷",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pickImage(false),
                            child: Container(
                              height: 100,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.grey.shade900
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.green.withValues(alpha: 0.5),
                                ),
                              ),
                              child: _aadhaarImage != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.file(
                                        _aadhaarImage!,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_a_photo_rounded,
                                          color: Colors.green,
                                        ),
                                        SizedBox(height: 5),
                                        Text(
                                          "[Aadhaar Redacted] Photo 📷",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 25),

                  // ☑️ టర్మ్స్ అండ్ కండిషన్స్ చెక్‌బాక్స్
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _isAgreed,
                        activeColor: Colors.blueAccent,
                        onChanged: (val) => setState(() => _isAgreed = val!),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            "I confirm my details and agree to the 10% TDS deduction and 5% platform handling fee. I understand this request goes for admin verification.",
                            style: TextStyle(
                              fontSize: 13,
                              color: textColor,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),

                  // 🚀 సబ్మిట్ బటన్
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: _isProcessing
                          ? null
                          : _submitWithdrawalRequest,
                      child: const Text(
                        "Submit Request for Verification & Payment",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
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

  Widget _buildBreakdownRow(
    String title,
    String value,
    Color color, {
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
