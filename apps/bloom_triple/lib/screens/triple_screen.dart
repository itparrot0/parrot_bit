// 꽃 세 송이 모으기 판 화면 (2026-12-12). 바깥 틀(일시정지·완성·실패·아이템 줄·배너)은 StageShell,
// 여기는 판(화단 + 꺼낸 줄 + 바구니)만 그린다. 타일은 매 프레임 목표 자리로 부드럽게 따라간다.
import 'dart:math' as math;

import 'package:core_utils/core_utils.dart';
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../domain/triple.dart';

class TripleScreen extends StatefulWidget {
  const TripleScreen({super.key, required this.stage, this.debug = false});
  final int stage;
  final bool debug;

  @override
  State<TripleScreen> createState() => TripleScreenState();
}

/// 판 안 자리 계산 (판 크기 → 타일·바구니 자리)
class TripleLayout {
  TripleLayout(this.size, TripleLevel l) {
    slot = math.min(size.width / 7.4, 150.0);
    trayTop = size.height - slot - 24;
    heldTop = trayTop - slot - 34;
    final areaH = heldTop - 24;
    ts = math.min(
      math.min(size.width / (l.cols + .3), areaH / (l.rows + .3)),
      200.0,
    );
    x0 = (size.width - l.cols * ts) / 2;
    y0 = (areaH - l.rows * ts) / 2;
    trayLeft = (size.width - trayCap * slot) / 2;
  }
  final Size size;
  late final double slot, trayTop, heldTop, ts, x0, y0, trayLeft;

  Offset board(TileSpec t) => Offset(
    x0 + (t.x + 1) * ts / 2,
    y0 + (t.y + 1) * ts / 2 - t.layer * 5,
  );
  Offset traySlot(int k) => Offset(trayLeft + (k + .5) * slot, trayTop + slot / 2);
  Offset heldSlot(int k) =>
      Offset(size.width / 2 + (k - 1) * slot * 1.08, heldTop + slot / 2);
}

class TripleScreenState extends State<TripleScreen>
    with SingleTickerProviderStateMixin {
  late final TripleLevel level = generateTriple(widget.stage);
  late final TripleGame game = TripleGame(level);
  final _shell = GlobalKey<StageShellState>();
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker;
  TripleLayout? _layout;

  // 타일별 그리는 자리·크기 (목표를 따라간다), 꽃다발로 사라진 자리와 시각
  late List<Offset?> _pos = List.filled(game.total, null);
  late List<double> _size = List.filled(game.total, 0);
  late List<int> _goneSlot = List.filled(game.total, 0);
  late List<double> _goneAt = List.filled(game.total, -1);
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
    if (L == null) return;
    final f = 1 - math.exp(-dt * 16);
    for (var i = 0; i < game.total; i++) {
      final (target, size) = _target(L, i);
      final p = _pos[i];
      if (p == null) {
        _pos[i] = target;
        _size[i] = size;
      } else {
        _pos[i] = Offset.lerp(p, target, f);
        _size[i] += (size - _size[i]) * f;
      }
    }
    _frame.value++;
  }

  (Offset, double) _target(TripleLayout L, int i) => switch (game.st[i]) {
    TileState.board => (L.board(level.tiles[i]), L.ts),
    TileState.held => (L.heldSlot(game.held.indexOf(i)), L.slot * .92),
    TileState.tray => (L.traySlot(game.tray.indexOf(i)), L.slot * .92),
    TileState.gone => (L.traySlot(_goneSlot[i]), L.slot * .92),
  };

  void _restart() {
    game.reset();
    _pos = List.filled(game.total, null);
    _size = List.filled(game.total, 0);
    _goneSlot = List.filled(game.total, 0);
    _goneAt = List.filled(game.total, -1);
    setState(() {});
  }

  void _tap(Offset p) {
    final L = _layout, shell = _shell.currentState;
    if (L == null || shell == null || shell.blocked || game.stuck) return;
    bool hit(int i, Offset c, double size) =>
        (p.dx - c.dx).abs() < size / 2 && (p.dy - c.dy).abs() < size / 2;
    int? found;
    for (final i in game.held) {
      if (hit(i, L.heldSlot(game.held.indexOf(i)), L.slot)) found = i;
    }
    if (found == null) {
      final ids = [
        for (var i = 0; i < game.total; i++)
          if (game.st[i] == TileState.board) i,
      ]..sort((a, b) => level.tiles[b].layer - level.tiles[a].layer);
      for (final i in ids) {
        if (hit(i, L.board(level.tiles[i]), L.ts)) {
          found = i;
          break;
        }
      }
    }
    if (found == null) return;
    if (!game.isFree(found)) {
      app.sfx.deny();
      return;
    }
    _pick(found);
  }

  /// 테스트: 판 위 타일 [i] 를 탭한 것과 같다
  @visibleForTesting
  void pickForTest(int i) => _pick(i);

  void _pick(int i) {
    // 바구니에 끼워 넣을 자리 (꽃다발로 사라질 자리 계산용)
    final k = game.kinds[i];
    final ins = List.of(game.tray);
    ins.insert(ins.lastIndexWhere((j) => game.kinds[j] == k) + 1, i);
    final r = game.pick(i);
    if (r == null) return;
    if (r.matched.isEmpty) {
      app.sfx.tap();
    } else {
      for (final j in r.matched) {
        _goneSlot[j] = ins.indexOf(j);
        _goneAt[j] = _now + 200;
      }
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (!mounted) return;
        app.sfx.match();
        app.haptics.light();
      });
    }
    setState(() {});
    if (game.won) {
      _shell.currentState?.clear(delayMs: 700);
    } else if (game.stuck) {
      _shell.currentState?.fail('failTitle', 'failSub');
    }
  }

  void _afterItem() {
    for (var i = 0; i < game.total; i++) {
      if (game.st[i] != TileState.gone) _goneAt[i] = -1;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = MetaServices.of(context);
    return StageShell(
      key: _shell,
      stage: widget.stage,
      debug: widget.debug,
      status: app.t('status', {
        'n': game.bouquets,
        'total': game.total ~/ 3,
        'tray': game.tray.length,
      }),
      rescueItems: const {'undo', 'out'},
      onRestart: _restart,
      next: (n, {debug = false}) => TripleScreen(stage: n, debug: debug),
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
          'out',
          canUse: () => game.canTakeOut,
          use: () {
            game.takeOut();
            _afterItem();
          },
        ),
        StageItem(
          'shuffle',
          canUse: () => game.canShuffle,
          use: () {
            game.shuffle(SeededRandom(DateTime.now().microsecondsSinceEpoch));
            _afterItem();
          },
        ),
      ],
      board: (context, size) {
        if (_layout?.size != size) _layout = TripleLayout(size, level);
        return GestureDetector(
          key: const ValueKey('board'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _tap(d.localPosition),
          child: CustomPaint(
            size: size,
            painter: _TriplePainter(this, _frame),
          ),
        );
      },
    );
  }
}

