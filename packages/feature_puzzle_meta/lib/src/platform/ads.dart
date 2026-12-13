// 광고: 스테이지 완성 후 전면 광고 1회(실패 시에는 없음) + 스테이지 플레이 화면 아래 배너.
// 광고 제거 구매자는 둘 다 없다.
// 보상형 광고: 하트 1개를 받는 선택 광고 (하루 1번). 사용자가 고를 때만 보여 주므로 광고 제거 구매자도 쓸 수 있다.
// (bloom_wave 에서 옮겨 옴, 2026-12-12. 광고 단위 ID 는 앱마다 [AdUnits] 로 넘긴다)
// 광고 길이(약 15~30초)는 광고 네트워크가 정한다.
// 모바일은 AdMob(google_mobile_ads), 웹·데스크톱(개발용)은 화면 안의 가짜 광고로 흐름만 확인한다.
//
// 출시 전 할 일: AdMob 콘솔에서 앱/광고 단위를 만들고 앱의 main.dart 에서 넘기는 [AdUnits] 와
// android/app/src/main/AndroidManifest.xml 의 APPLICATION_ID 를 실제 값으로 바꾼다.
// [AdUnits.test] 는 Google이 공개한 테스트 ID 라서 실제 수익이 나지 않는다.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// 앱별 AdMob 광고 단위 ID
class AdUnits {
  const AdUnits({
    required this.interstitialAndroid,
    required this.interstitialIos,
    required this.bannerAndroid,
    required this.bannerIos,
    required this.rewardedAndroid,
    required this.rewardedIos,
  });
  final String interstitialAndroid, interstitialIos;
  final String bannerAndroid, bannerIos;
  final String rewardedAndroid, rewardedIos;

  /// Google 테스트 광고 단위 (실제 수익 없음)
  static const test = AdUnits(
    interstitialAndroid: 'ca-app-pub-3940256099942544/1033173712',
    interstitialIos: 'ca-app-pub-3940256099942544/4411468910',
    bannerAndroid: 'ca-app-pub-3940256099942544/9214589741',
    bannerIos: 'ca-app-pub-3940256099942544/2435281174',
    rewardedAndroid: 'ca-app-pub-3940256099942544/5224354917',
    rewardedIos: 'ca-app-pub-3940256099942544/1712485313',
  );
}

class AdConfig {
  /// 배너를 받기 전·받지 못했을 때 자리를 비워 두는 높이(dp). 배너가 들어와도 판이 밀리지 않게 한다
  static const bannerReserve = 50.0;

  /// 몇 스테이지마다 광고를 보여 줄지 (1 = 매 스테이지)
  static const every = 1;
}

/// 보상형 광고가 닫힌 뒤 보상 콜백을 더 기다리는 시간 ([rewardGraceTick] × [rewardGraceTicks] = 1.5초)
const rewardGraceTick = Duration(milliseconds: 100);
const rewardGraceTicks = 15;

abstract class AdProvider {
  Future<void> init();

  /// 전면 광고를 보여 주고 닫히면 끝난다. 실패해도 게임은 계속된다
  Future<void> showInterstitial();

  /// 게임 화면 아래 배너 위젯 (광고를 붙일 수 없으면 null)
  Widget? banner();

  /// 보상형 광고를 보여 준다. 끝까지 봐서 보상을 받으면 true (못 받거나 실패하면 false)
  Future<bool> showRewarded();
}

class AdMobProvider implements AdProvider {
  AdMobProvider(this.units);
  final AdUnits units;
  InterstitialAd? _ad;

  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget? banner() => AdMobBanner(
    unitId: _ios ? units.bannerIos : units.bannerAndroid,
  );

  String get _unit =>
      _ios ? units.interstitialIos : units.interstitialAndroid;

  @override
  Future<void> init() async {
    try {
      await MobileAds.instance.initialize();
      unawaited(_prepare());
    } catch (_) {
      // 광고 SDK 실패는 게임에 영향을 주지 않는다
    }
  }

