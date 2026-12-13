// 앱 공통 서비스(저장, 광고, 결제, 소리, 진동, 문구)와 루트 위젯 (bloom_wave app.dart 에서 옮겨 옴, 2026-12-12).
// 게임마다 다른 것(이름, 저장 키, 아이템, 문구)은 [GameInfo] 로 넘긴다.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'economy/gold_packs.dart';
import 'economy/items.dart';
import 'economy/skins.dart';
import 'i18n/strings.dart';
import 'platform/ads.dart';
import 'platform/billing.dart';
import 'platform/haptics.dart';
import 'platform/sfx.dart';
import 'save/meta_save.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

/// 게임마다 다른 값
class GameInfo {
  const GameInfo({
    required this.name,
    required this.saveKey,
    required this.items,
    this.ko = const {},
    this.en = const {},
    this.skins = const [],
    this.skinArt,
    this.clearAd,
  });

  /// 앱 이름 (제목·개인정보처리방침)
  final String name;

  /// 저장 키 (shared_preferences)
  final String saveKey;

  /// 이 게임의 아이템 (게임 화면 아래 줄 순서)
  final List<ItemDef> items;

  /// 게임 문구 (패키지 문구에 더한다)
  final Map<String, String> ko, en;

  /// 테마(스킨). 비어 있으면 뽑기·테마 화면이 없다
  final List<SkinDef> skins;

  /// 테마 카드 그림 (뽑기·상점)
  final SkinArt? skinArt;

  /// 이 스테이지를 깬 뒤 전면 광고를 보여 줄까. 없으면 패키지의 주기(AdConfig.every)를 따른다
  final bool Function(int stage)? clearAd;

  bool get hasSkins => skins.isNotEmpty && skinArt != null;
}

class MetaServices extends ChangeNotifier {
  MetaServices({
    required this.info,
    required this.save,
    required this.ads,
    required this.billing,
    required this.sfx,
    required this.haptics,
    math.Random? rng,
    this.version = '1.0.0',
    this.debugTools = kDebugMode,
    DateTime Function()? clock,
  }) : rng = rng ?? math.Random(),
       clock = clock ?? DateTime.now {
    // 골드 구매 지급 (결제가 나중에 끝나도 여기로 온다)
    billing.onConsumable = (productId, orderId) async {
      final pack = goldPackById(productId);
      if (pack == null) return;
      if (await save.grantPurchasedGold(orderId, pack.total) > 0) {
        sfx.coin();
        notifyListeners();
      }
    };
  }

  final GameInfo info;
  final MetaStore save;
  final Ads ads;
  final Billing billing;
  final Sfx sfx;
  final Haptics haptics;

  /// 골드 지급량 같은 무작위 값 (테스트는 시드를 고정한다)
  final math.Random rng;
  final String version;

  /// 디버그 빌드에서만: 홈에서 스테이지 고르기
  final bool debugTools;

  /// 지금 시각 (하트 회복·광고 충전 날짜). 테스트는 시계를 바꿔 끼운다
  final DateTime Function() clock;

  Strings get strings => Strings(
    save.data.settings.lang,
    appName: info.name,
    ko: info.ko,
    en: info.en,
  );
  String t(String key, [Map<String, Object> vars = const {}]) =>
      strings.t(key, vars);

  ItemDef item(String id) => info.items.firstWhere((i) => i.id == id);

  /// 지금 쓰는 테마 (테마가 없는 앱은 null)
  SkinDef? get skin => save.data.skinOf(info.skins);

  /// 설정·골드 등 화면에 보이는 값이 바뀌었을 때
  void changed() => notifyListeners();

  Future<void> updateSettings(Settings s) async {
    await save.updateSettings(s);
    sfx.enabled = s.sound;
    haptics.enabled = s.vibration;
    notifyListeners();
  }

  static MetaServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()!.notifier!;
}

class _Scope extends InheritedNotifier<MetaServices> {
  const _Scope({required MetaServices services, required super.child})
    : super(notifier: services);
}

class MetaApp extends StatelessWidget {
  const MetaApp({
    super.key,
    required this.services,
    required this.home,
    this.navigatorKey,
  });
  final MetaServices services;
  final Widget home;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) => _Scope(
    services: services,
    child: MaterialApp(
      title: services.info.name,
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: C.accent),
        scaffoldBackgroundColor: C.bg,
      ),
      home: home,
    ),
  );
}

bool get _mobile =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 앱 시작 (main 에서 부른다): 저장 불러오기 → 광고·결제·소리 준비 → [home] 으로 시작.
/// 모바일은 AdMob·스토어 결제, 웹·데스크톱(개발용)은 가짜 광고·바로 지급
Future<void> runPuzzleApp({
  required GameInfo info,
  required AdUnits adUnits,
  required Widget home,
  String version = '1.0.0',
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final save = MetaStore(
    PrefsStore(),
    key: info.saveKey,
    itemDefs: info.items,
    skins: info.skins,
  );
  final lang = PlatformDispatcher.instance.locale.languageCode == 'ko'
      ? 'ko'
      : 'en';
  final data = await save.load(lang: lang);
  final navigatorKey = GlobalKey<NavigatorState>();
  final AdProvider provider = _mobile
      ? AdMobProvider(adUnits)
      : MockAdProvider(() => showMockAd(navigatorKey));
  await provider.init();
  final services = MetaServices(
    info: info,
    save: save,
    ads: Ads(provider),
    billing: _mobile ? StoreBilling() : DevBilling(),
    sfx: SynthSfx()..enabled = data.settings.sound,
    haptics: Haptics()..enabled = data.settings.vibration,
    version: version,
  );
  // 결제 결과 듣기 시작 (지난번에 끝나지 않은 골드 결제도 여기서 지급)
  services.billing.start();
  runApp(MetaApp(services: services, home: home, navigatorKey: navigatorKey));
}

/// 웹·데스크톱용 가짜 광고: 화면을 덮고 1초 뒤 닫을 수 있다 (흐름 확인용)
Future<void> showMockAd(GlobalKey<NavigatorState> nav) async {
  final ctx = nav.currentContext;
  if (ctx == null) return;
  await Navigator.of(ctx).push(
    PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (context, _, _) => const _MockAd(),
    ),
  );
}

class _MockAd extends StatefulWidget {
  const _MockAd();
  @override
  State<_MockAd> createState() => _MockAdState();
}

class _MockAdState extends State<_MockAd> {
  bool _canClose = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() => _canClose = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    return PopScope(
      canPop: _canClose,
      child: LogicalCanvas(
        builder: (context, _, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            OverlayPanel(
              key: const ValueKey('overlay-ad'),
              w: 900,
              h: 1400,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Label(app.t('adTest'), size: 64, color: C.inkSoft),
                  const SizedBox(height: 500),
                  PillButton(
                    app.t('adClose'),
                    key: const ValueKey('btn-ad-close'),
                    w: 420,
                    enabled: _canClose,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
