class AgoraConfig {
  // యాప్ రన్ అవుతున్న ఫ్లేవర్ ని గెట్ చేయడం
  static const String flavor = String.fromEnvironment(
    'FLAVOR',
    defaultValue: 'dev',
  );

  // 1. App ID లాజిక్
  static String get appId {
    if (flavor == 'prod') {
      // 🌟 Prod ID (Secure - Requires Token)
      return '25906b248dfc49108656b45a01d733ee';
    } else {
      // 🌟 Dev ID (Unsecure - App ID Only for testing)
      return 'e6cb84377d584afe8852fb6ed2e20818';
    }
  }

  // 2. టోకెన్ అవసరమా లేదా అని చెప్పే బూలియన్ (Security Check)
  static bool get isSecureMode {
    // prod అయితే true (టోకెన్ కావాలి), dev అయితే false (టోకెన్ అక్కర్లేదు)
    return flavor == 'prod';
  }
}
