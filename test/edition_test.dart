import 'package:cgpa_predictor_bd/ads/ad_service.dart';
import 'package:cgpa_predictor_bd/app/edition.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run twice: `flutter test` (ads) and `flutter test --dart-define=ADS=false` (pro).
void main() {
  test('edition name matches the ads switch', () {
    expect(
      kAppName,
      kAdsEnabled ? 'CGPA Predictor BD' : 'CGPA Predictor BD Pro',
    );
  });

  test('pro never starts the ad SDK', () async {
    if (kAdsEnabled) return; // only meaningful in the pro build
    expect(AdService.supported, isFalse);
    await AdService.init(); // must be a no-op
    expect(AdService.ready.value, isFalse);
    AdService.maybeShowInterstitial(); // no ad loaded: must not throw
  });
}
