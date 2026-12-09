// lib/widgets/my_native_ad_widget.dart

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_fonts/google_fonts.dart'; // 🌟 NEW: Premium Fonts కోసం

class MyNativeAdWidget extends StatefulWidget {
  const MyNativeAdWidget({super.key});

  @override
  State<MyNativeAdWidget> createState() => _MyNativeAdWidgetState();
}

class _MyNativeAdWidgetState extends State<MyNativeAdWidget> {
  NativeAd? _nativeAd;
  bool _isLoaded = false;

  // 🔴 REAL ID (మీ రియల్ యాడ్స్ వస్తాయి) - పాత లాజిక్ సేఫ్
  final String nativeAdId = 'ca-app-pub-7426724746409466/5274632733';

  @override
  void initState() {
    super.initState();

    _nativeAd = NativeAd(
      adUnitId: nativeAdId,
      factoryId:
          'adFactoryExample', // Android లో MainActivity.java లో దీన్ని సెటప్ చేయాలి
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (mounted) {
            setState(() => _isLoaded = true);
          }
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Native Ad failed to load: $error');
          ad.dispose();
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return _isLoaded
        ? Container(
            height: 330, // కొంచెం హైట్ పెంచాం బాస్
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1C1C1E)
                  : Colors.white, // 🌟 Premium iOS Card Color
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey.withValues(alpha: 0.15),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🌟 Insta-style 'Sponsored' Label
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      top: 12,
                      bottom: 4,
                    ),
                    child: Text(
                      "Sponsored",
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                    ),
                  ),
                  // The Actual Ad Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: AdWidget(ad: _nativeAd!),
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SizedBox(); // యాడ్ లోడ్ అవ్వకపోతే ఖాళీ స్పేస్ చూపిస్తుంది
  }
}
