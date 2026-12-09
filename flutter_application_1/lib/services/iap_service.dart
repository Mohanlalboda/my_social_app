// lib/services/iap_service.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class IAPService {
  static final IAPService _instance = IAPService._internal();
  factory IAPService() => _instance;
  IAPService._internal();

  final InAppPurchase _iap = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;

  bool isAvailable = false;
  List<ProductDetails> products = [];

  // మీ Google Play Console లో క్రియేట్ చేయబోయే Product IDs
  final Set<String> _kProductIds = {
    'coin_pack_10',
    'coin_pack_20',
    'coin_pack_50',
    'coin_pack_100',
    'coin_pack_250',
    'coin_pack_500',
    'premium_bronze',
    'premium_silver',
    'premium_gold',
    'premium_platinum',
  };

  // 🌟 యాప్ ఓపెన్ అవ్వగానే దీన్ని స్టార్ట్ చేయాలి
  void initialize() async {
    isAvailable = await _iap.isAvailable();
    if (!isAvailable) {
      debugPrint("Store is not available currently.");
      return;
    }

    // ప్రొడక్ట్స్ ని గూగుల్ ప్లే నుండి తెచ్చుకోవడం
    ProductDetailsResponse productDetailResponse = await _iap
        .queryProductDetails(_kProductIds);
    if (productDetailResponse.error != null ||
        productDetailResponse.productDetails.isEmpty) {
      debugPrint("Products not found or error loading products.");
      return;
    }
    products = productDetailResponse.productDetails;

    // పేమెంట్ జరుగుతున్నప్పుడు వినడానికి (Listening)
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription.cancel(),
      onError: (error) => debugPrint("IAP Error: $error"),
    );
  }

  // 🌟 కొనడం (Buy) బటన్ నొక్కినప్పుడు కాల్ చేయాల్సిన ఫంక్షన్
  void buyProduct(ProductDetails product) {
    final PurchaseParam purchaseParam = PurchaseParam(productDetails: product);
    _iap.buyConsumable(purchaseParam: purchaseParam, autoConsume: true);
    // Note: సబ్‌స్క్రిప్షన్స్ కి buyNonConsumable వాడాలి, ప్రస్తుతానికి సింపుల్ గా ఉంచాం.
  }

  // 🌟 పేమెంట్ సక్సెస్ అయిందా లేదా ఫెయిల్ అయిందా చెక్ చేసే ఫంక్షన్
  void _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) {
    for (var purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.pending) {
        debugPrint("Payment is Pending...");
      } else {
        if (purchaseDetails.status == PurchaseStatus.error) {
          debugPrint("Payment Failed: ${purchaseDetails.error}");
        } else if (purchaseDetails.status == PurchaseStatus.purchased ||
            purchaseDetails.status == PurchaseStatus.restored) {
          // సక్సెస్! డేటాబేస్ లో కాయిన్స్ యాడ్ చేయడం
          _deliverProductToUser(purchaseDetails);
        }

        if (purchaseDetails.pendingCompletePurchase) {
          _iap.completePurchase(purchaseDetails);
        }
      }
    }
  }

  // 🌟 కాయిన్స్ / ప్రీమియం యాక్టివేట్ చేయడం
  Future<void> _deliverProductToUser(PurchaseDetails purchaseDetails) async {
    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    String productId = purchaseDetails.productID;
    int coinsToAdd = 0;
    String packName = "";

    // ఏ ప్రొడక్ట్ కొన్నారో చెక్ చేయడం
    switch (productId) {
      case 'coin_pack_10':
        coinsToAdd = 1000;
        packName = "1000 Coins";
        break;
      case 'coin_pack_20':
        coinsToAdd = 2200;
        packName = "2200 Coins";
        break;
      case 'coin_pack_50':
        coinsToAdd = 6000;
        packName = "6000 Coins";
        break;
      case 'coin_pack_100':
        coinsToAdd = 13000;
        packName = "13000 Coins";
        break;
      case 'coin_pack_250':
        coinsToAdd = 35000;
        packName = "35000 Coins";
        break;
      case 'coin_pack_500':
        coinsToAdd = 80000;
        packName = "80000 Coins";
        break;
      default:
        break;
    }

    if (coinsToAdd > 0) {
      // 1. కాయిన్స్ ఇవ్వడం
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'coins': FieldValue.increment(coinsToAdd),
      });

      // 2. హిస్టరీ లో సేవ్ చేయడం
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('transactions')
          .add({
            'title': 'Purchased $packName 🛒',
            'amount': coinsToAdd,
            'isCredit': true,
            'type': 'purchase_success',
            'timestamp': FieldValue.serverTimestamp(),
          });
      debugPrint("✅ Product Delivered Successfully!");
    } else if (productId.startsWith('premium_')) {
      // 🌟 Premium Plans Logic
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'isPremium': true,
        'premiumPlan': productId,
        'premiumActivatedAt': FieldValue.serverTimestamp(),
      });
      debugPrint("✅ Premium Plan Activated!");
    }
  }

  void dispose() {
    _subscription.cancel();
  }
}
