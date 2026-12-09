// lib/services/security_service.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:safe_device/safe_device.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:vpn_connection_detector/vpn_connection_detector.dart'; // 🌟 VPN Package

class SecurityService {
  static final LocalAuthentication _auth = LocalAuthentication();

  // 1. Biometric Authentication (ఫింగర్‌ప్రింట్ చెక్)
  static Future<bool> authenticateWithBiometrics() async {
    try {
      final bool canAuthenticateWithBiometrics = await _auth.canCheckBiometrics;
      final bool canAuthenticate =
          canAuthenticateWithBiometrics || await _auth.isDeviceSupported();

      // ఫోన్లో ఫింగర్‌ప్రింట్ హార్డ్‌వేర్ లేకపోతే డైరెక్ట్ గా అలో చేసేస్తాం
      if (!canAuthenticate) return true;

      // ఆప్షన్స్ గొడవ లేకుండా, కేవలం రీజన్ మాత్రమే అడుగుతున్నాం.
      return await _auth.authenticate(
        localizedReason: 'Please authenticate to unlock MyBanjara',
      );
    } catch (e) {
      debugPrint("🚨 Biometric Error: $e");
      return false;
    }
  }

  // 2. Anti-Fraud & VPN (రూటెడ్ ఫోన్స్, ఎమ్యులేటర్స్, VPN బ్లాక్ చేయడానికి)
  static Future<bool> isDeviceSafe() async {
    try {
      bool isJailBroken = await SafeDevice.isJailBroken; // రూట్ చెక్
      bool isRealDevice = await SafeDevice.isRealDevice; // ఎమ్యులేటర్ చెక్
      bool isVpnActive =
          await VpnConnectionDetector.isVpnActive(); // 🌟 VPN చెక్

      // సేఫ్ ఫోన్, నిజమైన డివైజ్, మరియు VPN ఆన్ చేయకపోతేనే అలో చేస్తాం!
      return !isJailBroken && isRealDevice && !isVpnActive;
    } catch (e) {
      return false;
    }
  }

  // 3. Unique Device ID (ఫేక్ అకౌంట్స్ ట్రాకింగ్ కోసం)
  static Future<String> getDeviceId() async {
    var deviceInfo = DeviceInfoPlugin();
    if (Platform.isIOS) {
      var iosDeviceInfo = await deviceInfo.iosInfo;
      return iosDeviceInfo.identifierForVendor ?? 'unknown_ios';
    } else if (Platform.isAndroid) {
      var androidDeviceInfo = await deviceInfo.androidInfo;
      return androidDeviceInfo.id; // Unique Android ID
    }
    return 'unknown_device';
  }
}
