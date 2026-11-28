import 'package:flutter/services.dart' show appFlavor;

/// Which edition this build is, decided at build time:
///
///   ads (free, with ads):  flutter build apk --flavor ads
///   pro (no ads):          flutter build apk --flavor pro
///
/// `--dart-define=ADS=false` also turns ads off (handy for `flutter test`).
/// Both inputs are compile-time constants, so the Dart compiler drops all ad
/// code from the pro build.
const bool kAdsEnabled =
    appFlavor != 'pro' && bool.fromEnvironment('ADS', defaultValue: true);

const String kAppName = kAdsEnabled
    ? 'CGPA Predictor BD'
    : 'CGPA Predictor BD Pro';

const String kEditionLabel = kAdsEnabled
    ? 'Free, ad-supported'
    : 'Pro · No ads';
