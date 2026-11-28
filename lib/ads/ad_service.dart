import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../app/edition.dart';

/// Ad unit IDs. These are Google's public TEST ids — replace them with your
/// own AdMob ids (and the app id in AndroidManifest.xml / Info.plist) before release.
abstract final class AdIds {
  static String get banner => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/2435281174'
      : 'ca-app-pub-3940256099942544/9214589741';

  static String get interstitial => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/4411468910'
      : 'ca-app-pub-3940256099942544/1033173712';
}

abstract final class AdService {
  /// False in the pro edition: no consent form, no SDK start, no ad requests,
  /// so the banner slot stays empty and interstitials never load.
  static bool get supported =>
      kAdsEnabled && !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// True once consent is resolved and the SDK is ready to request ads.
  static final ValueNotifier<bool> ready = ValueNotifier(false);

  static InterstitialAd? _interstitial;
  static DateTime? _lastInterstitial;
  static const _interstitialGap = Duration(minutes: 3);

  /// Asks for consent where required (UMP), then starts the SDK.
  static Future<void> init() async {
    if (!supported) return;
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!done.isCompleted) done.complete();
      }),
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    if (!await ConsentInformation.instance.canRequestAds()) return;
    await MobileAds.instance.initialize();
    ready.value = true;
    _loadInterstitial();
  }

  static void _loadInterstitial() {
    if (!ready.value) return;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  /// Shows an interstitial at a natural break, at most once every 3 minutes.
  static void maybeShowInterstitial() {
    final ad = _interstitial;
    if (ad == null) return;
    final last = _lastInterstitial;
    if (last != null && DateTime.now().difference(last) < _interstitialGap) {
      return;
    }
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitial = null;
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _interstitial = null;
        _loadInterstitial();
      },
    );
    _lastInterstitial = DateTime.now();
    ad.show();
  }
}

/// Adaptive banner that sits quietly above the navigation bar.
/// Takes no space until an ad has actually loaded.
class BannerAdSlot extends StatefulWidget {
  const BannerAdSlot({super.key});

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void initState() {
    super.initState();
    AdService.ready.addListener(_load);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = MediaQuery.sizeOf(context).width.truncate();
    if (w != _width) {
      _width = w;
      _load();
    }
  }

  Future<void> _load() async {
    if (!AdService.ready.value || _width == null) return;
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(_width!);
    if (size == null || !mounted) return;
    await _ad?.dispose();
    _loaded = false;
    _ad = BannerAd(
      adUnitId: AdIds.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    AdService.ready.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      height: ad.size.height.toDouble(),
      alignment: Alignment.center,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: AdWidget(ad: ad),
    );
  }
}