class _TriplePainter extends CustomPainter {
  _TriplePainter(this.s, Listenable frame) : super(repaint: frame);
  final TripleScreenState s;

  static const _face = Color(0xFFFFF8EA);
  static const _edge = Color(0xFFC9B48F);
  static const _side = Color(0xFFA88C63);

  @override
  void paint(Canvas canvas, Size size) {
    final L = s._layout;
    if (L == null) return;
    final g = s.game;
    // 바구니
    final trayRect = Rect.fromLTWH(
      L.trayLeft - 14,
      L.trayTop - 14,
      trayCap * L.slot + 28,
      L.slot + 28,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trayRect.shift(const Offset(0, 8)), const Radius.circular(36)),
      Paint()..color = const Color(0xFF5C3E29),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trayRect, const Radius.circular(36)),
      Paint()..color = const Color(0xFF8F6342),
    );
    for (var k = 0; k < trayCap; k++) {
      final c = L.traySlot(k);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: L.slot - 12, height: L.slot - 12),
          const Radius.circular(22),
        ),
        Paint()..color = const Color(0xFFA67650),
      );
    }
    // 꺼낸 줄
    if (g.held.isNotEmpty) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: L.heldSlot(1),
            width: L.slot * 3.5,
            height: L.slot + 16,
          ),
          const Radius.circular(30),
        ),
        Paint()..color = const Color(0x22000000),
      );
    }
    final order = [
      for (var i = 0; i < g.total; i++)
        if (g.st[i] == TileState.board) i,
    ]..sort((a, b) => s.level.tiles[a].layer - s.level.tiles[b].layer);
    for (var i = 0; i < g.total; i++) {
      if (g.st[i] != TileState.board) order.add(i);
    }
    for (final i in order) {
      final p = s._pos[i];
      if (p == null) continue;
      var scale = 1.0, alpha = 1.0;
      if (g.st[i] == TileState.gone) {
        final at = s._goneAt[i];
        final q = at < 0 ? 1.0 : (s._now - at) / 260;
        if (q >= 1) continue;
        if (q > 0) {
          scale = 1 + q * .5;
          alpha = 1 - q;
        }
      }
      final h = s._size[i] * .47 * scale;
      final r = Radius.circular(h * .32);
      final face = Rect.fromCenter(center: p, width: 2 * h, height: 2 * h);
      if (alpha < 1) {
        canvas.saveLayer(
          face.inflate(h * .2).shift(const Offset(0, 8)),
          Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
        );
      } else {
        canvas.save();
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(face.shift(Offset(0, h * .1)), r),
        Paint()..color = _side,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(face, r), Paint()..color = _face);
      canvas.drawRRect(
        RRect.fromRectAndRadius(face, r),
        Paint()
          ..color = _edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.0, h * .04),
      );
      paintFlower(canvas, g.kinds[i], p, h * .78);
      if (g.st[i] == TileState.board && !g.isFree(i)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(face.left, face.top, face.right, face.bottom + h * .1),
            r,
          ),
          Paint()..color = const Color(0x80231A0F),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TriplePainter old) => false;
}
