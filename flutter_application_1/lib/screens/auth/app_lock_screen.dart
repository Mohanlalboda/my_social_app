// lib/screens/auth/app_lock_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'; // 🌟 NEW: kIsWeb కోసం ఇంపోర్ట్ చేశాం
import '../../services/security_service.dart';

class AppLockScreen extends StatefulWidget {
  final Widget child;

  const AppLockScreen({super.key, required this.child});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  bool _isAuthenticated = false;
  bool _isSafeDevice = true;

  @override
  void initState() {
    super.initState();
    _checkSecurityAndAuthenticate();
  }

  Future<void> _checkSecurityAndAuthenticate() async {
    // 🌟 THE FIX: వెబ్ లో ఉంటే (Chrome/Safari) ఈ Security & Fingerprint చెకింగ్ అంతా స్కిప్ అయిపోయి, నేరుగా యాప్ లోకి వెళ్ళిపోతుంది!
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _isSafeDevice = true;
          _isAuthenticated = true;
        });
      }
      return; // ఇక్కడితో ఆగిపోయి కింద ఉన్న మొబైల్ కోడ్ రన్ అవ్వదు
    }

    // 1. (మొబైల్ అయితేనే) ముందు ఫోన్ సేఫ్ గా ఉందో లేదో (Rooted/VPN) చెక్ చేస్తాం.
    bool isSafe = await SecurityService.isDeviceSafe();
    if (!isSafe) {
      if (mounted) setState(() => _isSafeDevice = false);
      return;
    }

    // 2. (మొబైల్ అయితేనే) ఫింగర్ ప్రింట్ లేదా పిన్ తో లాక్ ఓపెన్ చేయాలి
    bool authSuccess = await SecurityService.authenticateWithBiometrics();

    if (authSuccess && mounted) {
      setState(() {
        _isAuthenticated = true; // లాక్ ఓపెన్ చేస్తేనే లోపలికి వెళ్తుంది
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // హ్యాక్ చేసిన ఫోన్ లేదా VPN వాడితే ఈ వార్నింగ్ వస్తుంది
    if (!_isSafeDevice) {
      return Scaffold(
        backgroundColor: Colors.redAccent,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.gpp_bad_rounded, size: 80, color: Colors.white),
              const SizedBox(height: 20),
              const Text(
                "Security Alert!",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  "This device is rooted, an emulator, or you are using a VPN. For security reasons, the MyBanjara app will not work here. Please turn off the VPN and open the app again.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () => SystemNavigator.pop(), // యాప్ క్లోజ్ అవుతుంది
                child: const Text(
                  "Exit App",
                  style: TextStyle(color: Colors.black),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ఆథెంటికేషన్ సక్సెస్ అయితే అసలైన యాప్ స్క్రీన్ (child) కనిపిస్తుంది
    if (_isAuthenticated) {
      return widget.child;
    }

    // ఆథెంటికేట్ అవ్వకపోతే (లేదా క్యాన్సిల్ చేస్తే) లాక్ స్క్రీన్ కనిపిస్తూనే ఉంటుంది
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.lock_shield_fill,
              size: 80,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
            const SizedBox(height: 20),
            Text(
              "App Locked",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              icon: const Icon(Icons.fingerprint, size: 28),
              label: const Text("Unlock App"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed:
                  _checkSecurityAndAuthenticate, // మళ్ళీ లాక్ స్క్రీన్ ట్రిగ్గర్ చేయడానికి
            ),
          ],
        ),
      ),
    );
  }
}
