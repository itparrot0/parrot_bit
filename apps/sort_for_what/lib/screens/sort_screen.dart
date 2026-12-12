// 정리 판 화면 (2026-12-12). 바깥 틀(일시정지·완성·실패·아이템 줄·배너)은 StageShell,
// 여기는 그릇과 옮기는 것만 그린다 (그림은 쓰는 테마가 — lib/themes/). 그릇을 탭해 고르면 맨 위 같은 것들이
// 들려 올라가고, 다른 그릇을 탭하면 옮긴다. 매 프레임 목표 자리로 부드럽게 따라간다.
// 더 옮길 곳이 없으면 테마의 게임 오버 연출이 끝난 뒤 실패 패널([다시 하기] [홈])이 뜬다 — 이어 하기는 없다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../domain/sort.dart';
import '../themes/sort_theme.dart';

class SortScreen extends StatefulWidget {
  const SortScreen({
    super.key,
    required this.stage,
    this.debug = false,
    @visibleForTesting this.levelForTest,
  });
  final int stage;
  final bool debug;

  /// 테스트: 생성기 대신 이 판
  final SortLevel? levelForTest;

  @override
  State<SortScreen> createState() => SortScreenState();
}

/// 판 안 자리 계산 (판 크기·화분 수 → 화분 자리)
class SortLayout {
  /// [headroom] = 그릇 위로 더 쓰는 높이 (화분 폭 배수 — 뚜껑이 있는 그릇)
  SortLayout(this.size, this.count, {this.headroom = 0}) {
    final rows = count > 5 ? 2 : 1;
    final per = (count / rows).ceil();
    colW = size.width / per;
    // 화분 폭 pw, 꽃 한 칸 높이 sh = pw * .82, 화분 높이 = cap*sh + 받침
    pw = math.min(
      math.min(colW * .74, 200.0),
      size.height / (rows * (potCap * .82 + .45 + headroom) + (rows - 1) * 1.1 + 1.2),
    );
    sh = pw * .82;
    final potH = potCap * sh + pw * (.45 + headroom);
    final gap = sh * 1.3;
    final total = rows * potH + (rows - 1) * gap;
    final top = (size.height - total) / 2 + sh * .6 + pw * headroom;
    centers = [
      for (var i = 0; i < count; i++)
        () {
          final row = i ~/ per, col = i % per;
          final n = math.min(per, count - row * per);
          return Offset(
            size.width / 2 + (col - (n - 1) / 2) * colW,
            top + row * (potH + gap) + potCap * sh,
          );
        }(),
    ];
  }
  final Size size;
  final int count;
  final double headroom;
  late final double colW, pw, sh;

  /// 화분마다 (가운데 x, 꽃이 놓이는 바닥 y)
  late final List<Offset> centers;

  Offset flower(int pot, int k, {bool lifted = false}) {
    final c = centers[pot];
    return Offset(c.dx, c.dy - (k + .5) * sh - 6 - (lifted ? sh * .8 : 0));
  }

  int? potAt(Offset p) {
    for (var i = 0; i < count; i++) {
      final c = centers[i];
      if ((p.dx - c.dx).abs() < colW / 2 &&
          p.dy > c.dy - potCap * sh - pw * headroom - sh * 1.2 &&
          p.dy < c.dy + pw * .6) {
        return i;
      }
    }
    return null;
  }
}

