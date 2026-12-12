// 홈: 스테이지 시작 버튼 + 상점·설정 (bloom_wave 홈을 옮겨 옴, 2026-12-12).
// 위쪽에는 하트(왼쪽)와 골드 잔액(오른쪽), 가운데에는 게임이 넘긴 그림. 뒤로 가기는 종료 확인.
// 디버그 빌드에서만 스테이지 번호를 바꿔 바로 해 볼 수 있다 (하트·진행·골드에 영향 없음).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../meta_app.dart';
import '../ui/meta_widgets.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'gacha_screen.dart';
import 'lives_panel.dart';
import 'settings_panel.dart';
import 'shop_screen.dart';

/// 스테이지 화면을 만든다. [debug] 면 하트·진행·골드에 영향 없이 해 본다
typedef StageBuilder = Widget Function(int stage, {bool debug});

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.stageBuilder,
    this.art,
    this.subtitleKey = 'subtitle',
  });
  final StageBuilder stageBuilder;

  /// 제목 아래 그림 (게임마다)
  final Widget? art;
  final String subtitleKey;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _exitDialog = false;
  bool _settings = false;

  /// 하트 패널 (배지를 누르거나 하트 없이 시작하려 할 때)
  bool _lives = false;
  bool _livesEmpty = false;

  /// 디버그: 고른 스테이지 번호 (null 이면 다음 스테이지)
  int? _debugStage;

  void _start(MetaServices app) {
    final debug = _debugStage != null;
    // 하트가 없으면 시작하지 않고 채우기 패널 (시작할 때 1개를 쓰는 것은 스테이지 화면이 한다)
    final lives = app.save.data.lives..settle(app.clock());
    if (!debug && lives.count <= 0) {
      setState(() {
        _lives = true;
        _livesEmpty = true;
      });
      return;
    }
    final n = _debugStage ?? app.save.data.stage;
    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => widget.stageBuilder(n, debug: debug),
            transitionDuration: const Duration(milliseconds: 180),
            transitionsBuilder: (_, a, _, child) =>
                FadeTransition(opacity: a, child: child),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    final stage = _debugStage ?? app.save.data.stage;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() {
          if (_settings) {
            _settings = false;
          } else if (_lives) {
            _lives = false;
          } else {
            _exitDialog = !_exitDialog;
          }
        });
      },
      child: Scaffold(
        body: LogicalCanvas(
          builder: (context, top, bottom) => Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 50,
                top: top + 60,
                child: LivesBadge(
                  key: const ValueKey('home-lives'),
                  lives: app.save.data.lives,
                  now: app.clock,
                  fullText: app.t('livesFull'),
                  onTap: () => setState(() {
                    _lives = true;
                    _livesEmpty = false;
                  }),
                ),
              ),
              Positioned(
                right: 50,
                top: top + 60,
                child: GoldBadge(
                  key: const ValueKey('home-gold'),
                  gold: app.save.data.gold,
                ),
              ),
              At(
                x: kW / 2,
                y: top + 400,
                h: 200,
                child: Label(
                  app.t('title'),
                  size: 120,
                  color: C.accentDark,
                  weight: FontWeight.w800,
                ),
              ),
              At(
                x: kW / 2,
                y: top + 530,
                h: 80,
                child: Label(
                  app.t(widget.subtitleKey),
                  size: 46,
                  color: C.inkSoft,
                  weight: FontWeight.w500,
                ),
              ),
              if (widget.art != null)
                Positioned(
                  left: 90,
                  right: 90,
                  top: top + 640,
                  bottom: bottom + 900,
                  child: widget.art!,
                ),
              At(
                x: kW / 2,
                y: kH - bottom - 700,
                w: 900,
                h: 200,
                child: PillButton(
                  app.t('startStage', {'n': stage}),
                  key: const ValueKey('btn-start'),
                  w: 820,
                  h: 180,
                  size: 60,
                  radius: 60,
                  onClick: app.sfx.click,
                  onTap: () => _start(app),
                ),
              ),
              if (app.debugTools)
                At(
                  x: kW / 2,
                  y: kH - bottom - 540,
                  w: 900,
                  h: 120,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleButton(
                        key: const ValueKey('btn-debug-prev'),
                        icon: Icons.remove_rounded,
                        size: 100,
                        onTap: () => setState(
                          () => _debugStage = stage > 1 ? stage - 1 : 1,
                        ),
                      ),
                      const SizedBox(width: 30),
                      Label(
                        _debugStage == null ? 'DEBUG' : 'DEBUG $stage',
                        size: 36,
                        color: C.inkSoft,
                      ),
                      const SizedBox(width: 30),
                      CircleButton(
                        key: const ValueKey('btn-debug-next'),
                        icon: Icons.add_rounded,
                        size: 100,
                        onTap: () => setState(() => _debugStage = stage + 1),
                      ),
                    ],
                  ),
                ),
              At(
                x: kW / 2,
                y: kH - bottom - 330,
                w: 900,
                h: 200,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (app.info.hasSkins) ...[
                      PillButton(
                        app.t('skinGacha'),
                        key: const ValueKey('btn-gacha'),
                        w: 290,
                        h: 150,
                        size: 40,
                        color: C.accent,
                        leading: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 52,
                          color: Colors.white,
                        ),
                        onClick: app.sfx.click,
                        onTap: () => Navigator.of(context)
                            .push(
                              MaterialPageRoute<void>(
                                builder: (_) => const GachaScreen(),
                              ),
                            )
                            .then((_) {
                              if (mounted) setState(() {});
                            }),
                      ),
                      const SizedBox(width: 24),
                    ],
                    PillButton(
                      app.t('shop'),
                      key: const ValueKey('btn-shop'),
                      w: app.info.hasSkins ? 270 : 380,
                      size: app.info.hasSkins ? 40 : 46,
                      h: 150,
                      color: C.gold,
                      textColor: C.ink,
                      leading: const Icon(
                        Icons.storefront_rounded,
                        size: 60,
                        color: C.ink,
                      ),
                      onClick: app.sfx.click,
                      onTap: () => Navigator.of(context)
                          .push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ShopScreen(),
                            ),
                          )
                          .then((_) {
                            if (mounted) setState(() {});
                          }),
                    ),
                    SizedBox(width: app.info.hasSkins ? 24 : 40),
                    PillButton(
                      app.t('settings'),
                      key: const ValueKey('btn-settings'),
                      w: app.info.hasSkins ? 270 : 380,
                      size: app.info.hasSkins ? 40 : 46,
                      h: 150,
                      color: C.panel,
                      textColor: C.ink,
                      leading: const Icon(
                        Icons.settings_rounded,
                        size: 60,
                        color: C.ink,
                      ),
                      onClick: app.sfx.click,
                      onTap: () => setState(() => _settings = true),
                    ),
                  ],
                ),
              ),
              if (_settings)
                SettingsPanel(onClose: () => setState(() => _settings = false)),
              if (_lives)
                LivesPanel(
                  app: app,
                  empty: _livesEmpty,
                  onClose: () => setState(() => _lives = false),
                ),
              if (_exitDialog)
                OverlayPanel(
                  key: const ValueKey('overlay-exit'),
                  w: 820,
                  h: 520,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Label(app.t('exitTitle'), size: 52),
                      const SizedBox(height: 70),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PillButton(
                            app.t('exitNo'),
                            w: 300,
                            color: C.bgDeep,
                            textColor: C.ink,
                            onClick: app.sfx.click,
                            onTap: () => setState(() => _exitDialog = false),
                          ),
                          const SizedBox(width: 40),
                          PillButton(
                            app.t('exitYes'),
                            key: const ValueKey('btn-exit-yes'),
                            w: 300,
                            color: C.warn,
                            onClick: app.sfx.click,
                            onTap: () => SystemNavigator.pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