  Future<void> _prepare() {
    final done = Completer<void>();
    try {
      InterstitialAd.load(
        adUnitId: _unit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _ad = ad;
            if (!done.isCompleted) done.complete();
          },
          onAdFailedToLoad: (_) {
            _ad = null;
            if (!done.isCompleted) done.complete();
          },
        ),
      );
    } catch (_) {
      if (!done.isCompleted) done.complete();
    }
    return done.future.timeout(const Duration(seconds: 8), onTimeout: () {});
  }

  @override
  Future<void> showInterstitial() async {
    if (_ad == null) await _prepare();
    final ad = _ad;
    if (ad == null) return;
    _ad = null;
    final closed = Completer<void>();
    void finish() {
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        finish();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        finish();
      },
    );
    try {
      await ad.show();
    } catch (_) {
      finish();
    }
    await closed.future.timeout(const Duration(seconds: 60), onTimeout: () {});
    unawaited(_prepare()); // 다음 광고 미리 받기
  }

  String get _rewardedUnit =>
      _ios ? units.rewardedIos : units.rewardedAndroid;

  @override
  Future<bool> showRewarded() async {
    final loaded = Completer<RewardedAd?>();
    try {
      RewardedAd.load(
        adUnitId: _rewardedUnit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (!loaded.isCompleted) loaded.complete(ad);
          },
          onAdFailedToLoad: (_) {
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
    } catch (_) {
      return false;
    }
    final ad = await loaded.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => null,
    );
    if (ad == null) return false;
    var earned = false;
    final closed = Completer<void>();
    void finish() {
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        finish();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        finish();
      },
    );
    try {
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
    } catch (_) {
      finish();
    }
    await closed.future.timeout(const Duration(minutes: 2), onTimeout: () {});
    // 기기에 따라 보상 콜백(onUserEarnedReward)이 닫힘 콜백보다 늦게 온다 (2026-11-22 실기기:
    // 보상을 받았는데도 채워지지 않음). 닫힌 뒤 잠깐 더 기다렸다가 판정한다
    for (var i = 0; i < rewardGraceTicks && !earned; i++) {
      await Future<void>.delayed(rewardGraceTick);
    }
    return earned;
  }
}

/// 개발용 가짜 광고: 화면을 덮는 패널을 띄운다 (show 는 화면 쪽이 넘겨준다)
class MockAdProvider implements AdProvider {
  MockAdProvider(this.show);
  final Future<void> Function() show;
  int shown = 0;
  @override
  Future<void> init() async {}
  @override
  Widget? banner() => const MockBanner();
  @override
  Future<void> showInterstitial() {
    shown++;
    return show();
  }

  @override
  Future<bool> showRewarded() async {
    shown++;
    await show();
    return true;
  }
}

/// 스테이지 완성 뒤 광고 주기 관리 + 배너
class Ads {
  Ads(this.provider);
  final AdProvider provider;
  int _counter = 0;

  /// 스테이지 플레이 화면 아래 배너. 광고 제거 구매자는 null
  Widget? banner({required bool noAds}) => noAds ? null : provider.banner();

  /// 보상형 광고 (실패는 false)
  Future<bool> rewarded() async {
    try {
      return await provider.showRewarded();
    } catch (_) {
      return false;
    }
  }

  /// 광고 제거 구매자이거나 주기가 아니면 바로 끝난다. 보여 줬으면 true.
  /// [show] 를 주면 주기 대신 그 값을 따른다 (게임이 스테이지 번호로 정할 때)
  Future<bool> afterClear({required bool noAds, bool? show}) async {
    if (noAds) return false;
    if (show != null) {
      if (!show) return false;
    } else {
      _counter++;
      if (_counter % AdConfig.every != 0) return false;
    }
    try {
      await provider.showInterstitial();
    } catch (_) {
      // 광고 실패는 무시
    }
    return true;
  }
}

/// 깬 뒤 전면 광고 규칙 (GameInfo.clearAd 에 넘긴다): 스테이지 번호 끝자리가 3·6·9 일 때만
/// (3, 6, 9, 13, 16, 19, …)
bool clearAdOn369(int stage) => const {3, 6, 9}.contains(stage % 10);

/// AdMob 적응형 고정 배너. 화면 너비에 맞는 크기를 먼저 정해 자리를 잡아 두고, 광고가 들어오면 그 자리에 띄운다.
/// 받지 못해도 자리는 그대로 둔다 (게임 판이 위아래로 흔들리지 않게).
class AdMobBanner extends StatefulWidget {
  const AdMobBanner({super.key, required this.unitId});
  final String unitId;

  @override
  State<AdMobBanner> createState() => _AdMobBannerState();
}

class _AdMobBannerState extends State<AdMobBanner> {
  BannerAd? _ad;
  AdSize? _size;
  bool _loaded = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load(MediaQuery.sizeOf(context).width.truncate());
  }

  Future<void> _load(int width) async {
    try {
      final size =
          await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width) ??
          AdSize.banner;
      if (!mounted) return;
      setState(() => _size = size);
      final ad = BannerAd(
        adUnitId: widget.unitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) setState(() => _ad = null);
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (_) {
      // 광고 실패는 게임에 영향을 주지 않는다
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = _size;
    final ad = _ad;
    return SizedBox(
      key: const ValueKey('banner-ad'),
      width: double.infinity,
      height: size?.height.toDouble() ?? AdConfig.bannerReserve,
      child: _loaded && ad != null && size != null
          ? Center(
              child: SizedBox(
                width: size.width.toDouble(),
                height: size.height.toDouble(),
                child: AdWidget(ad: ad),
              ),
            )
          : null,
    );
  }
}

/// 웹·데스크톱(개발용) 가짜 배너: 같은 자리에 회색 띠
class MockBanner extends StatelessWidget {
  const MockBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('banner-ad'),
    height: AdConfig.bannerReserve,
    width: double.infinity,
    alignment: Alignment.center,
    color: const Color(0xFFDDD6C8),
    child: const Text(
      'Banner ad (test)',
      style: TextStyle(fontSize: 14, color: Color(0xFF7A736A)),
    ),
  );
}
