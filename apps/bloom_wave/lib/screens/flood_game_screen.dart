// 게임 화면 (2026-12-03 새 규칙: 색 고르기 + 물주기). 예전 슬롯·대기열 게임(game_screen.dart)을 대신한다.
// 위: 스테이지 · 그림 이름 · 일시정지 / 남은 물 / 보드 / 색 고르기 / [물 주기] / 맨 아래 배너 광고.
// 시작할 때 햇빛 1개 (완성하면 돌려받음). 완성하면 보드를 키워 한 줄씩 만개 → FULL BLOOM → 골드 → [홈] [다음].
// 물이 떨어지면 [다시 하기](햇빛 1개) [홈]. 시작 전 안내: 어려운 판 경고, 튜토리얼 판 설명.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app.dart';
import '../domain/engine.dart' as e;
import '../domain/flood.dart';
import '../economy/gold.dart';
import '../ui/cell_sprites.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'game_screen.dart' show difficultyAlert;
import 'lives_panel.dart';
import 'settings_panel.dart';

/// 한 걸음 퍼지는 데 걸리는 시간
const double floodStepMs = 90;

/// 발아 시트 앞쪽의 씨앗 프레임 수. 판 위에서는 흙에서 떡잎부터 올라오게 건너뛴다 (2026-12-03)
const int seedFrames = 3;

/// 울타리가 그림 둘레 밖으로 나가는 최대 폭의 두 배 (논리 픽셀). 판은 이만큼 여유를 두고 놓인다
const double fenceSize = 48;

/// 흙 질감 그림 배율 (256px 타일 → 약 180 논리 픽셀)
const double soilScale = 0.7;

int _seedSkip(SpriteSheet s) => math.min(seedFrames, s.frames - 1);

/// 씨앗 프레임을 뺀 발아 재생 시간
double sproutPlayMs(SpriteSheet? s) =>
    s == null ? 0 : (s.frames - _seedSkip(s)) * s.frameMs;

/// 발아 시작 뒤 [e] ms 에 보일 프레임 (씨앗 프레임 건너뜀)
int sproutFrameAt(SpriteSheet s, double e) =>
    s.frameAt(e + _seedSkip(s) * s.frameMs);

enum _Panel { none, intro, pause, settings, clear, fail, lives }

class FloodGameScreen extends StatefulWidget {
  const FloodGameScreen({super.key, required this.levelNo, this.debug = false});
  final int levelNo;

  /// 디버그 플레이: 햇빛을 쓰지 않고, 완성해도 진행·골드를 기록하지 않는다
  final bool debug;

  @override
  State<FloodGameScreen> createState() => FloodGameScreenState();
}

