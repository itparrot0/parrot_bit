// 홈: 스테이지 시작 버튼 + 상점·설정 (bloom_wave 홈을 옮겨 옴, 2026-12-12).
// 위쪽에는 하트(왼쪽)와 골드 잔액(오른쪽) 캡슐, 가운데에는 게임이 넘긴 그림, 큰 시작 버튼, 맨 아래 메뉴 받침
// (상점 · 테마 뽑기 · 설정). 게임이 [HomeScreen.background] 를 넘기면 화면 전체 뒤에 깐다 (2026-12-13). 뒤로 가기는 종료 확인.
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
    this.background,
    this.subtitleKey = 'subtitle',
  });
  final StageBuilder stageBuilder;

  /// 제목 아래 그림 (게임마다)
  final Widget? art;

  /// 화면 전체 뒤 그림 (테마 배경). 없으면 기본 배경색
  final Widget? background;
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
    final themed = widget.background != null;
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
        body: _withBackground(LogicalCanvas(
          background: themed ? const Color(0x00000000) : C.bg,
          builder: (context, top, bottom) => Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 36,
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
                right: 36,
                top: top + 60,
                child: GoldBadge(
                  key: const ValueKey('home-gold'),
                  gold: app.save.data.gold,
                  onPlus: _openShop,
                ),
              ),
              At(
                x: kW / 2,
                y: top + 370,
                h: 220,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: OutlinedText(
                    app.t('title'),
                    size: 124,
                    stroke: themed ? const Color(0xFF12456E) : C.accentDark,
                  ),
                ),
              ),
              At(
                x: kW / 2,
                y: top + 505,
                h: 90,
                child: themed
                    ? OutlinedText(
                        app.t(widget.subtitleKey),
                        size: 44,
                        strokeWidth: 8,
                        stroke: const Color(0xFF12456E),
                        weight: FontWeight.w700,
                      )
                    : Label(
                        app.t(widget.subtitleKey),
                        size: 46,
                        color: C.inkSoft,
                        weight: FontWeight.w500,
                      ),
              ),
              if (widget.art != null)
                Positioned(
                  left: 110,
                  right: 110,
                  top: top + 610,
                  bottom: bottom + 890,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(72),
                      border: Border.all(color: Colors.white, width: 12),
                      boxShadow: const [
                        BoxShadow(color: Color(0x40000000), offset: Offset(0, 14), blurRadius: 24),
                      ],
                    ),
                    position: DecorationPosition.foreground,
                    child: widget.art!,
                  ),
                ),
              // 큰 시작 버튼 (살짝 커졌다 작아지며 눈에 띄게)
              At(
                x: kW / 2,
                y: kH - bottom - 690,
                w: 900,
                h: 260,
                child: _Pulse(
                  child: PillButton(
                    app.t('startStage', {'n': stage}),
                    key: const ValueKey('btn-start'),
                    w: 760,
                    h: 200,
                    size: 64,
                    radius: 80,
                    leading: const Icon(
                      Icons.play_arrow_rounded,
                      size: 96,
                      color: Colors.white,
                    ),
                    onClick: app.sfx.click,
                    onTap: () => _start(app),
                  ),
                ),
              ),
              if (app.debugTools)
                At(
                  x: kW / 2,
                  y: kH - bottom - 500,
                  w: 900,
                  h: 120,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleButton(
                        key: const ValueKey('btn-debug-prev'),
                        icon: Icons.remove_rounded,
                        size: 90,
                        onTap: () => setState(
                          () => _debugStage = stage > 1 ? stage - 1 : 1,
                        ),
                      ),
                      const SizedBox(width: 30),
                      Label(
                        _debugStage == null ? 'DEBUG' : 'DEBUG $stage',
                        size: 36,
                        color: themed ? Colors.white : C.inkSoft,
                      ),
                      const SizedBox(width: 30),
                      CircleButton(
                        key: const ValueKey('btn-debug-next'),
                        icon: Icons.add_rounded,
                        size: 90,
                        onTap: () => setState(() => _debugStage = stage + 1),
                      ),
                    ],
                  ),
                ),
              // 아래 메뉴 받침: 상점 · (테마 뽑기) · 설정
              Positioned(
                left: 0,
                right: 0,
                top: kH - bottom - 400,
                height: 330,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(40, 34, 40, 26),
                    decoration: BoxDecoration(
                      color: themed ? const Color(0x66162433) : const Color(0x14000000),
                      borderRadius: BorderRadius.circular(80),
                      border: Border.all(color: const Color(0x44FFFFFF), width: 3),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MenuTile(
                          key: const ValueKey('btn-shop'),
                          icon: Icons.storefront_rounded,
                          label: app.t('shop'),
                          color: C.gold,
                          labelColor: themed ? Colors.white : C.ink,
                          onClick: app.sfx.click,
                          onTap: _openShop,
                        ),
                        if (app.info.hasSkins)
                          _MenuTile(
                            key: const ValueKey('btn-gacha'),
                            icon: Icons.auto_awesome_rounded,
                            label: app.t('skinGacha'),
                            color: const Color(0xFFB36BFF),
                            labelColor: themed ? Colors.white : C.ink,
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
                        _MenuTile(
                          key: const ValueKey('btn-settings'),
                          icon: Icons.settings_rounded,
                          label: app.t('settings'),
                          color: const Color(0xFF4FA8F5),
                          labelColor: themed ? Colors.white : C.ink,
                          onClick: app.sfx.click,
                          onTap: () => setState(() => _settings = true),
                        ),
                      ],
                    ),
                  ),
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
        )),
      ),
    );
  }

  void _openShop() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ShopScreen()))
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  Widget _withBackground(Widget canvas) {
    final bg = widget.background;
    if (bg == null) return canvas;
    return Stack(
      fit: StackFit.expand,
      children: [RepaintBoundary(child: bg), canvas],
    );
  }
}

/// 아래 메뉴의 네모 타일: 입체 아이콘 버튼 + 이름
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.labelColor,
    required this.onTap,
    this.onClick,
  });
  final IconData icon;
  final String label;
  final Color color, labelColor;
  final VoidCallback onTap;
  final VoidCallback? onClick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 26),
    child: SizedBox(
      width: 230,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PillButton(
            '',
            w: 190,
            h: 176,
            radius: 54,
            color: color,
            leading: Icon(
              icon,
              size: 104,
              color: Colors.white,
              shadows: const [Shadow(color: Color(0x55000000), offset: Offset(0, 4))],
            ),
            onClick: onClick,
            onTap: onTap,
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: textStyle(36, color: labelColor, weight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 천천히 커졌다 작아진다 (시작 버튼)
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(begin: 1.0, end: 1.04)
        .animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
