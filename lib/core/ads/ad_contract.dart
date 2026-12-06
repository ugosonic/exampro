enum AdPlacement { beforeTest, afterTest, practiceCheckpoint }

abstract class AdService {
  Future<void> initialize();

  /// Returns true only when an ad was actually displayed and dismissed.
  Future<bool> showInterstitial(AdPlacement placement);

  Future<void> showPrivacyOptions();

  void dispose();
}