class FloodGameScreenState extends State<FloodGameScreen>
    with SingleTickerProviderStateMixin {
  late final AppServices app;
  late final e.Level level;
  late final FloodStage stage;
  late FloodGame game;
  int? color;

  /// 다 피어서 사라진 색 동그라미
  final Set<int> gone = {};

  late final Ticker _ticker;
  final ValueNotifier<double> _now = ValueNotifier(0);
  final _fx = _Fx();

  _Panel _panel = _Panel.none;
  final List<String> _intro = [];
  String _introItem = '';
  bool _ended = false;
  bool _leaving = false;
  bool _paid = false;
  _Panel _livesBack = _Panel.fail;
  int earned = 0;

  /// 이번 물주기 연출이 끝나는 시각
  double _busyUntil = 0;

  /// 정해 둔 시각에 할 일
  final List<(double, VoidCallback)> _timers = [];

  /// 마무리 연출 중 (보드 말고는 사라진다) / FULL BLOOM 글자
  bool finale = false;
  bool finaleTitle = false;

  /// 마지막으로 그린 보드 자리 (마무리 연출에서 키운다)
  Rect _boardOuter = Rect.zero;
  double _areaTop = 0, _areaBottom = kH;

  double get now => _now.value;

  /// 테스트용: 마무리 연출에서 보드가 커질 자리, 칸별 만개 시작 시각
  Rect? get finaleTarget => _fx.finaleTarget;
  Map<int, double> get fullAt => _fx.fullAt;

  /// 얼음이 녹은(녹기 시작한) 덩어리
  Map<int, double> get thawAt => _fx.thawAt;
  String get _skin => app.save.data.skin.id;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _now.value = d.inMicroseconds / 1000;
      if (_timers.isEmpty) return;
      final due = [
        for (final t in _timers)
          if (t.$1 <= now) t,
      ];
      _timers.removeWhere(due.contains);
      for (final t in due) {
        t.$2();
      }
    })..start();
  }

  void _after(double ms, VoidCallback f) => _timers.add((now + ms, f));

  bool _inited = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inited) return;
    _inited = true;
    app = AppServices.of(context);
    level = app.levels[widget.levelNo - 1];
    stage = FloodStage.fromLevel(level);
    _paid = !widget.debug && app.save.spendLife(app.clock());
    CellSprites.instance.ensure(_skin).then((_) {
      if (mounted) setState(() {});
    });
    _begin();
    final diff = level.meta?.difficulty;
    if (diff != null && difficultyAlert.containsKey(diff)) {
      _intro.add('diff:${diff.name}');
    }
    if (app.strings.has('tutorial_${level.id}')) _intro.add('tut:${level.id}');
    _nextIntro();
  }

  void _begin() {
    game = FloodGame(stage);
    color = null;
    gone
      ..clear()
      ..addAll([
        for (var c = 0; c < stage.colors; c++)
          if (game.spent(c)) c,
      ]);
    _ended = false;
    _busyUntil = 0;
    _fx.reset();
    for (var c = 0; c < stage.seeds.length; c++) {
      if (game.isBloomed(c)) _fx.bloomAt[c] = -1e6;
    }
    for (var r = 0; r < game.rColor.length; r++) {
      if (game.thawed(r)) _fx.thawAt[r] = -1e6;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    super.dispose();
  }

  // ---------- 조작 ----------

  /// 색 동그라미 탭: 처음 누르면 그 색을 골라 필 곳을 미리 보여 주고,
  /// 고른 색을 한 번 더 누르면 그 색으로 물을 준다 (물 주기 버튼은 없다)
  void pick(int c) {
    if (_ended || _panel != _Panel.none || game.spent(c)) return;
    if (color == c) {
      water();
      return;
    }
    app.sfx.tap();
    setState(() => color = c);
  }

  void water() {
    final c = color;
    // 앞 물주기 연출이 끝나지 않아도 바로 줄 수 있다 (큰 판에서 기다리지 않게)
    if (c == null || _ended) return;
    final out = game.water(c);
    if (out.isEmpty) {
      app.sfx.deny();
      setState(() => color = null);
      return;
    }
    app.sfx.bloom();
    app.haptics.light();
    final t0 = now;
    final sproutMs = sproutPlayMs(CellSprites.instance.sproutOf(_skin));
    final bloomMs = CellSprites.instance.bloomOf(_skin)?.durationMs ?? 250;
    // 한 걸음 시간: 기본 floodStepMs, 걸음이 많은 큰 덩어리는 전체가 1.5초 안에 퍼지게
    final steps = out.fold(0, (m, o) => math.max(m, o.$2));
    final stepMs = math.min(floodStepMs, 1500 / math.max(1, steps));
    // 앞 물주기로 핀 이웃이 아직 화면에서 안 피었으면, 그 이웃이 핀 뒤에 이어서 퍼진다
    var delay = 0.0;
    for (final (cell, step) in out) {
      if (step != 0) continue;
      var first = double.infinity;
      for (final j in game.n4(cell)) {
        final at = _fx.bloomAt[j];
        if (at != null && at < first) first = at;
      }
      if (first.isFinite) delay = math.max(delay, first + stepMs - t0);
    }
    var last = 0;
    final lastStep = <int, int>{};
    final cellsOf = <int, List<int>>{};
    for (final (cell, step) in out) {
      _fx.bloomAt[cell] = t0 + delay + step * stepMs;
      last = math.max(last, step);
      final r = game.region[cell];
      lastStep[r] = math.max(lastStep[r] ?? 0, step);
      (cellsOf[r] ??= []).add(cell);
    }
    // 덩어리마다 마지막 칸이 꽃을 여는 순간 반짝임 + 꽃잎
    for (final r in lastStep.keys) {
      _fx.bursts.add(
        _Burst(
          t0 + delay + lastStep[r]! * stepMs + sproutMs + bloomMs * 0.5,
          cellsOf[r]!,
          stage.palette[c],
        ),
      );
    }
    _busyUntil = math.max(
      _busyUntil,
      t0 + delay + last * stepMs + sproutMs + bloomMs,
    );
    // 새로 핀 꽃에 맞닿은 얼음 덩어리는, 맞닿은 꽃이 떡잎을 내미는 순간 깨지며 녹는다
    var firstThaw = double.infinity;
    for (var r = 0; r < game.rColor.length; r++) {
      if (_fx.thawAt.containsKey(r) || !game.thawed(r)) continue;
      var at = double.infinity;
      for (final cell in game.rCells[r]) {
        for (final j in game.n4(cell)) {
          final b = _fx.bloomAt[j];
          if (b != null && b > t0 - 1 && b < at) at = b;
        }
      }
      if (!at.isFinite) at = t0;
      at += sproutMs * 0.5;
      _fx.thawAt[r] = at;
      firstThaw = math.min(firstThaw, at);
    }
    if (firstThaw.isFinite) _after(firstThaw - t0, app.sfx.thaw);
    // 이 색이 다 피었으면, 마지막 덩어리가 꽃을 여는 순간 색 동그라미가 뿅 사라진다
    if (game.spent(c) && !game.won) {
      _after(
        delay + last * stepMs + sproutMs + bloomMs * 0.5,
        () => setState(() {
          gone.add(c);
          app.sfx.click();
        }),
      );
    }
    if (game.won || game.lost) {
      _ended = true;
      _after(_busyUntil - t0 + 200, () => _onEnd(game.won));
    }
    // 물을 주면 선택이 풀린다: 다음 물도 두 번 눌러야 준다
    setState(() => color = null);
  }

  /// 다시 하기 = 새 도전: 햇빛 1개를 낸다. 없으면 햇빛 패널을 띄우고 false
  bool _restart() {
    if (!widget.debug) {
      if (!app.save.spendLife(app.clock())) {
        setState(() {
          _livesBack = _panel == _Panel.pause ? _Panel.pause : _Panel.fail;
          _panel = _Panel.lives;
        });
        return false;
      }
      _paid = true;
      app.changed();
    }
    _timers.clear();
    setState(() {
      _begin();
      _panel = _Panel.none;
    });
    return true;
  }

  Future<void> _onEnd(bool won) async {
    if (!mounted) return;
    if (won) {
      if (_paid) {
        _paid = false;
        app.save.refundLife(app.clock());
      }
      app.sfx.clear();
      app.haptics.success();
      _startFinale();
      final reward = goldReward.roll(app.rng);
      earned = widget.debug
          ? 0
          : await app.save.recordClear(
              level.id,
              widget.levelNo,
              app.total,
              gold: reward,
            );
      app.changed();
    } else {
      app.sfx.fail();
      app.haptics.fail();
      _fx.failAt = now;
      _after(800, () {
        if (mounted) setState(() => _panel = _Panel.fail);
      });
    }
  }

  // ───── 완성 마무리 연출: 보드를 화면 가로에 맞춰 키우고 → 위에서 아래로 한 줄씩 만개 → FULL BLOOM + 꽃잎 → 완성 패널

  void _startFinale() {
    final from = _boardOuter;
    final area = Rect.fromLTRB(8, _areaTop - 120, kW - 8, _areaBottom + 200);
    final k = math.min(area.width / from.width, area.height / from.height);
    _fx.finaleTarget = Rect.fromCenter(
      center: area.center,
      width: from.width * k,
      height: from.height * k,
    );
    _fx.finaleFrom = from;
    _fx.finaleStart = now;
    final fullMs = CellSprites.instance.fullOf(_skin)?.durationMs ?? 400;
    final rowDelay = _Fx.sweepMs / math.max(1, stage.h);
    // 맨 아래 줄부터 위로 한 줄씩 만개
    for (var i = 0; i < stage.seeds.length; i++) {
      _fx.fullAt[i] =
          now +
          _Fx.sweepAt +
          (stage.h - 1 - i ~/ stage.w) * rowDelay +
          (i % stage.w) * 4;
    }
    setState(() => finale = true);
    final titleAt = _Fx.sweepAt + _Fx.sweepMs + fullMs;
    _after(titleAt, _showFinaleTitle);
    _after(titleAt + 1600, _showClearPanel);
  }

  void _showFinaleTitle() {
    if (!mounted || finaleTitle) return;
    setState(() => finaleTitle = true);
    _fx.celebrate(now, app.rng, stage.palette);
    app.haptics.light();
  }

  void _showClearPanel() {
    if (!mounted || _panel != _Panel.none) return;
    _showFinaleTitle();
    setState(() => _panel = _Panel.clear);
    if (earned > 0) app.sfx.coin();
  }

  Widget _fadeOut(Widget child) => IgnorePointer(
    ignoring: finale,
    child: AnimatedOpacity(
      opacity: finale ? 0 : 1,
      duration: const Duration(milliseconds: 300),
      child: child,
    ),
  );

  Future<void> _leaveClear(VoidCallback go) async {
    if (_leaving) return;
    _leaving = true;
    await app.ads.afterClear(noAds: app.save.data.noAds);
    _leaving = false;
    if (mounted) go();
  }

  void _toHome() => Navigator.of(context).pop();

  void _goNext() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) =>
            FloodGameScreen(levelNo: widget.levelNo + 1, debug: widget.debug),
        transitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  // ---------- 패널 ----------

  bool _nextIntro() {
    if (_intro.isEmpty) return false;
    _introItem = _intro.removeAt(0);
    _panel = _Panel.intro;
    if (mounted) setState(() {});
    return true;
  }

  void _resume() {
    setState(() => _panel = _Panel.none);
    _nextIntro();
  }

  void _showPause() {
    if (_ended) return;
    setState(() => _panel = _Panel.pause);
  }

  void _back() {
    switch (_panel) {
      case _Panel.pause:
      case _Panel.intro:
        _resume();
      case _Panel.settings:
        setState(() => _panel = _Panel.pause);
      case _Panel.clear:
        _leaveClear(_toHome);
      case _Panel.none:
        if (finale) {
          _showClearPanel();
        } else {
          _showPause();
        }
      case _Panel.fail:
        _toHome();
      case _Panel.lives:
        setState(() => _panel = _livesBack);
    }
  }

  // ---------- 화면 ----------

  @override
  Widget build(BuildContext context) {
    final app = AppServices.of(context);
    final lang = app.save.data.settings.lang;
    // 색 동그라미: 6색까지 한 줄, 그 넘으면 두 줄 (사라져도 줄 수는 그대로 둬서 보드가 안 움직이게)
    final twoRows = stage.colors > 6;
    final perRow = twoRows ? (stage.colors + 1) ~/ 2 : stage.colors;
    final chipSize = twoRows ? 120.0 : (stage.colors > 5 ? 132.0 : 150.0);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: _withBanner(
          app,
          LogicalCanvas(
            builder: (context, top, bottom) {
              _areaTop = top + 340;
              _areaBottom = kH - bottom - (twoRows ? 440 : 360);
              final cs = math.min(
                130.0,
                math.min(
                  (kW - fenceSize * 1.5) / stage.w,
                  (_areaBottom - _areaTop - fenceSize) / stage.h,
                ),
              );
              final bw = cs * stage.w, bh = cs * stage.h;
              final origin = Offset(
                (kW - bw) / 2,
                _areaTop + (_areaBottom - _areaTop - bh) / 2,
              );
              // 둘레 울타리가 들어갈 자리 (마무리 확대 연출의 기준 테두리)
              const pad = fenceSize * 0.5;
              _boardOuter = Rect.fromLTWH(
                origin.dx,
                origin.dy,
                bw,
                bh,
              ).inflate(pad);
              final preview = color == null || _ended
                  ? const <int>{}
                  : {
                      for (final r in game.absorbable(color!))
                        ...game.rCells[r],
                    };
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _BoardPainter(
                          game: game,
                          fx: _fx,
                          origin: origin,
                          cs: cs,
                          outer: _boardOuter,
                          now: _now,
                          preview: preview,
                          skinId: app.save.data.skin.id,
                        ),
                      ),
                    ),
                  ),
                  At(
                    x: kW / 2,
                    y: top + 88,
                    h: 90,
                    child: _fadeOut(
                      Label(app.t('stage', {'n': widget.levelNo}), size: 56),
                    ),
                  ),
                  At(
                    x: kW / 2,
                    y: top + 150,
                    h: 60,
                    child: _fadeOut(
                      Label(
                        level.meta?.name?.of(lang) ?? level.id,
                        size: 36,
                        color: C.inkSoft,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                  At(
                    x: kW - 100,
                    y: top + 110,
                    w: 140,
                    h: 140,
                    child: _fadeOut(
                      CircleButton(
                        key: const ValueKey('btn-pause'),
                        icon: Icons.pause_rounded,
                        tooltip: app.t('pause'),
                        onClick: app.sfx.click,
                        onTap: _showPause,
                      ),
                    ),
                  ),
                  At(
                    x: kW / 2,
                    y: top + 260,
                    w: 1040,
                    h: 110,
                    child: _fadeOut(
                      _WaterLeft(
                        text: app.t('waterLeft', {'n': game.movesLeft}),
                        left: game.movesLeft,
                        limit: stage.limit,
                      ),
                    ),
                  ),
                  At(
                    x: kW / 2,
                    y: kH - bottom - (twoRows ? 250 : 210),
                    w: 1060,
                    h: twoRows ? 320 : 220,
                    child: _fadeOut(
                      Center(
                        child: SizedBox(
                          width: perRow * (chipSize * 1.18 + 8),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            runAlignment: WrapAlignment.center,
                            children: [
                              for (var c = 0; c < stage.colors; c++)
                                _PopOut(
                                  key: ValueKey('chip-$c'),
                                  gone: gone.contains(c),
                                  width: chipSize * 1.18 + 8,
                                  height: twoRows ? 156 : 220,
                                  child: _ColorChip(
                                    key: ValueKey('color-$c'),
                                    color: stage.palette[c],
                                    selected: color == c,
                                    size: chipSize,
                                    height: twoRows ? 156 : 220,
                                    onTap: () => pick(c),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (finale && _panel == _Panel.none)
                    Positioned.fill(
                      child: GestureDetector(
                        key: const ValueKey('finale-skip'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _showClearPanel,
                      ),
                    ),
                  if (finaleTitle)
                    At(
                      x: kW / 2,
                      y: _fx.finaleTarget?.center.dy ?? kH / 2,
                      w: kW,
                      h: 360,
                      child: IgnorePointer(
                        child: _FinaleTitle(text: app.t('fullBloom')),
                      ),
                    ),
                  ..._panelWidgets(app),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// 아래 배너 광고. 광고 제거 구매자는 배너 없이 전체 화면
  Widget _withBanner(AppServices app, Widget canvas) {
    final banner = app.ads.banner(noAds: app.save.data.noAds);
    if (banner == null) return canvas;
    return ColoredBox(
      color: C.bg,
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: canvas,
            ),
          ),
          const SizedBox(height: 8),
          SafeArea(top: false, child: banner),
        ],
      ),
    );
  }

  List<Widget> _panelWidgets(AppServices app) => switch (_panel) {
    _Panel.none => const [],
    _Panel.intro => [_introPanel(app)],
    _Panel.pause => [_pausePanel(app)],
    _Panel.settings => [
      Positioned.fill(
        child: SettingsPanel(
          onClose: () => setState(() => _panel = _Panel.pause),
        ),
      ),
    ],
    _Panel.clear => [_clearPanel(app)],
    _Panel.fail => [_failPanel(app)],
    _Panel.lives => [
      LivesPanel(
        app: app,
        empty: true,
        onClose: () => setState(() => _panel = _livesBack),
      ),
    ],
  };

  Widget _introPanel(AppServices app) {
    final [kind, key] = _introItem.split(':');
    if (kind == 'diff') {
      final (textKey, c) = difficultyAlert[e.Difficulty.values.byName(key)]!;
      return OverlayPanel(
        key: ValueKey('overlay-difficulty-$key'),
        w: 860,
        h: 700,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 640,
              height: 170,
              padding: const EdgeInsets.symmetric(horizontal: 50),
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(85),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  app.t(textKey),
                  style: textStyle(
                    92,
                    color: Colors.white,
                    weight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 70),
            Label(
              app.t('diffSub'),
              size: 40,
              color: C.inkSoft,
              weight: FontWeight.w500,
              height: 1.5,
            ),
            const SizedBox(height: 70),
            PillButton(
              app.t('diffStart'),
              key: const ValueKey('btn-difficulty-ok'),
              w: 520,
              color: c,
              onClick: app.sfx.click,
              onTap: _resume,
            ),
          ],
        ),
      );
    }
    return OverlayPanel(
      key: ValueKey('overlay-tutorial-$key'),
      w: 920,
      h: 900,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 40, 50),
        child: Column(
          children: [
            const Icon(Icons.water_drop_rounded, size: 150, color: C.water),
            const SizedBox(height: 30),
            Expanded(
              child: Center(
                child: Label(
                  app.t('tutorial_$key'),
                  size: 40,
                  weight: FontWeight.w500,
                  height: 1.55,
                ),
              ),
            ),
            PillButton(
              app.t('tapToStart'),
              key: const ValueKey('btn-tutorial-ok'),
              w: 520,
              onClick: app.sfx.click,
              onTap: _resume,
            ),
          ],
        ),
      ),
    );
  }

  Widget _pausePanel(AppServices app) => OverlayPanel(
    key: const ValueKey('overlay-pause'),
    w: 760,
    h: 960,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Label(app.t('pause'), size: 64),
        const SizedBox(height: 60),
        PillButton(
          app.t('resume'),
          key: const ValueKey('btn-resume'),
          w: 560,
          onClick: app.sfx.click,
          onTap: _resume,
        ),
        const SizedBox(height: 30),
        PillButton(
          app.t('restart'),
          key: const ValueKey('btn-pause-restart'),
          w: 560,
          color: C.bg,
          textColor: C.ink,
          onClick: app.sfx.click,
          onTap: _restart,
        ),
        const SizedBox(height: 30),
        PillButton(
          app.t('settings'),
          key: const ValueKey('btn-settings'),
          w: 560,
          color: C.bg,
          textColor: C.ink,
          onClick: app.sfx.click,
          onTap: () => setState(() => _panel = _Panel.settings),
        ),
        const SizedBox(height: 30),
        PillButton(
          app.t('home'),
          key: const ValueKey('btn-pause-home'),
          w: 560,
          color: C.bgDeep,
          textColor: C.ink,
          onClick: app.sfx.click,
          onTap: _toHome,
        ),
      ],
    ),
  );

  Widget _clearPanel(AppServices app) {
    final last = widget.levelNo >= app.total;
    return OverlayPanel(
      key: const ValueKey('overlay-clear'),
      w: 900,
      h: 900,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 40, 60),
        child: Column(
          children: [
            Label(app.t('cleared'), size: 60),
            Label(
              level.meta?.name?.of(app.save.data.settings.lang) ?? '',
              size: 40,
              color: C.inkSoft,
              weight: FontWeight.w600,
            ),
            const SizedBox(height: 40),
            _GoldEarned(earned: earned, total: app.save.data.gold),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PillButton(
                  app.t('home'),
                  key: const ValueKey('btn-clear-home'),
                  w: last ? 600 : 340,
                  color: last ? C.accent : C.bgDeep,
                  textColor: last ? Colors.white : C.ink,
                  onClick: app.sfx.click,
                  onTap: () => _leaveClear(_toHome),
                ),
                if (!last) ...[
                  const SizedBox(width: 30),
                  PillButton(
                    app.t('next'),
                    key: const ValueKey('btn-next'),
                    w: 440,
                    onClick: app.sfx.click,
                    onTap: () => _leaveClear(_goNext),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _failPanel(AppServices app) => OverlayPanel(
    key: const ValueKey('overlay-fail'),
    w: 860,
    h: 820,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Label(app.t('waterOut'), size: 64, color: C.warn),
        const SizedBox(height: 20),
        Label(
          app.t('waterOutSub'),
          size: 36,
          color: C.inkSoft,
          weight: FontWeight.w500,
        ),
        const SizedBox(height: 40),
        Label(
          app.t('livesLeft', {'n': app.save.data.lives.count}),
          key: const ValueKey('fail-lives'),
          size: 38,
          color: C.inkSoft,
        ),
        const SizedBox(height: 40),
        PillButton(
          app.t('retry'),
          key: const ValueKey('btn-retry'),
          w: 600,
          onClick: app.sfx.click,
          onTap: _restart,
        ),
        const SizedBox(height: 30),
        PillButton(
          app.t('home'),
          key: const ValueKey('btn-fail-home'),
          w: 600,
          color: C.bgDeep,
          textColor: C.ink,
          onClick: app.sfx.click,
          onTap: _toHome,
        ),
      ],
    ),
  );
}

// ───────── 연출 상태 ─────────

class _Burst {
  _Burst(this.at, this.cells, this.color);
  final double at;
  final List<int> cells;
  final Color color;
}

class _Petal {
  _Petal(this.start, this.from, this.dx, this.dy, this.rot, this.color, this.k);
  final double start, dx, dy, rot;
  final Offset from;
  final Color color;
  final int k;
}

class _Fx {
  static const double zoomMs = 500, sweepAt = 650, sweepMs = 1400;

  /// 칸이 피기 시작한 시각
  final Map<int, double> bloomAt = {};
  final List<_Burst> bursts = [];

  /// 덩어리의 얼음이 깨지기 시작한 시각 (없으면 아직 얼음)
  final Map<int, double> thawAt = {};
  static const double meltMs = 380, shardMs = 520;

  /// 마무리 연출: 시작 시각, 보드 자리(전 → 후), 칸별 만개 시작 시각
  double? finaleStart;
  Rect? finaleFrom, finaleTarget;
  final Map<int, double> fullAt = {};
  final List<_Petal> petals = [];
  double? failAt;

  void reset() {
    bloomAt.clear();
    bursts.clear();
    thawAt.clear();
    finaleStart = null;
    finaleFrom = finaleTarget = null;
    fullAt.clear();
    petals.clear();
    failAt = null;
  }

  void celebrate(double now, math.Random rng, List<Color> colors) {
    final o = finaleTarget ?? Rect.zero;
    for (var k = 0; k < 40; k++) {
      petals.add(
        _Petal(
          now + k * 18,
          Offset(o.center.dx + (rng.nextDouble() - 0.5) * o.width, o.top - 40),
          (rng.nextDouble() - 0.5) * 400,
          500 + rng.nextDouble() * 500,
          (rng.nextDouble() - 0.5) * 8,
          colors[k % colors.length],
          k,
        ),
      );
    }
  }
}

// ───────── 그리기 ─────────

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.game,
    required this.fx,
    required this.origin,
    required this.cs,
    required this.outer,
    required this.now,
    required this.preview,
    required this.skinId,
  }) : super(repaint: now);

  final FloodGame game;
  final _Fx fx;
  final Offset origin;
  final double cs;
  final Rect outer;
  final ValueNotifier<double> now;
  final Set<int> preview;
  final String skinId;

  @override
  void paint(Canvas canvas, Size size) {
    final t = now.value;
    final fs = fx.finaleStart;
    final target = fx.finaleTarget;
    if (fs != null && target != null) {
      final k = ((t - fs) / _Fx.zoomMs).clamp(0.0, 1.0);
      final z = Curves.easeInOut.transform(k);
      final s = 1 + (target.width / outer.width - 1) * z;
      final c = Offset.lerp(outer.center, target.center, z)!;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(s);
      canvas.translate(-outer.center.dx, -outer.center.dy);
      _board(canvas, t);
      canvas.restore();
    } else {
      _board(canvas, t);
    }
    _petals(canvas, t);
  }

  void _board(Canvas canvas, double t) {
    final st = game.stage;
    final w = st.w;
    Rect cell(int i) => Rect.fromLTWH(
      origin.dx + (i % w) * cs,
      origin.dy + (i ~/ w) * cs,
      cs,
      cs,
    );

    final art = CellSprites.instance.bed;
    // 흙 질감 (그림이 있으면): 화단 위치에 고정해 반복
    Paint? texture(ui.Image img) => Paint()
      ..filterQuality = FilterQuality.medium
      ..shader = ImageShader(
        img,
        TileMode.repeated,
        TileMode.repeated,
        (Matrix4.identity()
              ..translateByDouble(outer.left, outer.top, 0, 1)
              ..scaleByDouble(soilScale, soilScale, 1, 1))
            .storage,
      );
    final soilPaint = art == null ? null : texture(art.soil);
    // 그림이 있으면 보드판 없이 그림 칸만 화단 (흙은 모두 기본 흙, 울타리는 그림 모양 둘레에)
    if (art == null) {
      // 나무 테를 두른 흙 화단
      final rim = math.max(8.0, (outer.width - st.w * cs) / 2 * 0.45);
      final radius = math.min(60.0, outer.shortestSide * 0.08);
      final o = RRect.fromRectAndRadius(outer, Radius.circular(radius));
      canvas.drawRRect(
        o.shift(Offset(0, rim * 0.5)),
        Paint()..color = C.boardRimDark,
      );
      canvas.drawRRect(o, Paint()..color = C.boardRim);
      final soil = RRect.fromRectAndRadius(
        outer.deflate(rim),
        Radius.circular(math.max(4.0, radius - rim)),
      );
      canvas.drawRRect(soil, Paint()..color = C.boardBg);
    }

    // 실패: 흔들림
    final fa = fx.failAt;
    if (fa != null && t - fa < 500) {
      canvas.save();
      canvas.translate(math.sin((t - fa) / 25) * 12 * (1 - (t - fa) / 500), 0);
    }

    // 흙 (2026-12-03): 핀 칸 = 일반 흙, 꽃에 맞닿은 덩어리 = 녹은 색 흙,
    // 나머지 = 색 위에 옅은 얼음. 꽃이 닿으면 얼음이 깨지며 녹는다
    final pulse = 0.5 + 0.5 * math.sin(t / 160);
    final tilled = Color.lerp(C.boardBg, Colors.white, 0.09)!;
    final fill = Paint();
    final grain = Paint();
    // 녹지 않은 얼음은 한 번에 그린다 (큰 판에서 그리기 호출 줄이기)
    final iceFill = Path();
    final iceGlint = Path();
    final iceEdge = Path();
    final small = cs < 26;
    final melting = <(Rect, double)>[];
    final tilledPath = Path();
    // 칸 색 표시: 흙 가운데 그 색 씨앗 (꽃이 나면 사라진다). 회색 씨앗에 칸 색을 곱해 한 번에
    final seedXf = <double>[], seedRect = <double>[];
    final seedCol = <int>[];
    final seedScale = art == null ? 0.0 : cs * 0.5 / art.seed.width;
    // 아직 얼어 있는 칸 (얼음 테는 얼음 덩어리 바깥 둘레에만)
    bool frozen(int i) {
      if (i < 0 || i >= st.seeds.length || st.seeds[i] < 0) return false;
      final at = fx.bloomAt[i];
      if (at != null && t >= at) return false;
      final th = fx.thawAt[game.region[i]];
      return th == null || t < th;
    }

    // 얼음 덮개 그림의 서리 테 조각 (그림 칸, 화면 칸)
    final rims = <(Rect, Rect)>[];
    final glassPaint = art == null
        ? null
        : (Paint()
            ..filterQuality = FilterQuality.medium
            ..shader = ImageShader(
              art.glass,
              TileMode.mirror,
              TileMode.mirror,
              (Matrix4.identity()
                    ..translateByDouble(outer.left, outer.top, 0, 1)
                    ..scaleByDouble(
                      cs * 3 / art.glass.width,
                      cs * 3 / art.glass.width,
                      1,
                      1,
                    ))
                  .storage,
            ));

    if (soilPaint != null) {
      // 그림 칸만 화단 흙 (기본 흙색 하나)
      for (var i = 0; i < st.seeds.length; i++) {
        if (st.seeds[i] >= 0) tilledPath.addRect(cell(i).inflate(0.5));
      }
      canvas.drawPath(tilledPath, soilPaint);
    }
    for (var i = 0; i < st.seeds.length; i++) {
      final sc = st.seeds[i];
      if (sc < 0) continue;
      final r = cell(i);
      final col = st.palette[sc];
      final at = fx.bloomAt[i];
      final open = at != null && t >= at;
      if (soilPaint != null) {
        if (open) continue;
        final sw = art!.seed.width * seedScale,
            sh = art.seed.height * seedScale;
        seedXf.addAll([
          seedScale,
          0,
          r.center.dx - sw / 2,
          r.center.dy - sh / 2,
        ]);
        seedRect.addAll([0, 0, art.seed.width + 0.0, art.seed.height + 0.0]);
        seedCol.add(col.toARGB32());
      }
      // 꽃이 나면 흙 색이 빠지며 일반 흙이 된다
      final base = open
          ? Color.lerp(col, tilled, ((t - at) / 300).clamp(0.0, 1.0))!
          : col;
      if (soilPaint != null) {
        // 흙은 아래에서 한 번에
      } else if (small) {
        fill.color = base;
        canvas.drawRect(r.inflate(0.5), fill);
      } else {
        fill.color = base;
        canvas.drawRect(r.inflate(0.5), fill);
        grain.color = _shade(base, 0.8);
        for (var k = 0; k < 3; k++) {
          canvas.drawCircle(
            Offset(
              r.left + cs * (0.12 + 0.76 * _hash(i * 5 + k)),
              r.top + cs * (0.12 + 0.76 * _hash(i * 11 + k * 3)),
            ),
            cs * 0.04,
            grain,
          );
        }
      }
      if (open) continue;
      final th = fx.thawAt[game.region[i]];
      if (th == null || t < th) {
        if (art == null) {
          _icePaths(r, iceFill, iceGlint, iceEdge);
        } else {
          // 한 장으로 이어진 얼음: 유리는 칸 무늬 없이, 서리 테는 언 땅의 둘레에만
          iceFill.addRect(r.inflate(0.5));
          final x = i % w;
          _iceRim(
            r,
            art.ice,
            up: !frozen(i - w),
            down: !frozen(i + w),
            left: x == 0 || !frozen(i - 1),
            right: x == w - 1 || !frozen(i + 1),
            out: rims,
          );
        }
      } else if (t - th < _Fx.meltMs) {
        melting.add((r, (t - th) / _Fx.meltMs));
      }
    }
    if (seedCol.isNotEmpty) {
      canvas.drawRawAtlas(
        art!.seed,
        Float32List.fromList(seedXf),
        Float32List.fromList(seedRect),
        Int32List.fromList(seedCol),
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    if (preview.isNotEmpty) {
      final pv = Path();
      for (final i in preview) {
        pv.addRect(cell(i));
      }
      canvas.drawPath(
        pv,
        Paint()..color = Colors.white.withValues(alpha: 0.12 + 0.24 * pulse),
      );
    }
    if (glassPaint != null) {
      canvas.drawPath(iceFill, glassPaint);
      final rp = Paint()..filterQuality = FilterQuality.medium;
      for (final (src, dst) in rims) {
        canvas.drawImageRect(art!.ice, src, dst, rp);
      }
    } else {
      _drawIce(canvas, iceFill, iceGlint, iceEdge, 1);
    }
    for (final (r, p) in melting) {
      // 깨지는 중: 금이 가고 얼음이 옅어진다
      final a = 1 - Curves.easeIn.transform(p);
      if (glassPaint != null) {
        canvas.drawRect(
          r.inflate(0.5),
          glassPaint..color = Colors.white.withValues(alpha: a),
        );
        glassPaint.color = Colors.white;
      } else {
        final f = Path(), g = Path(), e = Path();
        _icePaths(r, f, g, e);
        _drawIce(canvas, f, g, e, a);
      }
      final crack = Paint()
        ..color = Colors.white.withValues(alpha: 0.9 * (1 - p))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, cs * 0.05);
      final c = r.center;
      canvas.drawPath(
        Path()
          ..moveTo(r.left + cs * 0.1, r.top + cs * 0.3)
          ..lineTo(c.dx - cs * 0.08, c.dy)
          ..lineTo(c.dx + cs * 0.1, c.dy + cs * 0.05)
          ..lineTo(r.right - cs * 0.15, r.bottom - cs * 0.1)
          ..moveTo(c.dx - cs * 0.08, c.dy)
          ..lineTo(c.dx - cs * 0.05, r.bottom - cs * 0.08)
          ..moveTo(c.dx + cs * 0.1, c.dy + cs * 0.05)
          ..lineTo(r.right - cs * 0.1, r.top + cs * 0.2),
        crack,
      );
    }

    if (art != null) _outlineFence(canvas, art);

    // 꽃: 발아 → 개화 (→ 마무리 만개). 윗줄부터 그려 아랫줄 꽃이 앞에 오게
    final sprites = CellSprites.instance;
    final sprout = sprites.sproutOf(skinId);
    final bloom = sprites.bloomOf(skinId);
    final full = sprites.fullOf(skinId);
    final sproutMs = sproutPlayMs(sprout);
    for (var y = 0; y < st.h; y++) {
      final sb = sprout == null ? null : _Batch(sprout);
      final bb = bloom == null ? null : _Batch(bloom);
      final fb = full == null ? null : _Batch(full);
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        final at = fx.bloomAt[i];
        if (at == null || t < at) continue;
        final col = st.palette[st.seeds[i]];
        final c = cell(i).center;
        final e = t - at;
        if (bb == null) {
          final k = (e / 250).clamp(0.0, 1.0);
          canvas.drawCircle(c, cs * 0.45 * k, Paint()..color = col);
          continue;
        }
        final scale = cs * spriteCellScale / bloom!.size;
        final ft = fx.fullAt[i];
        if (fb != null && ft != null && t >= ft) {
          fb.add(c, scale, full!.frameAt(t - ft), col);
        } else if (sb != null && e < sproutMs) {
          sb.add(c, scale, sproutFrameAt(sprout!, e), col);
        } else {
          // 꽃이 열리며 살짝 튀어 올랐다 가라앉는다
          final k = ((e - sproutMs) / 320).clamp(0.0, 1.0);
          final pop = 1 + 0.25 * math.sin(math.pi * k);
          bb.add(c, scale * pop, bloom.frameAt(e - sproutMs), col);
        }
      }
      sb?.draw(canvas);
      bb?.draw(canvas);
      fb?.draw(canvas);
    }

    // 얼음 조각: 깨진 덩어리에서 튀어 올랐다 떨어진다 (꽃 위에)
    final shard = Paint();
    for (final MapEntry(key: reg, value: th) in fx.thawAt.entries) {
      final dt = t - th;
      if (dt < 0 || dt > _Fx.shardMs) continue;
      final p = dt / _Fx.shardMs;
      final cells = game.rCells[reg];
      final every = math.max(1, cells.length ~/ 14);
      final ss = math.max(cs, 36.0);
      shard.color = const Color(0xFFE8F6FF).withValues(alpha: 1 - p * p);
      for (var n = 0; n < cells.length; n += every) {
        final c = cell(cells[n]).center;
        for (var j = 0; j < 2; j++) {
          final ang = _hash(cells[n] * 17 + j) * math.pi * 2;
          final sp = ss * (0.35 + 0.5 * _hash(cells[n] * 29 + j));
          final pos = c.translate(
            math.cos(ang) * sp * p,
            math.sin(ang) * sp * p - ss * 0.5 * p + ss * 0.9 * p * p,
          );
          canvas.save();
          canvas.translate(pos.dx, pos.dy);
          canvas.rotate(ang + p * 6);
          canvas.drawPath(
            Path()
              ..moveTo(0, -ss * 0.09)
              ..lineTo(ss * 0.07, ss * 0.05)
              ..lineTo(-ss * 0.06, ss * 0.06)
              ..close(),
            shard,
          );
          canvas.restore();
        }
      }
    }

    // 덩어리가 다 피는 순간: 반짝임 + 꽃잎
    for (final b in fx.bursts) {
      final dt = t - b.at;
      if (dt < 0 || dt > 900) continue;
      final flash = (1 - dt / 350).clamp(0.0, 1.0);
      if (flash > 0) {
        final p = Paint()
          ..color = Colors.white.withValues(alpha: 0.45 * flash)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cs * 0.25);
        for (final c in b.cells) {
          canvas.drawCircle(cell(c).center, cs * 0.6, p);
        }
      }
      final k = dt / 900;
      final ease = 1 - (1 - k) * (1 - k);
      final petal = Paint()
        ..color = Color.lerp(
          b.color,
          Colors.white,
          0.35,
        )!.withValues(alpha: (1 - k).clamp(0.0, 1.0));
      final every = math.max(1, b.cells.length ~/ 18);
      final ps = math.max(cs, 40.0);
      for (var n = 0; n < b.cells.length; n += every) {
        final c = cell(b.cells[n]).center;
        for (var j = 0; j < 3; j++) {
          final ang = _hash(b.cells[n] * 7 + j) * math.pi * 2;
          final dist = ps * (0.4 + 0.9 * _hash(b.cells[n] * 13 + j)) * ease;
          final pos = c.translate(
            math.cos(ang) * dist,
            math.sin(ang) * dist - ps * 0.6 * ease,
          );
          canvas.save();
          canvas.translate(pos.dx, pos.dy);
          canvas.rotate(ang + k * 4);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: ps * 0.22,
              height: ps * 0.12,
            ),
            petal,
          );
          canvas.restore();
        }
      }
    }
    if (fa != null && t - fa < 500) canvas.restore();
  }

  void _petals(Canvas canvas, double t) {
    for (final p in fx.petals) {
      final v = (t - p.start) / 1400;
      if (v < 0 || v >= 1) continue;
      final pos = Offset(
        p.from.dx + p.dx * v + math.sin(v * 9 + p.k) * 30,
        p.from.dy + p.dy * v,
      );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.rot * v);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 40, height: 22),
        Paint()..color = p.color.withValues(alpha: 1 - v),
      );
      canvas.restore();
    }
  }

  /// 그림 모양 둘레 울타리 (2026-12-03): 그림 칸과 빈 칸(판 밖)이 맞닿은 변마다 울타리를 세운다.
  /// 곧은 조각은 판 원점에 맞춰 이어 붙이고, 둘레가 꺾이는 꼭짓점엔 기둥을 세워 이음매를 가린다
  void _outlineFence(Canvas canvas, BedArt a) {
    final st = game.stage, w = st.w, h = st.h;
    final f = (cs * 0.5).clamp(16.0, 48.0);
    final s = f / a.h.height;
    final hw = a.h.width * s;
    final vw = a.v.width * s, vh = a.v.height * s;
    final ox = origin.dx, oy = origin.dy;
    final p = Paint()..filterQuality = FilterQuality.medium;
    bool bed(int x, int y) =>
        x >= 0 && y >= 0 && x < w && y < h && st.seeds[y * w + x] >= 0;
    // 가로 변: y 줄 위쪽 경계 (cx 칸), 세로 변: x 줄 왼쪽 경계 (cy 칸)
    bool hEdge(int cx, int y) =>
        cx >= 0 && cx < w && bed(cx, y - 1) != bed(cx, y);
    bool vEdge(int x, int cy) =>
        cy >= 0 && cy < h && bed(x - 1, cy) != bed(x, cy);
    void src(ui.Image i, Rect dst) => canvas.drawImageRect(
      i,
      Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()),
      dst,
      p,
    );

    for (var x = 0; x <= w; x++) {
      for (var y = 0; y < h;) {
        if (!vEdge(x, y)) {
          y++;
          continue;
        }
        final y0 = y;
        while (y < h && vEdge(x, y)) {
          y++;
        }
        final cx = ox + x * cs;
        final span = Rect.fromLTRB(
          cx - vw / 2,
          oy + y0 * cs,
          cx + vw / 2,
          oy + y * cs,
        );
        canvas.save();
        canvas.clipRect(span);
        for (
          var k = ((span.top - oy) / vh).floor();
          oy + k * vh < span.bottom;
          k++
        ) {
          src(a.v, Rect.fromLTWH(span.left, oy + k * vh, vw, vh));
        }
        canvas.restore();
      }
    }
    for (var y = 0; y <= h; y++) {
      for (var x = 0; x < w;) {
        if (!hEdge(x, y)) {
          x++;
          continue;
        }
        final x0 = x;
        while (x < w && hEdge(x, y)) {
          x++;
        }
        final cy = oy + y * cs;
        final span = Rect.fromLTRB(
          ox + x0 * cs,
          cy - f / 2,
          ox + x * cs,
          cy + f / 2,
        );
        canvas.save();
        canvas.clipRect(span);
        for (
          var k = ((span.left - ox) / hw).floor();
          ox + k * hw < span.right;
          k++
        ) {
          src(a.h, Rect.fromLTWH(ox + k * hw, span.top, hw, f));
        }
        canvas.restore();
      }
    }
    final pw = a.post.width * s, ph = a.post.height * s;
    for (var y = 0; y <= h; y++) {
      for (var x = 0; x <= w; x++) {
        final hasH = hEdge(x - 1, y) || hEdge(x, y);
        final hasV = vEdge(x, y - 1) || vEdge(x, y);
        if (!hasH || !hasV) continue;
        final c = Offset(ox + x * cs, oy + y * cs);
        src(a.post, Rect.fromLTWH(c.dx - pw / 2, c.dy + f / 2 - ph, pw, ph));
      }
    }
  }

  /// 언 칸의 서리 테: 얼지 않은 쪽 변마다 얼음 그림의 테 조각을, 두 변이 만나는 바깥 모서리엔 모서리 조각을
  void _iceRim(
    Rect r,
    ui.Image ice, {
    required bool up,
    required bool down,
    required bool left,
    required bool right,
    required List<(Rect, Rect)> out,
  }) {
    if (!(up || down || left || right)) return;
    final iw = ice.width.toDouble(), ih = ice.height.toDouble();
    const rim = BedArt.iceRim, low = BedArt.iceRim + 12; // 아래 테는 고드름까지
    final th = math.max(3.0, cs * 0.22), tb = th * low / rim;
    if (up) {
      out.add((
        Rect.fromLTRB(rim, 0, iw - rim, rim),
        Rect.fromLTWH(r.left, r.top, cs, th),
      ));
    }
    if (down) {
      out.add((
        Rect.fromLTRB(rim, ih - low, iw - rim, ih),
        Rect.fromLTWH(r.left, r.bottom - tb, cs, tb),
      ));
    }
    if (left) {
      out.add((
        Rect.fromLTRB(0, rim, rim, ih - low),
        Rect.fromLTWH(r.left, r.top, th, cs),
      ));
    }
    if (right) {
      out.add((
        Rect.fromLTRB(iw - rim, rim, iw, ih - low),
        Rect.fromLTWH(r.right - th, r.top, th, cs),
      ));
    }
    if (up && left) {
      out.add((
        Rect.fromLTRB(0, 0, rim, rim),
        Rect.fromLTWH(r.left, r.top, th, th),
      ));
    }
    if (up && right) {
      out.add((
        Rect.fromLTRB(iw - rim, 0, iw, rim),
        Rect.fromLTWH(r.right - th, r.top, th, th),
      ));
    }
    if (down && left) {
      out.add((
        Rect.fromLTRB(0, ih - low, rim, ih),
        Rect.fromLTWH(r.left, r.bottom - tb, th, tb),
      ));
    }
    if (down && right) {
      out.add((
        Rect.fromLTRB(iw - rim, ih - low, iw, ih),
        Rect.fromLTWH(r.right - th, r.bottom - tb, th, tb),
      ));
    }
  }

  /// 얼음 한 칸: 옅은 하늘빛 막 + 대각선 반짝임 + 위쪽 밝은 테
  void _icePaths(Rect r, Path fill, Path glint, Path edge) {
    fill.addRect(r);
    glint
      ..moveTo(r.left + cs * 0.2, r.bottom - cs * 0.22)
      ..lineTo(r.right - cs * 0.22, r.top + cs * 0.2);
    if (cs >= 26) {
      glint
        ..moveTo(r.left + cs * 0.5, r.bottom - cs * 0.14)
        ..lineTo(r.right - cs * 0.14, r.top + cs * 0.5);
    }
    edge
      ..moveTo(r.left + cs * 0.06, r.top + cs * 0.07)
      ..lineTo(r.right - cs * 0.06, r.top + cs * 0.07);
  }

  void _drawIce(Canvas canvas, Path fill, Path glint, Path edge, double a) {
    canvas.drawPath(
      fill,
      Paint()..color = const Color(0xFFD8EEFA).withValues(alpha: 0.24 * a),
    );
    canvas.drawPath(
      glint,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5 * a)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.0, cs * 0.07),
    );
    canvas.drawPath(
      edge,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7 * a)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, cs * 0.05),
    );
  }

  static double _hash(int n) {
    var x = (n * 0x9E3779B1) & 0xFFFFFFFF;
    x ^= x >> 15;
    x = (x * 0x85EBCA77) & 0xFFFFFFFF;
    x ^= x >> 13;
    return (x & 0xFFFF) / 0xFFFF;
  }

  static Color _shade(Color c, double k) =>
      Color.from(alpha: 1, red: c.r * k, green: c.g * k, blue: c.b * k);

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

