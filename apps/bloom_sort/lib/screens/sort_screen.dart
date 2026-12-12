// 화분 정리 판 화면 (2026-12-12). 바깥 틀(일시정지·완성·실패·아이템 줄·배너)은 StageShell,
// 여기는 화분과 꽃만 그린다. 화분을 탭해 고르면 맨 위 같은 꽃들이 들려 올라가고, 다른 화분을 탭하면 옮긴다.
// 꽃은 매 프레임 목표 자리로 부드럽게 따라간다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../domain/sort.dart';

class SortScreen extends StatefulWidget {
  const SortScreen({super.key, required this.stage, this.debug = false});
  final int stage;
  final bool debug;

  @override
  State<SortScreen> createState() => SortScreenState();
}

/// 판 안 자리 계산 (판 크기·화분 수 → 화분 자리)
class SortLayout {
  SortLayout(this.size, this.count) {
    final rows = count > 5 ? 2 : 1;
    final per = (count / rows).ceil();
    colW = size.width / per;
    // 화분 폭 pw, 꽃 한 칸 높이 sh = pw * .82, 화분 높이 = cap*sh + 받침
    pw = math.min(
      math.min(colW * .74, 200.0),
      size.height / (rows * (potCap * .82 + .45) + (rows - 1) * 1.1 + 1.2),
    );
    sh = pw * .82;
    final potH = potCap * sh + pw * .45;
    final gap = sh * 1.3;
    final total = rows * potH + (rows - 1) * gap;
    final top = (size.height - total) / 2 + sh * .6;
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
          p.dy > c.dy - potCap * sh - sh * 1.2 &&
          p.dy < c.dy + pw * .6) {
        return i;
      }
    }
    return null;
  }
}

class SortScreenState extends State<SortScreen>
    with SingleTickerProviderStateMixin {
  late final SortLevel level = generateSort(widget.stage);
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
      _shell.currentState?.fail('failTitle', 'failSub');
    }
  }

  void _afterItem() {
    _doneAt.removeWhere((p, _) => p >= game.pots.length || !game.full(p));
    selected = -1;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    return StageShell(
      key: _shell,
      stage: widget.stage,
      debug: widget.debug,
      status: app.t('status', {'n': game.done, 'total': game.colors}),
      rescueItems: const {'undo', 'pot'},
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
          _layout = SortLayout(size, game.pots.length);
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
    final pw = L.pw, sh = L.sh;
    for (var i = 0; i < g.pots.length; i++) {
      var c = L.centers[i];
      final since = s._now - s._shakeAt;
      if (s._shakePot == i && since < 300) {
        c = c.translate(math.sin(since / 25) * 10 * (1 - since / 300), 0);
      }
      final sel = s.selected == i;
      // 유리 화분 몸통
      final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - pw / 2, c.dy - potCap * sh - 14, pw, potCap * sh + 14),
        Radius.circular(pw * .28),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0x40FFFFFF));
      canvas.drawRRect(
        body,
        Paint()
          ..color = sel ? const Color(0xFFFFD84A) : const Color(0xA0FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = sel ? 8 : 4,
      );
      // 흙 받침 (테라코타)
      final base = Path()
        ..moveTo(c.dx - pw * .62, c.dy)
        ..lineTo(c.dx + pw * .62, c.dy)
        ..lineTo(c.dx + pw * .46, c.dy + pw * .42)
        ..lineTo(c.dx - pw * .46, c.dy + pw * .42)
        ..close();
      canvas.drawPath(base, Paint()..color = const Color(0xFFC8693C));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(c.dx - pw * .66, c.dy - 4, pw * 1.32, pw * .14),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFFA9532D),
      );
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
        paintFlower(canvas, g.kind[id], p, sh * .44 * sc);
      }
      if (done) {
        final leaf = Paint()..color = const Color(0xFF3F9A46);
        for (final d in const [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(c.dx + d * pw * .42, c.dy - potCap * sh - 10);
          canvas.rotate(d * .6);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: pw * .52, height: pw * .24),
            leaf,
          );
          canvas.restore();
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SortPainter old) => false;
}
