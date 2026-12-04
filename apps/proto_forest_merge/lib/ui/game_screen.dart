import 'dart:async';

import 'package:flutter/material.dart';

import '../data/save_repository.dart';
import '../domain/forest_game.dart';
import 'board_view.dart';
import 'piece_view.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.repository, this.initial});

  final SaveRepository repository;

  /// 테스트용: 저장본 대신 이 판으로 시작한다.
  final ForestGame? initial;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _Drag {
  _Drag(this.from, this.piece, this.global);
  final Pos from;
  final Piece piece;
  Offset global;
}

/// 손을 뗀 뒤 조각이 제자리로 날아가는 움직임 하나.
class _Flight {
  _Flight({
    required this.id,
    required this.piece,
    required this.from,
    required this.to,
    this.hide,
    this.endScale = 1,
    this.duration = const Duration(milliseconds: 170),
    this.curve = Curves.easeOutCubic,
    this.onLand,
  });

  final int id;
  final Piece piece;

  /// 화면(global) 좌표: 조각 가운데.
  final Offset from, to;

  /// 날아가는 동안 비워 보일 칸 (도착하면 보인다).
  final Pos? hide;
  final double endScale;
  final Duration duration;
  final Curve curve;
  final VoidCallback? onLand;
}

class _GameScreenState extends State<GameScreen> {
  final List<_Flight> _flights = [];
  int _flightId = 0;

