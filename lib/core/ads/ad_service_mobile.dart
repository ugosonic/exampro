import 'dart:async';
import 'dart:io';

import 'package:citizentest/core/ads/ad_contract.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

AdService createAdService() => MobileAdService();

class MobileAdService implements AdService {
  static const _androidTestInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const _iosTestInterstitial = 'ca-app-pub-3940256099942544/4411468910';

  static const _androidInterstitialId = String.fromEnvironment(
    'ADMOB_ANDROID_INTERSTITIAL_ID',
    defaultValue: _androidTestInterstitial,
  );
  static const _iosInterstitialId = String.fromEnvironment(
    'ADMOB_IOS_INTERSTITIAL_ID',
    defaultValue: _iosTestInterstitial,
  );

  InterstitialAd? _interstitial;
  Completer<void>? _loadCompleter;
  bool _initialized = false;
  bool _initializing = false;
  bool _showing = false;

  bool get _supported => Platform.isAndroid || Platform.isIOS;
  String get _adUnitId =>
      Platform.isAndroid ? _androidInterstitialId : _iosInterstitialId;

  @override
  Future<void> initialize() async {
    if (!_supported || _initialized || _initializing) return;
    _initializing = true;
    try {
      await _updateConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _initialized = true;
      await _loadInterstitial();
    } finally {
      _initializing = false;
    }
  }

  Future<void> _updateConsent() async {
    final update = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        ConsentForm.loadAndShowConsentFormIfRequired((_) {
          if (!update.isCompleted) update.complete();
        });
      },
      (_) {
        if (!update.isCompleted) update.complete();
      },
    );
    await update.future.timeout(const Duration(seconds: 10), onTimeout: () {});
  }

  Future<void> _loadInterstitial() async {
    if (!_supported || !_initialized || _interstitial != null) return;
    if (_loadCompleter != null) return _loadCompleter!.future;

    final completer = Completer<void>();
    _loadCompleter = completer;
    InterstitialAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          if (!completer.isCompleted) completer.complete();
          _loadCompleter = null;
        },
        onAdFailedToLoad: (_) {
          if (!completer.isCompleted) completer.complete();
          _loadCompleter = null;
        },
      ),
    );
    return completer.future;
  }

  @override
  Future<bool> showInterstitial(AdPlacement placement) async {
    if (!_supported || _showing) return false;
    if (!_initialized) await initialize();
    if (!_initialized) return false;

    if (_interstitial == null) {
      await _loadInterstitial().timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    }
    final ad = _interstitial;
    if (ad == null) return false;

    _interstitial = null;
    _showing = true;
    final dismissed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        if (!dismissed.isCompleted) dismissed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (failedAd, _) {
        failedAd.dispose();
        if (!dismissed.isCompleted) dismissed.complete(false);
      },
    );
    ad.show();
    final wasShown = await dismissed.future;
    _showing = false;
    unawaited(_loadInterstitial());
    return wasShown;
  }

  @override
  Future<void> showPrivacyOptions() async {
    if (!_supported) return;
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
  }

  @override
  void dispose() {
    _interstitial?.dispose();
    _interstitial = null;
  }
}
