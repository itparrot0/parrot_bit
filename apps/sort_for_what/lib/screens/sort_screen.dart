// 정리 판 화면 (2026-12-12). 바깥 틀(일시정지·완성·실패·아이템 줄·배너)은 StageShell,
// 여기는 그릇과 옮기는 것만 그린다 (그림은 쓰는 테마가 — lib/themes/). 그릇을 탭해 고르면 맨 위 같은 것들이
// 들려 올라가고, 다른 그릇을 탭하면 옮긴다. 매 프레임 목표 자리로 부드럽게 따라간다.
// 1판에서는 처음 두 수를 손가락이 안내한다 (고를 그릇 → 놓을 그릇, [SortGame.hint]).
// 옮길 때는 그릇 위로 올라가 옆으로 건너간 뒤 내려앉는다 ([_Flight]).
// 더 옮길 곳이 없으면 테마의 게임 오버 연출이 끝난 뒤 실패 패널([다시 하기] [홈])이 뜬다 — 이어 하기는 없다.
// 옮길 곳은 남았지만 더는 풀 수 없게 되면 (옮길 때마다 검사) 판 아래에 막힘 알림이 뜬다:
// 되돌리기·그릇 추가로 벗어나거나 [포기]로 게임 오버.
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
  /// [span] = 그릇 하나가 차지하는 가로 폭 (화분 폭 배수).
  /// 한 줄과 두 줄 가운데 그릇이 더 크게 들어가는 쪽을 고른다 (2026-12-13)
  SortLayout(this.size, this.count, {this.headroom = 0, this.span = 1.35}) {
    double fit(int rows) {
      final per = (count / rows).ceil();
      return math.min(
        math.min(size.width / per / span, maxPotW),
        size.height / (rows * (potCap * .82 + .45 + headroom) + (rows - 1) * 1.1 + 1.2),
      );
    }

    final rows = count >= 4 && fit(2) > fit(1) + .5 ? 2 : 1;
    final per = (count / rows).ceil();
    colW = size.width / per;
    pw = fit(rows);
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
  final double headroom, span;

  /// 그릇 폭의 위 끝 (그릇이 적은 판에서 너무 커지지 않게)
  static const maxPotW = 260.0;
  late final double colW, pw, sh;

  /// 화분마다 (가운데 x, 꽃이 놓이는 바닥 y)
  late final List<Offset> centers;

  Offset flower(int pot, int k, {bool lifted = false}) {
    final c = centers[pot];
    return Offset(c.dx, c.dy - (k + .5) * sh - 6 - (lifted ? sh * .8 : 0));
  }

  /// 그릇 [pot] 위쪽, 옮기는 것이 넘어가는 높이 (뚜껑 위)
  double above(int pot) =>
      centers[pot].dy - potCap * sh - pw * headroom - sh * .5;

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

  /// 하나하나가 지금 든 그릇 (바뀌면 날아서 옮긴다)과 날아가는 길
  late List<int?> _potOf = List.filled(game.kind.length, null);
  final Map<int, _Flight> _fly = {};

  /// 옮길 곳은 있지만 더는 풀 수 없다 (막힘 알림을 띄운다)
  bool deadEnd = false;

  /// 첫 판 손가락 안내: 남은 안내 횟수와 지금 권하는 수 (그릇 a → b)
  late int _guide = widget.stage == 1 && !widget.debug ? 2 : 0;
  (int, int)? _hint;

  /// 손가락이 가리킬 그릇 (없으면 null): 고르기 전엔 옮길 그릇, 고른 뒤엔 놓을 그릇
  int? get guidePot {
    final h = _hint;
    if (_guide <= 0 || h == null || _endAt != null || deadEnd) return null;
    if (_shell.currentState?.blocked ?? false) return null;
    return selected == h.$1 ? h.$2 : h.$1;
  }

  void _refreshHint() => _hint = _guide > 0 ? game.hint : null;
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
    _refreshHint();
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
        final was = _potOf[id];
        _potOf[id] = p;
        if (cur == null) {
          _pos[id] = t;
          continue;
        }
        if (was != null && was != p && was < L.count) {
          // 그릇이 바뀌었다: 위로 → 옆으로 → 아래로. 위에 있는 것부터 차례로 떠난다
          _fly[id] = _Flight(
            start: _now + (pot.length - 1 - k) * 45,
            from: cur,
            upY: math.min(L.above(was), cur.dy),
            overY: L.above(p),
          );
        }
        final fl = _fly[id];
        if (fl == null) {
          _pos[id] = Offset.lerp(cur, t, f);
        } else {
          final q = (_now - fl.start) / _Flight.ms;
          if (q >= 1) {
            _fly.remove(id);
            _pos[id] = t;
          } else if (q > 0) {
            _pos[id] = fl.at(q, t);
          }
        }
      }
    }
    _frame.value++;
  }

  void _restart() {
    game.reset();
    _pos = List.filled(game.kind.length, null);
    _potOf = List.filled(game.kind.length, null);
    _fly.clear();
    deadEnd = false;
    _refreshHint();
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

  @visibleForTesting
  Offset? posForTest(int id) => _pos[id];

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
    if (_guide > 0) _guide--;
    _refreshHint();
    if (game.full(i)) {
      _doneAt[i] = _now + _Flight.ms;
      Future<void>.delayed(Duration(milliseconds: _Flight.ms.round()), () {
        if (!mounted) return;
        app.sfx.match();
        app.haptics.light();
      });
    }
    setState(() {});
    if (game.won) {
      _shell.currentState?.clear(delayMs: 1000);
    } else if (!game.hasMoves) {
      _gameOver();
    } else {
      _checkDeadEnd();
    }
  }

  /// 옮길 곳은 남았지만 더는 풀 수 없으면 알린다 (되돌리기·그릇 추가로 벗어날 수 있다)
  void _checkDeadEnd() {
    final dead = game.deadEnd;
    if (dead && !deadEnd) app.sfx.deny();
    if (dead != deadEnd) setState(() => deadEnd = dead);
  }

  /// 막힘 알림의 [포기]: 게임 오버
  void giveUp() {
    if (_shell.currentState?.blocked ?? true) return;
    setState(() {
      deadEnd = false;
      selected = -1;
    });
    _gameOver();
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

  Widget _stuckNotice(MetaServices app) => Container(
    key: const ValueKey('stuck-notice'),
    padding: const EdgeInsets.fromLTRB(40, 14, 16, 14),
    decoration: BoxDecoration(
      color: const Color(0xF2D9363E),
      borderRadius: BorderRadius.circular(60),
      border: Border.all(color: Colors.white, width: 5),
      boxShadow: const [
        BoxShadow(color: Color(0x40000000), offset: Offset(0, 8), blurRadius: 14),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          app.t('stuck'),
          style: textStyle(36, color: Colors.white, weight: FontWeight.w800, height: 1.25),
        ),
        const SizedBox(width: 28),
        PillButton(
          app.t('giveUp'),
          key: const ValueKey('btn-give-up'),
          w: 190,
          h: 96,
          size: 36,
          radius: 40,
          color: Colors.white,
          textColor: const Color(0xFFB3262D),
          onClick: app.sfx.click,
          onTap: giveUp,
        ),
      ],
    ),
  );

  void _afterItem() {
    _doneAt.removeWhere((p, _) => p >= game.pots.length || !game.full(p));
    selected = -1;
    _refreshHint();
    setState(() {});
    _checkDeadEnd();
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
      status: (widget.levelForTest == null && planFor(widget.stage).tier == Tier.hard
              ? '${app.t('hardStage')} · '
              : '') +
          app.t('status', {'n': game.done, 'total': game.colors}),
      background: ThemeBackground(theme),
      textColor: theme.text,
      softTextColor: theme.softText,
      onRestart: _restart,
      next: (n, {debug = false}) => SortScreen(stage: n, debug: debug),
      items: [
        StageItem(
          'undo',
          // 막혔을 때: 되돌릴 수 있으면 되돌리기, 아니면 그릇 추가에 눈길을 끈다
          highlight: () => deadEnd && game.canUndo,
          canUse: () => game.canUndo,
          use: () {
            game.undo();
            _afterItem();
          },
        ),
        StageItem(
          'pot',
          highlight: () => deadEnd && !game.canUndo && game.canAddPot,
          canUse: () => game.canAddPot,
          use: () {
            game.addPot();
            _afterItem();
          },
        ),
      ],
      board: (context, size) {
        if (_layout?.size != size || _layout?.count != game.pots.length) {
          _layout = SortLayout(
            size,
            game.pots.length,
            headroom: theme.potHeadroom,
            span: theme.potSpan,
          );
        }
        return Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              key: const ValueKey('board'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _tap(d.localPosition),
              child: CustomPaint(size: size, painter: _SortPainter(this, _frame)),
            ),
            if (guidePot != null)
              Positioned(
                left: 0,
                right: 0,
                top: -14,
                child: Center(
                  child: IgnorePointer(
                    child: Container(
                      key: const ValueKey('guide-text'),
                      padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 18),
                      decoration: BoxDecoration(
                        color: const Color(0xE6162433),
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: const Color(0x88FFFFFF), width: 4),
                      ),
                      child: Text(
                        app.t(selected == _hint!.$1 ? 'guideDrop' : 'guidePick'),
                        style: textStyle(42, color: Colors.white, weight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            if (deadEnd && _endAt == null)
              Positioned(
                left: 0,
                right: 0,
                bottom: -6,
                child: Center(child: _stuckNotice(app)),
              ),
          ],
        );
      },
    );
  }
}

