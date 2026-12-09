// lib/screens/auth/login_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import 'phone_auth_screen.dart';
import '../../utils/constants.dart';
import '../main_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _login() async {
    String identifier = _identifierController.text.trim();
    String password = _passwordController.text.trim();

    if (identifier.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter details to login."),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      String loginEmail = identifier;

      // ఎంటర్ చేసింది Email కాకపోతే (Username లేదా Phone అయితే)
      if (!identifier.contains('@')) {
        // అది కేవలం నంబర్స్ అయితే మొబైల్ నంబర్ అని ఫిక్స్ అవుతాం
        bool isPhone =
            RegExp(r'^[0-9]+$').hasMatch(identifier) ||
            identifier.startsWith('+');

        String searchQuery = identifier;

        if (isPhone && !identifier.startsWith('+') && identifier.length == 10) {
          searchQuery = '+91$identifier';
        }

        // Firestore లో యూజర్‌నేమ్ లేదా మొబైల్ నంబర్ ఉందో లేదో వెతుకుతున్నాం
        var querySnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where(isPhone ? 'phone' : 'username', isEqualTo: searchQuery)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          // దొరికితే ఆ డాక్యుమెంట్ లో ఉన్న 'email' ని లాగిన్ కోసం తీసుకుంటాం
          loginEmail = querySnapshot.docs.first.data()['email'] ?? '';
        } else {
          throw Exception(
            "No account found with this ${isPhone ? 'mobile number' : 'username'}.",
          );
        }
      }

      // 🔐 ఫైర్‌బేస్ లాగిన్ (Email + Password)
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: loginEmail,
        password: password,
      );

      // 🌟 THE FIX: Device ID లాక్ పూర్తిగా తీసేశాం. ఏ ఫోన్ లో అయినా లాగిన్ అవ్వొచ్చు!

      // సక్సెస్ అయితే మెయిన్ స్క్రీన్ కి వెళ్తాం
      if (mounted) {
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final TextEditingController resetEmailController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          "Reset Password",
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Column(
          children: [
            const SizedBox(height: 8),
            Text(
              "Enter your registered email address to receive a password reset link.",
              style: GoogleFonts.inter(fontSize: 13),
            ),
            const SizedBox(height: 16),
            CupertinoTextField(
              controller: resetEmailController,
              placeholder: "Email Address",
              keyboardType: TextInputType.emailAddress,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: CupertinoColors.systemGrey6,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              String email = resetEmailController.text.trim();
              Navigator.pop(ctx);
              if (email.isNotEmpty) {
                try {
                  await FirebaseAuth.instance.sendPasswordResetEmail(
                    email: email,
                  );
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Password reset link sent to your email! 📧",
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        "Error: ${e.toString().replaceAll('Exception: ', '')}",
                      ),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            },
            child: const Text("Send Link"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color textColor = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) => brandGradient.createShader(
                      Rect.fromLTWH(0, 0, bounds.width, bounds.height),
                    ),
                    child: Text(
                      "MyBanjara",
                      style: GoogleFonts.lobster(
                        fontSize: 55,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 50),

                  // Username/Email/Phone Field
                  TextField(
                    controller: _identifierController,
                    style: GoogleFonts.inter(color: textColor),
                    decoration: InputDecoration(
                      hintText: "Username, Email or Mobile",
                      hintStyle: GoogleFonts.inter(color: Colors.grey.shade500),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1C1C1E)
                          : Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: Icon(
                        CupertinoIcons.person,
                        color: Colors.grey.shade500,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: GoogleFonts.inter(color: textColor),
                    decoration: InputDecoration(
                      hintText: "Password",
                      hintStyle: GoogleFonts.inter(color: Colors.grey.shade500),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1C1C1E)
                          : Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: Icon(
                        CupertinoIcons.lock,
                        color: Colors.grey.shade500,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? CupertinoIcons.eye_slash
                              : CupertinoIcons.eye,
                          color: Colors.grey.shade500,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),

                  // Forgot Password
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _showForgotPasswordDialog,
                      child: Text(
                        "Forgot Password?",
                        style: GoogleFonts.inter(
                          color: Colors.blueAccent,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Login Button
                  GestureDetector(
                    onTap: _isLoading ? null : _login,
                    child: Container(
                      width: double.infinity,
                      height: 55,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: brandGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFFD1D1D,
                            ).withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: _isLoading
                          ? const CupertinoActivityIndicator(
                              color: Colors.white,
                            )
                          : Text(
                              "Log In",
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Sign Up Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Don't have an account? ",
                        style: GoogleFonts.inter(
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PhoneAuthScreen(),
                          ),
                        ),
                        child: ShaderMask(
                          shaderCallback: (bounds) =>
                              brandGradient.createShader(
                                Rect.fromLTWH(
                                  0,
                                  0,
                                  bounds.width,
                                  bounds.height,
                                ),
                              ),
                          child: Text(
                            "Sign Up",
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