/// 한 줄의 꽃을 drawRawAtlas 로 한 번에. under → tint(꽃 색을 곱함) → light
class _Batch {
  _Batch(this.sheet);
  final SpriteSheet sheet;
  final List<double> _xf = [], _rect = [];
  final List<int> _tint = [], _white = [];

  void add(Offset center, double scale, int frame, Color color) {
    final half = sheet.size / 2 * scale;
    _xf.addAll([scale, 0, center.dx - half, center.dy - half]);
    final x = frame * sheet.size;
    _rect.addAll([x, 0, x + sheet.size, sheet.size]);
    _tint.add(color.toARGB32());
    _white.add(0xFFFFFFFF);
  }

  void draw(Canvas canvas) {
    if (_tint.isEmpty) return;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final xf = Float32List.fromList(_xf), rect = Float32List.fromList(_rect);
    for (final (img, colors) in [
      (sheet.under, _white),
      (sheet.tint, _tint),
      (sheet.light, _white),
    ]) {
      if (img == null) continue;
      canvas.drawRawAtlas(
        img,
        xf,
        rect,
        Int32List.fromList(colors),
        BlendMode.modulate,
        null,
        paint,
      );
    }
  }
}

// ───────── 작은 위젯 ─────────

class _WaterLeft extends StatelessWidget {
  const _WaterLeft({
    required this.text,
    required this.left,
    required this.limit,
  });
  final String text;
  final int left, limit;