/// 옮기는 길: 지금 자리 → 그릇 위로 → 새 그릇 위로 → 제자리
class _Flight {
  _Flight({required this.start, required this.from, required this.upY, required this.overY});

  /// 한 번 옮기는 시간
  static const ms = 420.0;
  final double start, upY, overY;
  final Offset from;

  Offset at(double q, Offset to) {
    final pts = [from, Offset(from.dx, upY), Offset(to.dx, overY), to];
    final len = [for (var i = 0; i < 3; i++) (pts[i + 1] - pts[i]).distance];
    final total = len[0] + len[1] + len[2];
    if (total <= 0) return to;
    var d = Curves.easeInOut.transform(q.clamp(0.0, 1.0)) * total;
    for (var i = 0; i < 3; i++) {
      if (d <= len[i] || i == 2) {
        return Offset.lerp(pts[i], pts[i + 1], len[i] <= 0 ? 1 : (d / len[i]).clamp(0.0, 1.0))!;
      }
      d -= len[i];
    }
    return to;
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
        doneT: s._doneAt[i] == null
            ? 1
            : ((s._now - s._doneAt[i]!) / 450).clamp(0.0, 1.0),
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
    final gp = s.guidePot;
    if (gp != null && gp < L.count) _finger(canvas, L, gp);
  }

  /// 손가락 안내: 그릇 가운데를 톡톡 누르는 손 + 퍼지는 동그라미
  void _finger(Canvas canvas, SortLayout L, int pot) {
    final c = L.centers[pot];
    final at = Offset(c.dx, c.dy - potCap * L.sh * .45);
    final q = (s._now / 900) % 1; // 누르는 박자
    final press = math.sin(q * math.pi);
    canvas.drawCircle(
      at,
      L.pw * (.25 + .35 * q),
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, .7 * (1 - q))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
    const icon = Icons.touch_app_rounded;
    final size = L.pw * 1.1;
    final tip = at + Offset(0, (1 - press) * L.sh * .3);
    for (final (color, d, blur) in [
      (const Color(0xAA000000), const Offset(0, 8), 10.0),
      (Colors.white, Offset.zero, 0.0),
    ]) {
      final tp = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            foreground: Paint()
              ..color = color
              ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null,
          ),
        ),
      )..layout();
      // 아이콘의 손가락 끝(위쪽 가운데에서 조금 왼쪽)이 누르는 자리에 오게
      tp.paint(canvas, tip + d - Offset(tp.width * .42, tp.height * .08));
    }
  }

  @override
  bool shouldRepaint(_SortPainter old) => false;
}
