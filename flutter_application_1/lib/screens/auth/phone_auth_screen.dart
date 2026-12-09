// lib/screens/auth/phone_auth_screen.dart

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'; // 🌟 For kIsWeb
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:app_links/app_links.dart'; // 🌟 NEW: For Deep Links (Referral)

import '../../utils/constants.dart';
import '../../services/security_service.dart';
import '../main_screen.dart';
import 'login_screen.dart';

// 🌟 రాండమ్ రిఫరల్ కోడ్ జనరేటర్
String generateUniqueReferralCode() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  Random rnd = Random();
  String randomStr = String.fromCharCodes(
    Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
  );
  return 'MB-$randomStr';
}

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});

  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  // Controllers
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _referralController = TextEditingController();

  // State Variables
  bool _isLoading = false;
  bool _isOtpSent = false;
  bool _isPhoneVerified = false;

  bool _isOver18 = false;
  bool _isAgreedToTerms = false;
  bool _obscurePassword = true;

  String _verificationId = "";

  // 🌟 Deep Links Variables
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initDeepLinks(); // 🌟 యాప్ ఓపెన్ అవ్వగానే లింక్ చెక్ చేస్తుంది!
  }

  // ==========================================
  // 🔗 DEEP LINKS LOGIC (AUTO REFERRAL)
  // ==========================================
  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    // 1. ఒకవేళ యాప్ పూర్తిగా క్లోజ్ అయ్యి ఉండి, లింక్ నొక్కితే
    try {
      final Uri? initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _extractReferralCode(initialUri);
      }
    } catch (e) {
      debugPrint("Failed to get initial link: $e");
    }

    // 2. ఒకవేళ యాప్ బ్యాక్‌గ్రౌండ్ లో ఉండి, లింక్ నొక్కితే
    _linkSubscription = _appLinks.uriLinkStream.listen((Uri? uri) {
      if (uri != null) {
        _extractReferralCode(uri);
      }
    });
  }

  // 🌟 లింక్ నుండి రిఫరల్ కోడ్ లాగడం
  void _extractReferralCode(Uri uri) {
    // లింక్ https://mybanjara.app/invite?ref=MB-123456 లా ఉంటే..
    if (uri.queryParameters.containsKey('ref')) {
      String? refCode = uri.queryParameters['ref'];
      if (refCode != null && refCode.isNotEmpty) {
        if (mounted) {
          setState(() {
            _referralController.text =
                refCode; // ఆటోమెటిక్ గా పేస్ట్ అయిపోతుంది!
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Referral Code Applied Automatically! 🎁"),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _passwordController.dispose();
    _referralController.dispose();
    _linkSubscription?.cancel(); // 🌟 మెమొరీ లీక్ అవ్వకుండా క్యాన్సిల్ చేయాలి
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  // 🌟 Date Picker for DOB
  Future<void> _selectDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000, 1, 1),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.blueAccent,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dobController.text = "${picked.day}/${picked.month}/${picked.year}";
      });
    }
  }

  // ==========================================
  // 📱 STEP 1: PHONE VERIFICATION LOGIC
  // ==========================================
  Future<void> _sendPhoneOtp() async {
    String phone = _phoneController.text.trim();
    if (phone.isEmpty || phone.length < 10) {
      _showError("Enter a valid 10-digit mobile number!");
      return;
    }
    setState(() => _isLoading = true);
    String formattedPhone = "+91$phone";

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: formattedPhone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await _signInWithCredential(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showError(e.message ?? "Verification failed.");
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isOtpSent = true;
          _verificationId = verificationId;
        });
        _showSuccess("OTP sent successfully! 📲");
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
    );
  }

  Future<void> _verifyPhoneOtp() async {
    String otp = _otpController.text.trim();
    if (otp.length != 6) {
      _showError("Please enter a valid 6-digit OTP.");
      return;
    }
    setState(() => _isLoading = true);
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId,
        smsCode: otp,
      );
      await _signInWithCredential(credential);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError("Invalid OTP! Please try again.");
    }
  }

  Future<void> _signInWithCredential(PhoneAuthCredential credential) async {
    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential);
      User? user = userCredential.user;

      if (user == null) throw Exception("User not found");

      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (userDoc.exists) {
        await FirebaseAuth.instance.signOut();
        setState(() => _isLoading = false);
        _showError("Account already exists! Please log in instead.");
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      } else {
        setState(() {
          _isLoading = false;
          _isPhoneVerified = true;
        });
        _showSuccess("Mobile Verified! ✅ Now fill your details.");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError("Failed to verify. Try again.");
    }
  }

  // ==========================================
  // 👤 STEP 2: FINAL ACCOUNT CREATION LOGIC
  // ==========================================
  Future<void> _createAccount() async {
    String email = _emailController.text.trim();

    if (_usernameController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _dobController.text.isEmpty ||
        email.isEmpty) {
      _showError("Please fill all required fields! ⚠️");
      return;
    }
    if (!email.contains('@')) {
      _showError("Please enter a valid Email ID!");
      return;
    }
    if (!_isOver18 || !_isAgreedToTerms) {
      _showError("You must agree to the Terms and confirm your age! ⚖️");
      return;
    }

    setState(() => _isLoading = true);

    try {
      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) throw Exception("Authentication Error");

      // 🌟 THE FIX: Web బ్రౌజర్‌లో ఎర్రర్ రాకుండా ఉండటానికి లాజిక్
      String deviceId = "web_browser_device";
      if (!kIsWeb) {
        deviceId = await SecurityService.getDeviceId();
      }

      String enteredReferralCode = _referralController.text.trim();
      String? inviterUid;

      // ఫైర్‌బేస్ లో ఈ ఈమెయిల్ తో వేరే ఎవరైనా ఉన్నారా అని చెక్ చేయడం
      var emailCheck = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .get();
      if (emailCheck.docs.isNotEmpty) {
        throw Exception("This Email ID is already registered! Use another.");
      }

      // యూజర్‌నేమ్ చెకింగ్
      var usernameCheck = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: _usernameController.text.trim())
          .get();
      if (usernameCheck.docs.isNotEmpty) {
        throw Exception("This Username is already taken! Choose another.");
      }

      // రిఫరల్ కోడ్ చెకింగ్
      if (enteredReferralCode.isNotEmpty) {
        var refQuery = await FirebaseFirestore.instance
            .collection('users')
            .where('referralCode', isEqualTo: enteredReferralCode)
            .limit(1)
            .get();
        if (refQuery.docs.isNotEmpty) {
          inviterUid = refQuery.docs.first.id;
        } else {
          throw Exception("Invalid Referral Code!");
        }
      }

      try {
        await currentUser.verifyBeforeUpdateEmail(email);
      } catch (e) {
        if (e.toString().contains('email-already-in-use')) {
          throw Exception("Email is already used by another Firebase account.");
        }
        debugPrint("Email Update warning: $e");
      }

      await currentUser.updatePassword(_passwordController.text.trim());

      String myReferralCode = generateUniqueReferralCode();
      String phoneOnly = _phoneController.text.trim();

      // 🌟 1. కొత్త యూజర్ డేటా సేవ్ చేయడం (వెల్కమ్ బోనస్ 50 కాయిన్స్ తో సహా)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .set({
            'uid': currentUser.uid,
            'username': _usernameController.text.trim(),
            'email': email,
            'phone': "+91$phoneOnly",
            'dob': _dobController.text.trim(),
            'referralCode': myReferralCode,
            'device_id': deviceId,
            'profilePic': '',
            'followers': [],
            'following': [],
            'bio': '',
            'isAgeVerified18': _isOver18,
            'agreedToTerms': _isAgreedToTerms,
            'coins': 50.0, // 🌟 కొత్త యూజర్‌కి డైరెక్ట్ గా 50 కాయిన్స్
            'timestamp': FieldValue.serverTimestamp(),
          });

      // 🌟 2. హిస్టరీ మరియు రిఫరల్ లాజిక్ కోసం Batch క్రియేట్ చేయడం
      WriteBatch batch = FirebaseFirestore.instance.batch();

      // కొత్త యూజర్ హిస్టరీలో 50 కాయిన్స్ రికార్డ్ రాయడం
      DocumentReference newUserTxRef = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('transactions')
          .doc();

      batch.set(newUserTxRef, {
        'title': 'Welcome Bonus 🎁',
        'description': 'Received 50 coins for joining MyBanjara.',
        'amount': 50.0,
        'type': 'credit',
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 🌟 3. ఎవరైనా రిఫర్ చేసి ఉంటే, వాళ్ళకి 100 కాయిన్స్ & హిస్టరీ యాడ్ చేయడం
      if (inviterUid != null) {
        DocumentReference inviterRef = FirebaseFirestore.instance
            .collection('users')
            .doc(inviterUid);

        batch.update(inviterRef, {'coins': FieldValue.increment(100.0)});

        DocumentReference inviterTxRef = inviterRef
            .collection('transactions')
            .doc();
        batch.set(inviterTxRef, {
          'title': 'Referral Bonus 🤝',
          'description':
              '${_usernameController.text.trim()} used your referral code.',
          'amount': 100.0,
          'type': 'credit',
          'timestamp': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      _showSuccess("Account Created Successfully! 🎉");

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (route) => false,
      );
    } catch (e) {
      _showError(e.toString().replaceAll('Exception: ', ''));
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // 🎨 UI BUILDER
  // ==========================================
  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          "Create Account",
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Complete steps to register.",
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 📱 1. MOBILE SECTION
                    _buildSectionHeader(
                      "1. Mobile Verification",
                      _isPhoneVerified,
                    ),
                    const SizedBox(height: 10),
                    if (!_isPhoneVerified) ...[
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.number,
                        maxLength: 10,
                        readOnly: _isOtpSent,
                        decoration: _inputDeco(
                          "Mobile Number",
                          CupertinoIcons.device_phone_portrait,
                          isDark,
                        ),
                      ),
                      if (_isOtpSent) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          decoration: _inputDeco(
                            "Enter 6-digit OTP",
                            CupertinoIcons.lock_shield,
                            isDark,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      _buildActionButton(
                        label: _isOtpSent ? "Verify OTP" : "Send OTP",
                        onTap: _isOtpSent ? _verifyPhoneOtp : _sendPhoneOtp,
                      ),
                    ] else
                      _buildVerifiedBox("+91 ${_phoneController.text}"),

                    const SizedBox(height: 30),

                    // 👤 2. USER DETAILS SECTION
                    Opacity(
                      opacity: _isPhoneVerified ? 1.0 : 0.4,
                      child: IgnorePointer(
                        ignoring: !_isPhoneVerified,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionHeader("2. Profile Details", false),
                            const SizedBox(height: 10),

                            TextField(
                              controller: _usernameController,
                              decoration: _inputDeco(
                                "Choose Username",
                                CupertinoIcons.person,
                                isDark,
                              ),
                            ),
                            const SizedBox(height: 15),

                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: _inputDeco(
                                "Email Address",
                                CupertinoIcons.mail,
                                isDark,
                              ),
                            ),
                            const SizedBox(height: 15),

                            TextField(
                              controller: _dobController,
                              readOnly: true,
                              onTap: () => _selectDate(context),
                              decoration: _inputDeco(
                                "Date of Birth (DD/MM/YYYY)",
                                CupertinoIcons.calendar,
                                isDark,
                              ),
                            ),
                            const SizedBox(height: 15),

                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                hintText: "Create Password",
                                filled: true,
                                fillColor: isDark
                                    ? const Color(0xFF1C1C1E)
                                    : Colors.grey.shade100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                                prefixIcon: const Icon(CupertinoIcons.lock),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? CupertinoIcons.eye_slash
                                        : CupertinoIcons.eye,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 15),

                            // 🌟 Referral Code Box
                            TextField(
                              controller: _referralController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: _inputDeco(
                                "Referral Code (Optional)",
                                CupertinoIcons.gift,
                                isDark,
                              ),
                            ),
                            const SizedBox(height: 15),

                            CheckboxListTile(
                              value: _isOver18,
                              onChanged: (val) =>
                                  setState(() => _isOver18 = val!),
                              title: const Text(
                                "I am 18 years of age or older.",
                                style: TextStyle(fontSize: 13),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                            ),
                            CheckboxListTile(
                              value: _isAgreedToTerms,
                              onChanged: (val) =>
                                  setState(() => _isAgreedToTerms = val!),
                              title: const Text(
                                "I agree to the Terms & Privacy Policy.",
                                style: TextStyle(fontSize: 13),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                            ),
                            const SizedBox(height: 30),

                            GestureDetector(
                              onTap: _createAccount,
                              child: Container(
                                width: double.infinity,
                                height: 55,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: brandGradient,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Text(
                                  "Create Account 🚀",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isVerified) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (isVerified) const Icon(Icons.check_circle, color: Colors.green),
      ],
    );
  }

  InputDecoration _inputDeco(String hint, IconData icon, bool isDark) {
    return InputDecoration(
      counterText: "",
      hintText: hint,
      filled: true,
      fillColor: isDark ? const Color(0xFF1C1C1E) : Colors.grey.shade100,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      prefixIcon: Icon(icon, color: Colors.blueAccent),
    );
  }

  Widget _buildActionButton({
    required String label,
    required VoidCallback onTap,
    Color? color,
    IconData? icon,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color ?? Colors.blueAccent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: icon != null
            ? Icon(icon, color: Colors.white)
            : const SizedBox.shrink(),
        label: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        onPressed: onTap,
      ),
    );
  }

  Widget _buildVerifiedBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified, color: Colors.green),
          const SizedBox(width: 10),
          Text(
            text,
            style: const TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