  @override
  Widget build(BuildContext context) {
    // 물방울 줄은 글자 옆 620 안에 맞춘다. 너무 작아지면 (한도 28 넘음) 글자만
    final s = math.min(58.0, 620 / math.max(1, limit));
    if (s < 22) {
      return Label(
        text,
        key: const ValueKey('water-left'),
        size: 46,
        color: C.water,
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Label(
          text,
          key: const ValueKey('water-left'),
          size: 46,
          color: C.water,
        ),
        const SizedBox(width: 20),
        for (var i = 0; i < limit; i++)
          Icon(
            Icons.water_drop_rounded,
            size: s,
            color: i < left ? C.water : C.locked,
          ),
      ],
    );
  }
}

class _ColorChip extends StatelessWidget {
  const _ColorChip({
    super.key,
    required this.color,
    required this.selected,
    required this.size,
    required this.height,
    required this.onTap,
  });
  final Color color;
  final bool selected;
  final double size, height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = selected ? size * 1.18 : size;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size * 1.18 + 8,
        height: height,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: d,
            height: d,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? C.ink : const Color(0x33000000),
                width: selected ? 10 : 4,
              ),
            ),
            // 고른 색에는 물방울: 한 번 더 누르면 물을 준다
            child: selected
                ? Icon(
                    Icons.water_drop_rounded,
                    size: size * 0.5,
                    color: color.computeLuminance() > 0.5
                        ? C.ink
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// 다 핀 색 동그라미: 살짝 부풀었다가 뿅 줄어들고, 자리도 접혀 옆 동그라미들이 당겨 온다
class _PopOut extends StatelessWidget {
  const _PopOut({
    super.key,
    required this.gone,
    required this.width,
    required this.height,
    required this.child,
  });
  final bool gone;
  final double width, height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: gone ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 420),
      builder: (context, p, child) {
        if (p >= 1) return const SizedBox.shrink();
        // 0~0.3: 1 → 1.3 부풀기, 0.3~1: 1.3 → 0 줄기 (자리는 0.45부터 접힌다)
        final scale = p < 0.3
            ? 1 + p / 0.3 * 0.3
            : 1.3 * Curves.easeIn.transform(1 - (p - 0.3) / 0.7);
        final fold = p < 0.45
            ? 1.0
            : 1 - Curves.easeInOut.transform((p - 0.45) / 0.55);
        return IgnorePointer(
          ignoring: gone,
          child: SizedBox(
            width: width * fold,
            height: height,
            child: OverflowBox(
              maxWidth: width,
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

class _GoldEarned extends StatelessWidget {
  const _GoldEarned({required this.earned, required this.total});
  final int earned, total;

  @override
  Widget build(BuildContext context) {
    final app = AppServices.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: earned.toDouble()),
      duration: const Duration(milliseconds: 700),
      builder: (context, v, _) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CoinIcon(size: 64),
              const SizedBox(width: 14),
              Label(
                app.t('goldEarned', {'n': v.round()}),
                key: const ValueKey('gold-earned'),
                size: 52,
                color: C.goldDark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Label(
            '${app.t('gold')} ${total - earned + v.round()}',
            key: const ValueKey('gold-total'),
            size: 36,
            color: C.inkSoft,
            weight: FontWeight.w500,
          ),
        ],
      ),
    );
  }
}

class _FinaleTitle extends StatefulWidget {
  const _FinaleTitle({required this.text});
  final String text;

  @override
  State<_FinaleTitle> createState() => _FinaleTitleState();
}

class _FinaleTitleState extends State<_FinaleTitle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (context, child) {
      final t = _a.value;
      final scale = Curves.elasticOut.transform(t) * 0.6 + 0.4;
      return Opacity(
        opacity: (t * 3).clamp(0.0, 1.0),
        child: Transform.scale(scale: scale, child: child),
      );
    },
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        widget.text,
        key: const ValueKey('full-bloom'),
        style: const TextStyle(
          fontSize: 150,
          fontWeight: FontWeight.w900,
          letterSpacing: 8,
          color: Colors.white,
          shadows: [
            Shadow(color: C.accentDark, blurRadius: 0, offset: Offset(0, 8)),
            Shadow(color: Color(0xAA2A7E3B), blurRadius: 40),
          ],
        ),
      ),
    ),
  );
}
