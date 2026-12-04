// 홈: 스테이지 시작 버튼 + 상점·스킨 뽑기 버튼 (2026-11-04). 지난 스테이지를 고르는 메뉴는 없다.
// 위쪽에는 햇빛(라이프, 왼쪽)과 골드 잔액(오른쪽). 가운데 그림은 2026-11-28 에 뺐다.
// 뒤로 가기는 종료 확인.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../domain/engine.dart' show BloomOrder, bloomOrder;
import '../game/game_painter.dart';
import '../ui/sun.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'gacha_screen.dart';
import 'lives_panel.dart';
import 'flood_game_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _exitDialog = false;

  /// 햇빛 패널 (배지를 누르거나 햇빛 없이 시작하려 할 때)
  bool _lives = false;
  bool _livesEmpty = false;

  /// 디버그: 스테이지 고르기 패널과 고른 번호
  bool _debugPick = false;
  int _debugStage = 1;

  void _start(AppServices app, int n) {
    // 햇빛이 없으면 시작하지 않고 채우기 패널 (시작할 때 1개를 쓰는 것은 게임 화면이 한다)
    final lives = app.save.data.lives..settle(app.clock());
    if (lives.count <= 0) {
      setState(() {
        _lives = true;
        _livesEmpty = true;
      });
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => FloodGameScreen(levelNo: n),
        transitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  /// 디버그: 고른 스테이지를 바로 한다 (햇빛·진행·골드에 영향 없음)
  void _debugPlay(int n) {
    setState(() => _debugPick = false);
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => FloodGameScreen(levelNo: n, debug: true),
        transitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppServices.of(context);
    final next = app.nextStage;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() {
          if (_debugPick) {
            _debugPick = false;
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
              // 햇빛 (왼쪽 위): 누르면 햇빛 패널
              Positioned(
                left: 50,
                top: top + 60,
                child: LivesBadge(
                  key: const ValueKey('home-lives'),
                  lives: app.save.data.lives,
                  now: app.clock,
                  fullText: app.t('livesFull'),
                  nextText: app.t('livesNext'),
                  onTap: () => setState(() {
                    _lives = true;
                    _livesEmpty = false;
                  }),
                ),
              ),
              // 골드 잔액 (오른쪽 위)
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
                y: top + 380,
                child: Label(
                  app.t('title'),
                  size: 130,
                  color: C.accentDark,
                  weight: FontWeight.w800,
                ),
              ),
              At(
                x: kW / 2,
                y: top + 500,
                child: Label(
                  app.t('subtitle'),
                  size: 46,
                  color: C.inkSoft,
                  weight: FontWeight.w500,
                ),
              ),
              if (next != null)
                At(
                  x: kW / 2,
                  y: kH - bottom - 590,
                  w: 800,
                  h: 200,
                  child: PillButton(
                    app.t('startStage', {'n': next}),
                    key: const ValueKey('btn-start'),
                    w: 720,
                    h: 170,
                    size: 58,
                    onClick: app.sfx.click,
                    onTap: () => _start(app, next),
                  ),
                )
              else ...[
                At(
                  x: kW / 2,
                  y: kH - bottom - 630,
                  w: 1000,
                  h: 120,
                  child: Label(
                    app.t('allCleared'),
                    key: const ValueKey('all-cleared'),
                    size: 64,
                    color: C.accentDark,
                  ),
                ),
                At(
                  x: kW / 2,
                  y: kH - bottom - 530,
                  w: 1000,
                  h: 100,
                  child: Label(
                    app.t('allClearedSub'),
                    size: 40,
                    color: C.inkSoft,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
              // 상점 · 스킨 뽑기 (2026-11-04)
              At(
                x: kW / 2 - 185,
                y: kH - bottom - 360,
                w: 380,
                h: 170,
                child: PillButton(
                  app.t('openShop'),
                  key: const ValueKey('btn-shop'),
                  w: 350,
                  h: 140,
                  color: C.panel,
                  textColor: C.ink,
                  leading: const Icon(
                    Icons.storefront_rounded,
                    size: 56,
                    color: C.accentDark,
                  ),
                  onClick: app.sfx.click,
                  onTap: () => _open(const ShopScreen()),
                ),
              ),
              At(
                x: kW / 2 + 185,
                y: kH - bottom - 360,
                w: 380,
                h: 170,
                child: PillButton(
                  app.t('skinGacha'),
                  key: const ValueKey('btn-gacha'),
                  w: 350,
                  h: 140,
                  color: C.gold,
                  textColor: C.ink,
                  leading: const Icon(
                    Icons.local_florist_rounded,
                    size: 56,
                    color: C.ink,
                  ),
                  onClick: app.sfx.click,
                  onTap: () => _open(const GachaScreen()),
                ),
              ),
              // 디버그 도구: 스테이지 고르기 (디버그 빌드에서만)
              if (app.debugTools)
                At(
                  x: kW / 2,
                  y: kH - bottom - 200,
                  w: 520,
                  h: 110,
                  child: PillButton(
                    'DEBUG · 스테이지 고르기',
                    key: const ValueKey('btn-debug-stage'),
                    w: 500,
                    h: 90,
                    size: 32,
                    color: C.bgDeep,
                    textColor: C.inkSoft,
                    onClick: app.sfx.click,
                    onTap: () => setState(() {
                      _debugStage = (next ?? app.total).clamp(1, app.total);
                      _debugPick = true;
                    }),
                  ),
                ),
              if (_debugPick)
                _DebugStagePanel(
                  app: app,
                  stage: _debugStage,
                  onChange: (n) => setState(() => _debugStage = n),
                  onPlay: () => _debugPlay(_debugStage),
                  onClose: () => setState(() => _debugPick = false),
                ),
              if (_lives)
                LivesPanel(
                  app: app,
                  empty: _livesEmpty,
                  onClose: () => setState(() => _lives = false),
                ),
              if (_exitDialog)
                OverlayPanel(
                  key: const ValueKey('overlay-exit'),
                  w: 760,
                  h: 520,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Label(app.t('exitTitle'), size: 52),
                      const SizedBox(height: 90),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PillButton(
                            app.t('exitYes'),
                            key: const ValueKey('btn-exit-yes'),
                            w: 300,
                            color: C.warn,
                            onClick: app.sfx.click,
                            onTap: () => SystemNavigator.pop(),
                          ),
                          const SizedBox(width: 30),
                          PillButton(
                            app.t('exitNo'),
                            key: const ValueKey('btn-exit-no'),
                            w: 300,
                            color: C.panel,
                            textColor: C.ink,
                            onClick: app.sfx.click,
                            onTap: () => setState(() => _exitDialog = false),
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

/// 디버그: 스테이지 번호를 골라 바로 한다. ±1 / ±10 / ±100 으로 옮기고, 그림 이름·판 크기를 보여 준다
class _DebugStagePanel extends StatelessWidget {
  const _DebugStagePanel({
    required this.app,
    required this.stage,
    required this.onChange,
    required this.onPlay,
    required this.onClose,
  });
  final AppServices app;
  final int stage;
  final ValueChanged<int> onChange;
  final VoidCallback onPlay, onClose;

  Widget _step(int d) => PillButton(
    d > 0 ? '+$d' : '$d',
    key: ValueKey('btn-debug-step-$d'),
    w: d.abs() >= 100 ? 150 : 120,
    h: 110,
    size: 34,
    color: C.panel,
    textColor: C.ink,
    onClick: app.sfx.click,
    onTap: () => onChange((stage + d).clamp(1, app.total)),
  );

  @override
  Widget build(BuildContext context) {
    final level = app.levels[stage - 1];
    return OverlayPanel(
      key: const ValueKey('overlay-debug-stage'),
      w: 980,
      h: 1320,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 50),
        child: Column(
          children: [
            const Label('DEBUG · 스테이지 고르기', size: 48),
            const SizedBox(height: 24),
            SizedBox(
              width: 360,
              height: 360,
              child: CustomPaint(painter: ArtPainter(level)),
            ),
            const SizedBox(height: 16),
            Label(
              '$stage / ${app.total}',
              key: const ValueKey('debug-stage-no'),
              size: 76,
              color: C.accentDark,
              weight: FontWeight.w800,
            ),
            Label(
              '${level.id} · ${level.width}×${level.height}',
              key: const ValueKey('debug-stage-info'),
              size: 32,
              color: C.inkSoft,
              weight: FontWeight.w500,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _step(-100),
                const SizedBox(width: 10),
                _step(-10),
                const SizedBox(width: 10),
                _step(-1),
                const SizedBox(width: 10),
                _step(1),
                const SizedBox(width: 10),
                _step(10),
                const SizedBox(width: 10),
                _step(100),
              ],
            ),
            const SizedBox(height: 24),
            // 개화 순서 규칙 시험 (2026-11-24): 누를 때마다 바뀐다. 앱을 다시 켜면 기본값으로
            PillButton(
              switch (bloomOrder) {
                BloomOrder.sprouted => '개화 순서: 먼저 발아한 칸부터 (지금 규칙)',
                BloomOrder.surrounded => '개화 순서: 주변 꽃 많은 칸부터 (시험)',
                BloomOrder.topDown => '개화 순서: 윗줄부터 아래로 (시험)',
                BloomOrder.rowByRow => '개화 순서: 한 틱에 한 줄씩 (시험)',
                BloomOrder.cellByCell => '개화 순서: 한 틱에 한 칸씩 (시험)',
                BloomOrder.nearest => '개화 순서: 가장 가까운 새싹부터 (시험)',
                BloomOrder.blend => '개화 순서: 안쪽에서 둥글게 (무게중심 + 이어 피우기)',
              },
              key: const ValueKey('btn-debug-bloom-order'),
              w: 860,
              h: 100,
              size: 32,
              color: bloomOrder == BloomOrder.sprouted ? C.panel : C.gold,
              textColor: C.ink,
              onClick: app.sfx.click,
              onTap: () {
                // 지금 규칙 → 주변 → 윗줄 → 지금 규칙 …
                const all = BloomOrder.values;
                bloomOrder = all[(bloomOrder.index + 1) % all.length];
                onChange(stage); // 다시 그리기
              },
            ),
            const Spacer(),
            PillButton(
              '이 스테이지 하기',
              key: const ValueKey('btn-debug-play'),
              w: 720,
              h: 130,
              onClick: app.sfx.click,
              onTap: onPlay,
            ),
            const SizedBox(height: 20),
            PillButton(
              app.t('close'),
              key: const ValueKey('btn-debug-close'),
              w: 420,
              color: C.bgDeep,
              textColor: C.ink,
              onClick: app.sfx.click,
              onTap: onClose,
            ),
          ],
        ),
      ),
    );
  }
}