class SortScreenState extends State<SortScreen>
    with SingleTickerProviderStateMixin {
  late final SortLevel level = widget.levelForTest ?? generateSort(widget.stage);
  late final SortGame game = SortGame(level);
  final _shell = GlobalKey<StageShellState>();
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker;
  SortLayout? _layout;

  /// 고른 화분 (없으면 -1)
  int selected = -1;

  late List<Offset?> _pos = List.filled(game.kind.length, null);
  final Map<int, double> _doneAt = {};
  int _shakePot = -1;
  double _shakeAt = -1e9;
  double _now = 0, _last = 0;

  /// 게임 오버 연출 시작 시각 (없으면 연출 없음)
  double? _endAt;

  /// 쓰는 테마 (화면을 만들 때 정한다)
  SortTheme theme = sortThemes.first;
  bool _themeSet = false;

  MetaServices get app => MetaServices.of(context);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1000;
    SortTheme.animMs = _now;
    final dt = math.min(50.0, _now - _last) / 1000;
    _last = _now;
    final L = _layout;
    if (L == null || L.count != game.pots.length) return;
    final f = 1 - math.exp(-dt * 16);
    for (var p = 0; p < game.pots.length; p++) {
      final pot = game.pots[p];
      final r = game.run(p);
      for (var k = 0; k < pot.length; k++) {
        final id = pot[k];
        final t = L.flower(p, k, lifted: p == selected && k >= pot.length - r);
        final cur = _pos[id];
        _pos[id] = cur == null ? t : Offset.lerp(cur, t, f);
      }
    }
    _frame.value++;
  }

  void _restart() {
    game.reset();
    _pos = List.filled(game.kind.length, null);
    _doneAt.clear();
    _endAt = null;
    selected = -1;
    setState(() {});
  }

  void _tap(Offset p) {
    final L = _layout, shell = _shell.currentState;
    if (L == null || shell == null || shell.blocked) return;
    final i = L.potAt(p);
    if (i == null) {
      setState(() => selected = -1);
      return;
    }
    tapPot(i);
  }

  @visibleForTesting
  SortLayout? get layoutForTest => _layout;

  /// 화분 [i] 를 탭 (테스트도 부른다)
  void tapPot(int i) {
    if (selected < 0) {
      if (game.selectable(i)) {
        app.sfx.tap();
        setState(() => selected = i);
      }
      return;
    }
    if (i == selected) {
      setState(() => selected = -1);
      return;
    }
    final from = selected;
    if (game.move(from, i) == 0) {
      app.sfx.deny();
      _shakePot = i;
      _shakeAt = _now;
      setState(() => selected = game.selectable(i) ? i : -1);
      return;
    }
    app.sfx.tap();
    selected = -1;
    if (game.full(i)) {
      _doneAt[i] = _now + 150;
      Future<void>.delayed(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        app.sfx.match();
        app.haptics.light();
      });
    }
    setState(() {});
    if (game.won) {
      _shell.currentState?.clear(delayMs: 800);
    } else if (!game.hasMoves) {
      _gameOver();
    }
  }

  /// 더 옮길 곳이 없음: 잠깐 멈췄다가 테마의 끝 연출 → 실패 패널
  void _gameOver() {
    const pause = 350;
    _endAt = _now + pause;
    _shell.currentState?.fail(
      'failTitle',
      'failSub',
      delayMs: pause + theme.endingMs + 300,
    );
  }

  /// 게임 오버 연출 진행 0~1 (연출 전이면 0)
  double get endProgress {
    final at = _endAt;
    if (at == null || _now <= at) return 0;
    return ((_now - at) / theme.endingMs).clamp(0.0, 1.0);
  }

  void _afterItem() {
    _doneAt.removeWhere((p, _) => p >= game.pots.length || !game.full(p));
    selected = -1;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    if (!_themeSet) {
      _themeSet = true;
      theme = themeFor(app.skin);
    }
    return StageShell(
      key: _shell,
      stage: widget.stage,
      debug: widget.debug,
      status: app.t('status', {'n': game.done, 'total': game.colors}),
      background: ThemeBackground(theme),
      textColor: theme.text,
      softTextColor: theme.softText,
      onRestart: _restart,
      next: (n, {debug = false}) => SortScreen(stage: n, debug: debug),
      items: [
        StageItem(
          'undo',
          canUse: () => game.canUndo,
          use: () {
            game.undo();
            _afterItem();
          },
        ),
        StageItem(
          'pot',
          canUse: () => game.canAddPot,
          use: () {
            game.addPot();
            _afterItem();
          },
        ),
      ],
      board: (context, size) {
        if (_layout?.size != size || _layout?.count != game.pots.length) {
          _layout = SortLayout(size, game.pots.length, headroom: theme.potHeadroom);
        }
        return GestureDetector(
          key: const ValueKey('board'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _tap(d.localPosition),
          child: CustomPaint(size: size, painter: _SortPainter(this, _frame)),
        );
      },
    );
  }
}

class _SortPainter extends CustomPainter {
  _SortPainter(this.s, Listenable frame) : super(repaint: frame);
  final SortScreenState s;

  @override
  void paint(Canvas canvas, Size size) {
    final L = s._layout;
    final g = s.game;
    if (L == null || L.count != g.pots.length) return;
    final th = s.theme;
    final end = s.endProgress;
    PotBox boxOf(int i) => (base: L.centers[i], pw: L.pw, sh: L.sh);
    for (var i = 0; i < g.pots.length; i++) {
      var box = boxOf(i);
      final since = s._now - s._shakeAt;
      if (s._shakePot == i && since < 300) {
        box = (
          base: box.base.translate(math.sin(since / 25) * 10 * (1 - since / 300), 0),
          pw: box.pw,
          sh: box.sh,
        );
      }
      th.paintPot(
        canvas,
        box,
        selected: s.selected == i,
        done: g.full(i),
        end: end,
      );
    }
    final r = L.sh * .44;
    for (var i = 0; i < g.pots.length; i++) {
      final done = g.full(i);
      final at = s._doneAt[i];
      for (var k = 0; k < g.pots[i].length; k++) {
        final id = g.pots[i][k];
        final p = s._pos[id];
        if (p == null) continue;
        var sc = 1.0;
        if (done && at != null) {
          final q = (s._now - at) / 400;
          if (q > 0 && q < 1) sc = 1 + math.sin(q * math.pi) * .25;
        }
        if (end <= 0) {
          th.paintItem(canvas, g.kind[id], p, r * sc, seed: id);
          continue;
        }
        final pose = th.endPose(
          end,
          pot: i,
          k: k,
          pots: g.pots.length,
          box: boxOf(i),
          board: size,
        );
        if (pose.alpha <= 0) continue;
        canvas.save();
        canvas.translate(p.dx + pose.offset.dx, p.dy + pose.offset.dy);
        canvas.rotate(pose.rot);
        canvas.scale(pose.sx, pose.sy);
        if (pose.alpha < 1) {
          canvas.saveLayer(
            Rect.fromCircle(center: Offset.zero, radius: r * 2),
            Paint()..color = Color.fromRGBO(0, 0, 0, pose.alpha),
          );
        }
        th.paintItem(canvas, g.kind[id], Offset.zero, r, fade: pose.fade, seed: id);
        if (pose.alpha < 1) canvas.restore();
        canvas.restore();
      }
    }
    if (end > 0) th.paintEndingOverlay(canvas, size, end);
  }

  @override
  bool shouldRepaint(_SortPainter old) => false;
}