  Offset? _cellCenter(Pos p) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final geo = _geo;
    if (box == null || geo == null) return null;
    return box.localToGlobal(geo.cellRect(p).center);
  }

  /// 드래그 중 조각 가운데 (손가락보다 조금 위).
  Offset _ghostCenter(Offset finger) =>
      finger - Offset(0, (_geo?.cellW ?? 0) * 1.1 * 0.25);

  void _fly(
    Piece piece,
    Offset from,
    Offset? to, {
    Pos? hide,
    double endScale = 1,
    bool back = false,
    VoidCallback? onLand,
  }) {
    if (to == null) {
      onLand?.call();
      return;
    }
    _flights.add(
      _Flight(
        id: ++_flightId,
        piece: piece,
        from: from,
        to: to,
        hide: hide,
        endScale: endScale,
        duration: Duration(milliseconds: back ? 300 : 220),
        curve: back ? Curves.easeOutBack : Curves.easeOutCubic,
        onLand: onLand,
      ),
    );
  }

  ForestGame? _game;
  Timer? _timer;

  final _rootKey = GlobalKey();
  final _boardKey = GlobalKey();
  final _sellKey = GlobalKey();

  _Drag? _drag;
  Pos? _selected;
  Pos? _popPos;
  int _popTick = 0;

  String? _toast;
  int _toastTick = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final g = _game;
      if (g == null) return;
      setState(() => g.tick(DateTime.now()));
    });
  }

  Future<void> _load() async {
    final g = widget.initial ?? await widget.repository.load() ?? ForestGame();
    g.tick(DateTime.now());
    if (mounted) setState(() => _game = g);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    final g = _game;
    if (g != null) unawaited(widget.repository.save(g));
  }

  void _say(String text) {
    final tick = ++_toastTick;
    setState(() => _toast = text);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted && _toastTick == tick) setState(() => _toast = null);
    });
  }

  void _pop(Pos p) {
    _popPos = p;
    _popTick++;
  }

  // ── 입력 ──────────────────────────────────────────────

  BoardGeometry? get _geo {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : BoardGeometry(box.size);
  }

  Pos? _posAtGlobal(Offset global) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    return _geo?.posAt(box.globalToLocal(global));
  }

  bool _overSell(Offset global) {
    final box = _sellKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return false;
    return (box.localToGlobal(Offset.zero) & box.size).contains(global);
  }

  void _onTap(Offset global) {
    final g = _game!;
    final p = _posAtGlobal(global);
    if (p == null) return;
    g.tick(DateTime.now());
    final piece = g.at(p);
    switch (piece) {
      case GeneratorPiece():
        switch (g.tapGenerator(p)) {
          case Spawned(:final pos):
            _pop(pos);
            _selected = null;
            _changed();
          case SpawnBlocked(:final reason):
            _say(reason);
        }
      case LockedPiece(:final name, :final level, :final chain):
        setState(() => _selected = p);
        _say(
          g.isReachable(p)
              ? '묶인 칸: $name($level단계)을 겹치면 열려요'
              : g.unlockedGenerators.contains(chain)
              ? '묶인 칸: $name($level단계) · 옆 칸을 먼저 열어야 해요'
              : '묶인 칸: $name($level단계) · ${generators[chain]!.name}이(가) 필요해요',
        );
      case ItemPiece(:final chain, :final level):
        setState(() => _selected = p);
        final next = level < maxLevel
            ? ' · 2개 합치면 ${itemName(chain, level + 1)}'
            : ' · 최고 단계';
        _say('${itemName(chain, level)} ($level단계)$next');
      case FairyPiece():
        _say('요정: 주문 아이템을 나한테 끌어다 줘! 내 주변 8칸에서 합치면 가끔 한 단계 더 올려줄게 ✨');
      case null:
        setState(() => _selected = null);
    }
  }

  /// 손가락이 처음 닿은 곳. 드래그는 조금 움직인 뒤에야 시작되므로
  /// 집을 칸은 이 위치로 정한다.
  Offset? _downAt;

  void _onPanStart(DragStartDetails d) {
    final g = _game!;
    final p = _posAtGlobal(_downAt ?? d.globalPosition);
    if (p == null || !g.canDrag(p)) return;
    setState(() {
      _drag = _Drag(p, g.at(p)!, d.globalPosition);
      _selected = null;
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => drag.global = d.globalPosition);
  }

  void _onPanEnd(DragEndDetails _) {
    final drag = _drag;
    if (drag == null) return;
    final g = _game!;
    final start = _ghostCenter(drag.global);
    void snapBack() => _fly(
      drag.piece,
      start,
      _cellCenter(drag.from),
      hide: drag.from,
      back: true,
    );

    if (_overSell(drag.global)) {
      final coins = g.sell(drag.from);
      if (coins == null) {
        snapBack();
        _say(drag.piece is FairyPiece ? '요정은 팔 수 없어요 🥺' : '생성기는 팔 수 없어요');
      } else {
        final bin = _sellKey.currentContext?.findRenderObject() as RenderBox?;
        _fly(
          drag.piece,
          start,
          bin?.localToGlobal(bin.size.center(Offset.zero)),
          endScale: 0.2,
        );
        _say('판매했어요 +🪙$coins');
        _changed();
      }
      setState(() => _drag = null);
      return;
    }

    final to = _posAtGlobal(drag.global);
    final result = to == null ? const Rejected() : g.drop(drag.from, to);
    switch (result) {
      case Rejected(:final reason):
        snapBack();
        if (reason != null) _say(reason);
      case Moved():
        _fly(drag.piece, start, _cellCenter(to!), hide: to);
        _changed();
      case Swapped():
        _fly(drag.piece, start, _cellCenter(to!), hide: to);
        _fly(
          g.at(drag.from)!,
          _cellCenter(to)!,
          _cellCenter(drag.from),
          hide: drag.from,
        );
        _changed();
      case Merged(:final result, :final fairyBonus, :final unlocked):
        _fly(
          drag.piece,
          start,
          _cellCenter(to!),
          hide: to,
          onLand: () => setState(() => _pop(to)),
        );
        if (fairyBonus) {
          _say(
            '✨ 요정의 축복! 한 단계 더 올라 ${result.name}${unlocked ? ' · 칸이 열렸어요' : ''}',
          );
        } else if (unlocked) {
          _say('칸이 열렸어요! (남은 묶인 칸 ${g.lockedCount})');
        }
        _changed();
      case Delivered(:final item, :final completed, :final toGoal):
        _fly(drag.piece, start, _cellCenter(to!), endScale: 0.2);
        if (toGoal) {
          _say(g.won ? '🔮 축복받은 광석 완성!' : '${item.name}을(를) 바쳤어요 (목표 재료)');
        } else if (completed != null) {
          _say('주문 완료: ${completed.title} ${_rewardText(completed)}');
        } else {
          _say('${item.name} 건넸어요');
        }
        _changed();
        if (g.won) _showWin();
    }
    setState(() => _drag = null);
  }

  Widget _flightView(_Flight f) {
    final root = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    final geo = _geo;
    if (root == null || geo == null) return const SizedBox.shrink();
    final from = root.globalToLocal(f.from), to = root.globalToLocal(f.to);
    final startSize = geo.cellW * 1.1;
    final endSize = geo.cellW * 0.93 * f.endScale;
    return TweenAnimationBuilder<double>(
      key: ValueKey(f.id),
      tween: Tween(begin: 0, end: 1),
      duration: f.duration,
      curve: f.curve,
      onEnd: () {
        setState(() => _flights.remove(f));
        f.onLand?.call();
      },
      builder: (context, t, child) {
        final c = Offset.lerp(from, to, t)!;
        final size = startSize + (endSize - startSize) * t.clamp(0, 1);
        return Positioned(
          left: c.dx - size / 2,
          top: c.dy - size / 2,
          width: size,
          height: size,
          child: child!,
        );
      },
      child: IgnorePointer(child: PieceView(piece: f.piece)),
    );
  }

  // ── 대화상자 ──────────────────────────────────────────

  void _unlock(Chain chain) {
    final g = _game!;
    final blocker = g.unlockBlocker(chain);
    if (blocker != null) {
      _say('${generators[chain]!.name}: $blocker');
      return;
    }
    final pos = g.unlockGenerator(chain)!;
    _pop(pos);
    _say(
      chain == Chain.stone
          ? '이끼 낀 바위가 열렸어요! 동굴에 드워프가 나타났어요 ⛏️'
          : '${generators[chain]!.name}이(가) 열렸어요!',
    );
    _changed();
  }

  void _showWin() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('🔮 축복받은 광석 완성!'),
        content: Text(
          '숲 테마 목표를 달성했어요. 드워프가 용광로 문을 열어줄 거예요.\n\n'
          '(프로토타입은 여기까지예요. 머지 ${_game!.mergeCount}번)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('계속 보기'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              _restart();
            },
            child: const Text('처음부터'),
          ),
        ],
      ),
    );
  }

  Future<void> _restart() async {
    await widget.repository.clear();
    setState(() {
      _game = ForestGame();
      _selected = null;
    });
  }

  Future<void> _menu() async {
    final restart = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('숲 머지 프로토타입'),
        content: const Text(
          '• 생성기를 탭하면 에너지 1로 아이템이 나와요\n'
          '• 같은 아이템 2개를 겹치면 다음 단계\n'
          '• 요정은 어디로든 끌어서 옮길 수 있어요\n'
          '• 요정 주변 꽃 핀 흙 8칸에서 합치면 10% 확률로 한 단계 더\n'
          '• 동굴 앞 요정이 부탁을 하나씩 해요. 아이템은 보드 위 요정에게 끌어다 놓아요\n'
          '• 묶인 칸은 같은 아이템을 겹쳐 머지하면 열려요. 열린 칸과 맞닿은 칸부터\n'
          '• 목표: 순수한 원석 + 요정의 화관을 요정에게 바치기',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('처음부터 다시'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
    if (restart == true) await _restart();
  }

  // ── 그리기 ──────────────────────────────────────────────

  static String _rewardText(OrderTemplate t) => [
    if (t.leaves > 0) '🍃${t.leaves}',
    if (t.stone > 0) '🪨${t.stone}',
    if (t.energy > 0) '⚡${t.energy}',
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final drag = _drag;
    final hover = drag == null ? null : _posAtGlobal(drag.global);
    final hoverOk = drag != null && hover != null && _dropWorks(g, drag, hover);
    final auraCenter =
        drag?.piece is FairyPiece &&
            hover != null &&
            g.at(hover) is! LockedPiece
        ? hover
        : g.fairyPos;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Stack(
              key: _rootKey,
              children: [
                Column(
                  children: [
                    _hud(g),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _onTap(d.globalPosition),
                        onPanDown: (d) => _downAt = d.globalPosition,
                        onPanStart: _onPanStart,
                        onPanUpdate: _onPanUpdate,
                        onPanEnd: _onPanEnd,
                        child: Center(
                          child: BoardView(
                            key: _boardKey,
                            game: g,
                            auraCenter: auraCenter,
                            dragFrom: drag?.from,
                            hidden: {
                              for (final f in _flights)
                                if (f.hide != null) f.hide!,
                            },
                            hover: hover,
                            hoverOk: hoverOk,
                            popPos: _popPos,
                            popTick: _popTick,
                            selected: _selected,
                            cave: _cave(g),
                          ),
                        ),
                      ),
                    ),
                    _bottomBar(g, drag),
                  ],
                ),
                if (_toast != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 44,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _toast!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final f in _flights) _flightView(f),
                if (drag != null) _dragGhost(g, drag),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _dropWorks(ForestGame g, _Drag drag, Pos to) {
    final a = drag.piece, b = g.at(to);
    if (a is ItemPiece && b is FairyPiece) {
      final part = (a.chain, a.level);
      if (goalParts.contains(part) && !g.goalDelivered.contains(part)) {
        return true;
      }
      return g.orders.any((o) => o.slotFor(a) != null);
    }
    if (a is ItemPiece && b is LockedPiece) {
      return a == b.item && g.isReachable(to) && a.level < maxLevel;
    }
    return a is ItemPiece && b is ItemPiece && a == b && a.level < maxLevel;
  }

  Widget _dragGhost(ForestGame g, _Drag drag) {
    final root = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    final geo = _geo;
    if (root == null || geo == null) return const SizedBox.shrink();
    final local = root.globalToLocal(drag.global);
    final size = geo.cellW * 1.1;
    return Positioned(
      left: local.dx - size / 2,
      top: local.dy - size * 0.75,
      width: size,
      height: size,
      child: IgnorePointer(child: PieceView(piece: drag.piece)),
    );
  }

  Widget _hud(ForestGame g) {
    final next = g.untilNextEnergy(DateTime.now());
    String fmt(Duration d) =>
        '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    Widget chip(String icon, String value, [String? sub]) => Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (sub != null)
            Text(
              ' $sub',
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 2),
      child: Row(
        children: [
          chip('⚡', '${g.energy}', next == null ? null : fmt(next)),
          chip('🍃', '${g.leaves}'),
          if (g.furnaceTeased || g.stone > 0) chip('🪨', '${g.stone}'),
          chip('🪙', '${g.coins}'),
          const Spacer(),
          _goalChip(g),
          IconButton(
            onPressed: _menu,
            icon: const Icon(Icons.menu),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  /// 동굴 앞: 요정이 말풍선으로 주문을 하나 요청한다. 바위 생성기가 열리면 드워프도 나온다.
  Widget _cave(ForestGame g) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final order = g.orders.firstOrNull;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // 말풍선 (동굴 아치 위)
            Positioned(
              left: w * 0.17,
              right: w * 0.17,
              top: w * 0.035,
              child: _bubble(g, order, w),
            ),
            // 요정 (동굴 입구 왼쪽)
            Positioned(
              left: w * 0.3,
              top: c.maxHeight * 0.66,
              child: _wiggle(Text('🧚', style: TextStyle(fontSize: w * 0.1))),
            ),
            if (g.furnaceTeased)
              Positioned(
                right: w * 0.24,
                top: c.maxHeight * 0.62,
                child: Column(
                  children: [
                    Text('🧔⛏️', style: TextStyle(fontSize: w * 0.065)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        g.won ? '용광로 열림!' : '🔒 용광로',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: w * 0.026,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _wiggle(Widget child) => TweenAnimationBuilder<double>(
    key: ValueKey(_game?.ordersIssued),
    tween: Tween(begin: -10, end: 0),
    duration: const Duration(milliseconds: 700),
    curve: Curves.elasticOut,
    builder: (context, dy, child) =>
        Transform.translate(offset: Offset(0, dy), child: child),
    child: child,
  );

  Widget _bubble(ForestGame g, ActiveOrder? order, double w) {
    final text = TextStyle(color: const Color(0xFF3B2A17), fontSize: w * 0.034);
    final small = text.copyWith(fontSize: w * 0.028);
    final Widget body;
    if (g.won) {
      body = Text(
        '축복받은 광석이 완성됐어! 고마워 ✨',
        style: text,
        textAlign: TextAlign.center,
      );
    } else if (order == null) {
      body = Text('지금은 부탁할 게 없어', style: text, textAlign: TextAlign.center);
    } else {
      final t = order.template;
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '“${t.title}”',
                  style: text.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              InkWell(
                onTap: () {
                  g.skipOrder(0);
                  _say('요정: 그럼 다른 걸 부탁할게');
                  _changed();
                },
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.refresh,
                    size: w * 0.045,
                    color: const Color(0xFF8D6A3F),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: w * 0.01),
          Wrap(
            spacing: w * 0.025,
            runSpacing: w * 0.008,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < t.needs.length; i++)
                Text(
                  '${itemIcon(t.needs[i].chain, t.needs[i].level)} '
                  '${itemName(t.needs[i].chain, t.needs[i].level)} '
                  '${order.delivered[i]}/${t.needs[i].count}',
                  style: text.copyWith(
                    color: order.delivered[i] >= t.needs[i].count
                        ? const Color(0xFF3C8A2E)
                        : null,
                  ),
                ),
            ],
          ),
          SizedBox(height: w * 0.008),
          Text('보상 ${_rewardText(t)} · 보드 위 요정에게 가져다줘', style: small),
        ],
      );
    }
    return Container(
      padding: EdgeInsets.fromLTRB(w * 0.03, w * 0.02, w * 0.02, w * 0.02),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(w * 0.03),
        border: Border.all(color: const Color(0xFF8D6A3F), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: body,
    );
  }

  Widget _goalChip(ForestGame g) => Tooltip(
    message: '목표: 순수한 원석 + 요정의 화관을 요정에게 바치기',
    triggerMode: TooltipTriggerMode.tap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE9DDF7).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '🎯 ${[for (final (c, l) in goalParts) '${itemIcon(c, l)}${g.goalDelivered.contains((c, l)) ? '✅' : '⬜'}'].join(' ')}',
        style: const TextStyle(color: Color(0xFF3B2A17), fontSize: 12),
      ),
    ),
  );

  Widget _bottomBar(ForestGame g, _Drag? drag) {
    final sellHot = drag != null && _overSell(drag.global);
    final sellable = drag?.piece is ItemPiece;
    Widget unlockButton(Chain chain) {
      final spec = generators[chain]!;
      final cost = [
        '🍃${spec.leafCost}',
        if (spec.logCost > 0) '${itemIcon(Chain.wood, 3)}통나무${spec.logCost}',
      ].join(' + ');
      final ready = g.unlockBlocker(chain) == null;
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            backgroundColor: ready ? const Color(0xFFFFD45C) : null,
            foregroundColor: ready ? const Color(0xFF3B2A17) : null,
          ),
          onPressed: () => _unlock(chain),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${spec.icon} ${spec.name} 열기',
                style: const TextStyle(fontSize: 12),
              ),
              Text(cost, style: const TextStyle(fontSize: 10.5)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          AnimatedContainer(
            key: _sellKey,
            duration: const Duration(milliseconds: 120),
            width: 76,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sellHot
                  ? const Color(0xFFE07A5F)
                  : sellable
                  ? const Color(0xFF7A4A3A)
                  : Colors.white10,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: Text(
              sellable ? '여기 놓으면\n판매 🪙' : '🪙 판매',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
            ),
          ),
          const Spacer(),
          for (final c in [Chain.flower, Chain.stone])
            if (!g.unlockedGenerators.contains(c)) unlockButton(c),
          if (g.unlockedGenerators.length == Chain.values.length)
            Text(
              '머지 ${g.mergeCount}번',
              style: const TextStyle(color: Colors.white60),
            ),
        ],
      ),
    );
  }
}
