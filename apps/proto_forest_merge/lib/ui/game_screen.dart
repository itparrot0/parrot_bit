import 'dart:async';

import 'package:flutter/material.dart';

import '../data/save_repository.dart';
import '../domain/forest_game.dart';
import 'board_view.dart';
import 'drag_hint.dart';
import 'hud.dart';
import 'nine_slice.dart';
import 'piece_view.dart';
import 'world_map.dart';
import '../web/page_bridge.dart';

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

  /// 마지막으로 끈 가로 방향 (요정이 그쪽을 본다).
  double dx = 0;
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
    this.pose = FairyPose.idle,
  });

  final FairyPose pose;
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
        pose: FairyPose.facing(to.dx - from.dx),
      ),
    );
  }

  ForestGame? _game;
  Timer? _timer;

  /// 보드 위 요정의 표정. 잠깐 바뀌었다가 기본으로 돌아온다.
  FairyPose _fairyPose = FairyPose.idle;
  Timer? _poseTimer;

  void _pose(FairyPose pose) {
    _poseTimer?.cancel();
    setState(() => _fairyPose = pose);
    _poseTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _fairyPose = FairyPose.idle);
    });
  }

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
    exposeIntroControls(IntroControls(next: _outsideNext, skip: _outsideSkip));
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final g = _game;
      if (g == null) return;
      setState(() => g.tick(DateTime.now()));
      _autoAdvanceScene(g);
    });
  }

  /// 대사 한 줄을 이만큼 두면 저절로 다음 줄로 (어떤 기기에서도 대사에 갇히지 않게).
  static const Duration sceneAutoAdvance = Duration(seconds: 6);
  Line? _sceneLine;
  int _sceneSeconds = 0; // 1초 타이머가 같은 줄을 본 횟수

  void _autoAdvanceScene(ForestGame g) {
    final line = g.scene.firstOrNull;
    if (!identical(line, _sceneLine) || _onMap) {
      _sceneLine = line;
      _sceneSeconds = 0;
      return;
    }
    if (line != null && ++_sceneSeconds >= sceneAutoAdvance.inSeconds) {
      _sceneSeconds = 0;
      _advanceScene();
    }
  }

  void _skipScene() {
    final g = _game;
    if (g == null) return;
    while (g.scene.isNotEmpty) {
      g.advanceScene();
    }
    _changed();
    if (g.won) _showWin();
  }

  Future<void> _load() async {
    final g =
        widget.initial ??
        await widget.repository.load() ??
        ForestGame(intro: true);
    g.tick(DateTime.now());
    // 게임 밖 "인트로 없이 시작" 버튼으로 다시 열었으면 인트로를 건너뛴다.
    if (takeSkipIntroRequest()) {
      g.labArrived = true;
      g.scene.clear();
      unawaited(widget.repository.save(g));
    }
    if (mounted) {
      setState(() {
        _game = g;
        _onMap = !g.labArrived;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _poseTimer?.cancel();
    super.dispose();
  }

  /// 보드 그림 위쪽은 HUD 띠 아래까지, 아래쪽은 하단 버튼이 그림 테두리에 살짝 걸치게.
  static const double _boardTop = 66;
  static const double _boardBottom = 34;

  final _sceneFingers = OneLinePerTouch();
  final _mapKey = GlobalKey<WorldMapViewState>();

  /// HTML 층에서: 한 줄 넘기기.
  void _outsideNext() {
    final m = _mapKey.currentState;
    if (_onMap && m != null && m.inIntro) {
      m.nextLine();
    } else if (!_onMap) {
      _advanceScene();
    }
  }

  /// HTML 층에서: 지도 인트로와 대사를 모두 건너뛰기.
  void _outsideSkip() {
    final m = _mapKey.currentState;
    if (_onMap && m != null && m.inIntro) m.skipAll();
    if (!_onMap) _skipScene();
  }

  void _advanceScene() {
    final g = _game;
    if (g == null || g.scene.isEmpty) return;
    g.advanceScene();
    _changed();
    if (g.scene.isEmpty && g.won) _showWin();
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
      case ReagentPiece(:final kind):
        setState(() => _selected = p);
        _say(switch (kind) {
          ReagentKind.purple when !g.rainbowSpawned =>
            '보라색 시약 · 나머지 한 병은 숲 어딘가에 (꽃밭을 깨우면 보일지도)',
          ReagentKind.purple => '보라색 시약 · 무지개색 시약과 겹쳐 섞어 보세요',
          ReagentKind.rainbow => '무지개색 시약 · 보라색 시약과 겹쳐 섞어 보세요',
          ReagentKind.black when g.fusionOn => '흑색 시약 · 융합 장치는 이미 켜져 있어요',
          ReagentKind.black => '흑색 시약 · 연구소 칸에 부어 보세요',
        });
      case LabPiece():
        _openLab();
      case GeneratorPiece():
        switch (g.tapGenerator(p, now: DateTime.now())) {
          case Spawned(:final pos, :final item):
            _pop(pos);
            if (item is ReagentPiece) _say('꽃밭에서 무지개색 시약이 나왔어요!');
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
      case ItemPiece(:final chain, :final level, :final isSpirit):
        setState(() => _selected = p);
        final next = level < maxLevel ? ' → ${itemName(chain, level + 1)}' : '';
        _say(
          isSpirit
              ? '${itemName(chain, level)} · ⚡${_num(spiritProductionOf(level) * (1 + myceliumBonusPerNeighbor * g.linkedSpirits(p)) * g.conversionRate)} · 🔬${spiritResearchOf(level)}'
              : '${itemName(chain, level)}$next',
        );
      case FairyPiece():
        _say(
          g.auraActive
              ? '요정: 부탁한 건 나한테 끌어다 줘! 내 곁 꽃 핀 흙에서 합치면 가끔 한 단계 더 올려줄게 ✨'
              : '요정: 부탁한 건 나한테 끌어다 줘! 나는 어디로든 옮길 수 있어',
        );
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

  /// 손가락이 조금 흔들려 끌기로 잡혀도 이 거리 안이면 탭으로 본다 (폰에서 탭이 빠지지 않게).
  static const double _tapWobble = 28;
  Offset? _panAt;

  void _onPanUpdate(DragUpdateDetails d) {
    _panAt = d.globalPosition;
    final drag = _drag;
    if (drag == null) return;
    setState(() {
      drag.global = d.globalPosition;
      if (d.delta.dx.abs() > 0.5) drag.dx = d.delta.dx;
    });
  }

  void _onPanEnd(DragEndDetails _) {
    final drag = _drag;
    final down = _downAt, end = _panAt ?? _downAt;
    _panAt = null;
    final wobble =
        down != null && end != null && (end - down).distance < _tapWobble;
    if (wobble) {
      if (drag != null) setState(() => _drag = null);
      _onTap(down);
      return;
    }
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
        _say(switch (drag.piece) {
          FairyPiece() => '요정은 팔 수 없어요 🥺',
          ReagentPiece() => '시약은 팔 수 없어요',
          LabPiece() => '연구소는 팔 수 없어요',
          _ => '생성기는 팔 수 없어요',
        });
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
    g.noteHints(result);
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
          _pose(FairyPose.love);
          _say(
            '✨ 요정의 축복! 한 단계 더 올라 ${result.name}${unlocked ? ' · 칸이 열렸어요' : ''}',
          );
        } else if (unlocked) {
          _say('칸이 열렸어요! (남은 묶인 칸 ${g.lockedCount})');
        }
        _changed();
      case Combined():
        _fly(
          drag.piece,
          start,
          _cellCenter(to!),
          hide: to,
          onLand: () => setState(() => _pop(to)),
        );
        _pose(FairyPose.sparkle);
        _say('두 시약이 섞여 흑색 시약이 됐어요');
        _changed();
      case FusionPowered():
        final lab = g.cells.entries.firstWhere((e) => e.value is LabPiece).key;
        _fly(drag.piece, start, _cellCenter(lab), endScale: 0.3);
        _pop(lab);
        _pose(FairyPose.sparkle);
        _say('🧪 융합 장치가 켜졌어요! 융합 메뉴가 열렸어요');
        _changed();
      case SentToLab(:final research, :final newLabLevel):
        _fly(drag.piece, start, _cellCenter(to!), endScale: 0.2);
        _pop(to);
        _say(
          newLabLevel != null
              ? '🔬 연구소 Lv$newLabLevel! ${labRewards[newLabLevel - 1]}'
              : '🔬 +$research',
        );
        _changed();
      case GeneratorMerged(:final result):
        _fly(
          drag.piece,
          start,
          _cellCenter(to!),
          hide: to,
          onLand: () => setState(() => _pop(to)),
        );
        _say(
          '${result.spec.name}이(가) Lv${result.level}이 됐어요 · 횟수 ${result.charges}',
        );
        _changed();
      case Delivered(:final item, :final completed, :final toGoal):
        _fly(drag.piece, start, _cellCenter(to!), endScale: 0.2);
        _pose(
          toGoal || completed != null ? FairyPose.sparkle : FairyPose.happy,
        );
        if (toGoal) {
          _say(g.won ? '🔮 첫 융합 완성!' : '${item.name}을(를) 바쳤어요 (첫 융합 재료)');
        } else if (completed != null) {
          _say('주문 완료: ${completed.title} ${_rewardText(completed)}');
        } else {
          _say('${item.name} 건넸어요');
        }
        _changed();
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
      child: IgnorePointer(
        child: PieceView(piece: f.piece, fairyPose: f.pose),
      ),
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
      '${generators[chain]!.name}이(가) 깨어났어요 · ${g.act}막 ${actTitles[g.act - 1]}',
    );
    _changed();
  }

  /// 월드 지도 화면에 있는가. 새 게임은 지도에서 시작한다 (연구소 등장 장면).
  bool _onMap = false;

  Widget _mapScreen(ForestGame g) => Scaffold(
    backgroundColor: _Ui.night,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Stack(
            children: [
              Positioned.fill(
                child: WorldMapView(
                  key: _mapKey,
                  game: g,
                  onEnterForest: () => setState(() => _onMap = false),
                  onOpenLab: _openLab,
                  onArrived: () {
                    g.labArrived = true;
                    _onMap = false;
                    _changed();
                  },
                  onSay: _say,
                ),
              ),
              if (_toast != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 76,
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
            ],
          ),
        ),
      ),
    ),
  );

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// 연구소 정보: 레벨, 연구 데이터, 숲 변환율, 다음 보상, 융합 장치.
  void _openLab() {
    final g = _game!;
    final next = g.nextLabThreshold;
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('🔬 연구소 Lv${g.labLevel}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              next == null
                  ? '연구 데이터 ${g.labResearch} (최고 레벨)'
                  : '연구 데이터 ${g.labResearch} / $next',
            ),
            if (next != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value:
                    (g.labResearch - labLevelThresholds[g.labLevel - 1]) /
                    (next - labLevelThresholds[g.labLevel - 1]),
              ),
              const SizedBox(height: 6),
              Text('다음 보상: ${labRewards[g.labLevel]}'),
            ],
            const SizedBox(height: 10),
            Text(
              '숲 변환율 ${(g.conversionRate * 100).round()}% · '
              '정령 생산 ⚡${_num(g.powerPerTick)}/10분',
            ),
            Text('전력 최대 ${g.energyCap} · 동시 주문 ${g.orderSlots}개'),
            const SizedBox(height: 10),
            const Text(
              '정령(3단계부터)을 연구소 칸에 끌어다 놓으면 연구소로 보내요. '
              '연구 데이터와 숲 분석도가 오르고, 그 정령 체인의 생성기 횟수가 1 회복돼요.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(g.fusionOn ? '융합 장치: 켜짐' : '융합 장치: 꺼짐 (흑색 시약을 연구소에 부으면 켜져요)'),
          ],
        ),
        actions: [
          if (g.fusionOn)
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                _openFusion();
              },
              child: const Text('융합 실험'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  /// 생성기 사기: 열린 체인의 생성기를 나뭇잎으로 하나 더 산다.
  void _openShop() {
    final g = _game!;
    showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: const Text('생성기 사기'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('가진 나뭇잎 🍃${g.leaves}'),
              const SizedBox(height: 4),
              const Text(
                '같은 종류·같은 레벨 생성기 둘을 겹치면 레벨이 올라요 (최대 Lv5). 남은 횟수는 합쳐지고, 살수록 값이 올라요.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              for (final chain in Chain.values)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: generatorImage(chain, 32),
                  title: Text(generators[chain]!.name),
                  subtitle: Text(
                    g.buyBlocker(chain) ?? '🍃${g.generatorPriceNow(chain)}',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: g.buyBlocker(chain) != null
                        ? null
                        : () {
                            final pos = g.buyGenerator(chain);
                            if (pos != null) _pop(pos);
                            setLocal(() {});
                            _changed();
                          },
                    child: const Text('사기'),
                  ),
                ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('닫기'),
            ),
          ],
        ),
      ),
    );
  }

  /// 융합 메뉴. 잠겨 있으면 언제 열리는지만 알려준다.
  void _openFusion() {
    final g = _game!;
    if (!g.fusionUnlocked) {
      _say('흑색 시약을 연구소 칸에 부으면 융합 장치가 켜져요');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Row(
          children: [
            Image.asset('assets/ui/menu_fusion.png', width: 32, height: 32),
            const SizedBox(width: 8),
            const Text('융합 실험'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              g.goalRevealed ? '축복받은 광석' : '??? (첫 융합)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (i, (ch, l)) in goalParts.indexed) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text('+'),
                    ),
                  if (g.goalRevealed) ...[
                    Opacity(
                      opacity: g.goalDelivered.contains((ch, l)) ? 1 : 0.5,
                      child: itemImage(ch, l, 44),
                    ),
                    Text(g.goalDelivered.contains((ch, l)) ? '✅' : ''),
                  ] else
                    const SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Text('?', style: TextStyle(fontSize: 24)),
                      ),
                    ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('→ 🔮'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              g.goalRevealed
                  ? [
                          for (final (ch, l) in goalParts) itemName(ch, l),
                        ].join(' + ') +
                        '\n재료를 보드 위 요정에게 가져다주세요.'
                  : '아직 이 세계의 재료를 잘 몰라요.\n이야기를 진행하면 첫 레시피가 떠올라요 (3막 끝).',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  void _showWin() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('🔮 첫 융합: 축복받은 광석'),
        content: Text(
          '숲의 이음돌이 다시 빛나요. 드워프가 용광로에 불을 붙였어요.\n'
          '다음 이야기: 용광로\n\n'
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
      _game = ForestGame(intro: true);
      _selected = null;
      _onMap = true;
    });
  }

  /// 에너지 배지 테마. 프로토타입은 숲뿐이라 메뉴에서 미리보기로만 바꾼다 (저장 안 함).
  WorldTheme _theme = WorldTheme.forest;

  Future<void> _menu() async {
    final restart = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('숲 머지 프로토타입'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '• 생성기를 탭하면 에너지 1로 재료(1~2단계)가 나와요. 레벨마다 정해진 횟수를 쓰면 쉬어요 (1막 3분, 2막 10분, 3막부터 30분)\n'
              '• 같은 아이템 2개를 겹치면 다음 단계. 2단계 둘을 합치면 정령(3단계)이 깨어나요\n'
              '• 정령은 보드에 두면 10분마다 에너지를 만들어요. 상하좌우로 붙은 정령마다 +20%(균사)\n'
              '• 정령을 주문에 내거나 연구소 칸에 보내면 보드를 떠나고, 그 체인의 생성기 횟수가 1 회복돼요\n'
              '• 연구소에 보내면 연구 데이터가 쌓여 연구소 레벨이 올라요 (Lv2 동시 주문 2개, Lv3 전력 최대 120)\n'
              '• 생성기는 나뭇잎으로 더 사고, 같은 레벨끼리 합쳐 레벨을 올려요\n'
              '• 요정은 어디로든 끌어서 옮길 수 있어요\n'
              '• 동굴 앞 요정이 부탁을 하나씩 해요 (📜 이야기 부탁 → 일상 부탁 2개 → 다음 이야기). 아이템은 보드 위 요정에게 끌어다 놓아요\n'
              '• 묶인 칸은 끊어진 연결이에요. 같은 아이템을 겹쳐 머지하면 풀리고 이음돌까지 빛줄기가 이어져요\n'
              '• 막의 이야기 부탁 3개를 마치면 생성기를 깨울 수 있어요 (1막 끝 꽃밭, 2막 끝 이끼 낀 바위)\n'
              '• 요정 곁 8칸은 꽃 핀 흙이에요. 거기서 합치면 10% 확률로 한 단계 더\n'
              '• 잃어버린 시약 두 병(보라·무지개)을 섞고, 그 흑색 시약을 연구소 칸에 부으면 융합 장치가 켜져요\n'
              '• 3막 끝에 첫 융합(축복받은 광석) 레시피가 공개돼요',
            ),
            const SizedBox(height: 12),
            const Text(
              '테마별 에너지 미리보기',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            StatefulBuilder(
              builder: (c, setLocal) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in WorldTheme.values)
                    ChoiceChip(
                      avatar: energyBadge(t, 24),
                      label: Text(t.label),
                      selected: _theme == t,
                      showCheckmark: false,
                      onSelected: (_) {
                        setLocal(() {});
                        setState(() => _theme = t);
                      },
                    ),
                ],
              ),
            ),
          ],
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

  static List<InlineSpan> _rewardSpans(OrderTemplate t, double size) => [
    if (t.leaves > 0) resSpan(Res.leaf, t.leaves, size),
    if (t.stone > 0) TextSpan(text: '🪨${t.stone} '),
    if (t.energy > 0) resSpan(Res.energy, t.energy, size),
  ];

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
    final auraCenter = !g.auraActive
        ? null
        : drag?.piece is FairyPiece &&
              hover != null &&
              g.at(hover) is! LockedPiece
        ? hover
        : g.fairyPos;

    if (_onMap) return _mapScreen(g);
    reportIntro(active: g.scene.isNotEmpty, line: 'scene${g.scene.length}');
    return Scaffold(
      backgroundColor: _Ui.night,
      body: Stack(
        children: [
          // 화면 전체 배경: 보드 그림을 흐리게 깔아 위아래 빈 곳도 숲으로 이어지게 한다.
          const Positioned.fill(child: _Backdrop()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Stack(
                  key: _rootKey,
                  fit: StackFit.expand,
                  children: [
                    // 보드 그림이 화면을 채우고, 위아래 UI는 그림 위에 떠 있다 (모바일 게임식).
                    Positioned.fill(
                      top: _boardTop,
                      bottom: _boardBottom,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (d) => _onTap(d.globalPosition),
                              onPanDown: (d) => _downAt = d.globalPosition,
                              onPanStart: _onPanStart,
                              onPanUpdate: _onPanUpdate,
                              onPanEnd: _onPanEnd,
                              child: Align(
                                alignment: Alignment.bottomCenter,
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
                                  fairyPose: _fairyPose,
                                ),
                              ),
                            ),
                          ),
                          // 대사 중에는 보드 어디를 눌러도 다음 대사로 (말풍선만 누르지 않아도 된다).
                          if (g.scene.isNotEmpty)
                            Positioned.fill(
                              // 손가락이 닿는 순간 넘긴다: 앱 화면이 터치를 가져가 탭이 취소돼도 빠지지 않게.
                              child: Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (e) {
                                  if (_sceneFingers.down(e.pointer))
                                    _advanceScene();
                                },
                                onPointerUp: (e) => _sceneFingers.up(e.pointer),
                                onPointerCancel: (e) =>
                                    _sceneFingers.up(e.pointer),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Positioned(top: 0, left: 0, right: 0, child: _hud(g)),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _bottomBar(g, drag),
                    ),
                    if (_toast != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 76, // 하단 메뉴 바로 위 (동굴 말풍선을 가리지 않게)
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
                    if (drag == null && g.scene.isEmpty) _hintView(g),
                    if (drag != null) _dragGhost(g, drag),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _dropWorks(ForestGame g, _Drag drag, Pos to) {
    final a = drag.piece, b = g.at(to);
    if (a is ItemPiece && b is LabPiece) return a.isSpirit;
    if (a is GeneratorPiece && b is GeneratorPiece) {
      return !identical(a, b) &&
          a.chain == b.chain &&
          a.level == b.level &&
          a.level < g.generatorCap;
    }
    if (a is ItemPiece && b is FairyPiece) {
      final part = (a.chain, a.level);
      if (goalParts.contains(part) && !g.goalDelivered.contains(part)) {
        return true;
      }
      return g.orders.any((o) => o.slotFor(a) != null);
    }
    if (g.canCombine(a, b)) return true;
    if (a is ItemPiece && b is LockedPiece) {
      return a == b.item && g.isReachable(to) && a.level < maxLevel;
    }
    return a is ItemPiece && b is ItemPiece && a == b && a.level < maxLevel;
  }

  /// 글 없는 그림 안내 (정령을 연구소로, 정령끼리 붙이기).
  Widget _hintView(ForestGame g) {
    final hint = g.dragHint;
    final root = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    final geo = _geo;
    if (hint == null || root == null || geo == null) {
      return const SizedBox.shrink();
    }
    final from = _cellCenter(hint.from), to = _cellCenter(hint.to);
    final piece = g.at(hint.from);
    if (from == null || to == null || piece == null) {
      return const SizedBox.shrink();
    }
    return Positioned.fill(
      child: DragHint(
        key: ValueKey('${hint.from}${hint.to}${hint.kind}'),
        from: root.globalToLocal(from),
        to: root.globalToLocal(to),
        cell: geo.cellW,
        piece: piece,
        kind: hint.kind,
      ),
    );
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
      child: IgnorePointer(
        child: PieceView(
          piece: drag.piece,
          fairyPose: FairyPose.facing(drag.dx),
        ),
      ),
    );
  }

  Widget _hud(ForestGame g) {
    final next = g.untilNextEnergy(DateTime.now());
    String fmt(Duration d) =>
        '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Hud(
            energy: g.energy,
            maxEnergy: g.energyCap,
            nextEnergy: next == null ? null : fmt(next),
            leaves: g.leaves,
            coins: g.coins,
            onMenu: _menu,
            theme: _theme,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _onMap = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _Ui.panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _Ui.gold),
                  ),
                  child: const Text(
                    '지도',
                    style: TextStyle(color: Color(0xFFFFE9B0), fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(child: _progressChip(g)),
              const SizedBox(width: 6),
              Flexible(child: _labChip(g)),
              if (g.furnaceTeased || g.stone > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '🪨 ${g.stone}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFFFE9B0),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 동굴 앞: 요정(3막부터 드워프도)이 말풍선으로 대사를 하고 부탁을 하나씩 한다.
  /// 가운데에는 숲의 이음돌. 2막 끝에 바위 아래에서 드러나고, 첫 융합을 바치면 다시 빛난다.
  Widget _cave(ForestGame g) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final line = g.scene.firstOrNull;
        final order = g.orders.firstOrNull;
        final speaker =
            line?.speaker ??
            (order?.template.isStory == true
                ? order!.template.speaker
                : Speaker.fairy);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (g.furnaceTeased)
              Positioned(
                left: w * 0.5 - w * 0.07,
                top: h * 0.66,
                child: _ieumdol(w * 0.14, lit: g.won),
              ),
            Positioned(
              left: w * 0.03,
              bottom: 0,
              height: h * 0.44,
              child: _wiggle(
                Image.asset(
                  'assets/cast/fairy_bust.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
                active: speaker == Speaker.fairy,
              ),
            ),
            if (line != null)
              Positioned(
                right: 0,
                bottom: 0,
                height: h * 0.46,
                child: _wiggle(
                  Image.asset(
                    'assets/cast/scientist_bust.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                  active: speaker == Speaker.scientist,
                ),
              ),
            if (g.furnaceTeased)
              Positioned(
                right: w * 0.25,
                top: h * 0.62,
                child: _wiggle(
                  Text('🧔', style: TextStyle(fontSize: w * 0.095)),
                  active: speaker == Speaker.dwarf,
                ),
              ),
            Positioned(
              left: w * 0.12,
              right: w * 0.12,
              top: 0,
              child: GestureDetector(
                onTap: line == null ? null : _advanceScene,
                child: _bubble(g, line, order, w),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 이음돌 (가칭): 빛을 잃은 고대의 돌.
  Widget _ieumdol(double size, {required bool lit}) => Container(
    width: size,
    height: size * 0.8,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFF6E7570),
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(size * 0.5),
        bottom: Radius.circular(size * 0.12),
      ),
      border: Border.all(color: const Color(0xFF3E4440), width: 2),
      boxShadow: [
        BoxShadow(
          color: (lit ? const Color(0xFFFFF1A8) : const Color(0xFF9FD8FF))
              .withValues(alpha: lit ? 0.95 : 0.35),
          blurRadius: lit ? size * 0.8 : size * 0.25,
          spreadRadius: lit ? size * 0.1 : 0,
        ),
      ],
    ),
    child: Text(
      '◇',
      style: TextStyle(
        fontSize: size * 0.4,
        color: lit ? const Color(0xFFFFF1A8) : const Color(0xFFB8D6E0),
        height: 1,
      ),
    ),
  );

  Widget _wiggle(Widget child, {required bool active}) {
    if (!active) return Opacity(opacity: 0.85, child: child);
    return TweenAnimationBuilder<double>(
      key: ValueKey('${_game?.storyDone}-${_game?.scene.length}'),
      tween: Tween(begin: -10, end: 0),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (context, dy, child) =>
          Transform.translate(offset: Offset(0, dy), child: child),
      child: child,
    );
  }

  Widget _bubble(ForestGame g, Line? line, ActiveOrder? order, double w) {
    final text = TextStyle(
      color: const Color(0xFF3B2A17),
      fontSize: w * 0.034,
      height: 1.3,
    );
    final small = text.copyWith(
      fontSize: w * 0.028,
      color: const Color(0xFF7A6148),
    );
    Widget who(Speaker s) => speakerName[s]!.isEmpty
        ? const SizedBox.shrink()
        : Text(
            speakerName[s]!,
            style: small.copyWith(
              fontWeight: FontWeight.bold,
              color: s == Speaker.dwarf
                  ? const Color(0xFF8A4B1F)
                  : const Color(0xFF9B3F86),
            ),
          );

    final Widget body;
    if (line != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          who(line.speaker),
          Text(
            line.text,
            style: line.speaker == Speaker.narrator
                ? text.copyWith(
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF5A6B4A),
                  )
                : text,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text('탭해서 계속 ▶', style: small),
          ),
        ],
      );
    } else if (g.won) {
      body = Text('숲의 이음돌이 빛나고 있어요. 다음 이야기: 용광로', style: text);
    } else if (order == null) {
      body = Text('지금은 부탁할 게 없어', style: text);
    } else {
      final t = order.template;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (t.isStory) who(t.speaker),
              if (t.isStory) const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t.isStory ? '📜 ${t.act}-${_storyNo(t)} ${t.title}' : t.title,
                  style: text.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (!t.isStory)
                InkWell(
                  onTap: () {
                    g.skipOrder();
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
          if (t.request != null) Text(t.request!, style: text),
          SizedBox(height: w * 0.01),
          Wrap(
            spacing: w * 0.025,
            runSpacing: w * 0.008,
            children: [
              for (var i = 0; i < t.needs.length; i++)
                Text.rich(
                  TextSpan(
                    children: [
                      itemSpan(t.needs[i].chain, t.needs[i].level, w * 0.07),
                      TextSpan(
                        text:
                            ' ${itemName(t.needs[i].chain, t.needs[i].level)} '
                            '${order.delivered[i]}/${t.needs[i].count}',
                      ),
                    ],
                  ),
                  style: text.copyWith(
                    fontWeight: FontWeight.w600,
                    color: order.delivered[i] >= t.needs[i].count
                        ? const Color(0xFF3C8A2E)
                        : null,
                  ),
                ),
            ],
          ),
          SizedBox(height: w * 0.006),
          Text.rich(
            TextSpan(
              style: small,
              children: [
                const TextSpan(text: '보상 '),
                ..._rewardSpans(t, w * 0.036),
                const TextSpan(text: '· 보드 위 요정에게 가져다줘'),
              ],
            ),
          ),
          // 연구소 Lv2부터 받는 두 번째 주문 (한 줄로).
          for (final (i, o) in g.orders.indexed.skip(1))
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: small.copyWith(fontWeight: FontWeight.w600),
                      children: [
                        TextSpan(text: '＋ ${o.template.title}: '),
                        for (var k = 0; k < o.template.needs.length; k++) ...[
                          itemSpan(
                            o.template.needs[k].chain,
                            o.template.needs[k].level,
                            w * 0.05,
                          ),
                          TextSpan(
                            text:
                                '${o.delivered[k]}/${o.template.needs[k].count} ',
                          ),
                        ],
                        ..._rewardSpans(o.template, w * 0.03),
                      ],
                    ),
                  ),
                ),
                if (!o.template.isStory)
                  InkWell(
                    onTap: () {
                      g.skipOrder(i);
                      _changed();
                    },
                    child: Icon(
                      Icons.refresh,
                      size: w * 0.04,
                      color: const Color(0xFF8D6A3F),
                    ),
                  ),
              ],
            ),
        ],
      );
    }
    // 말하는 이에 따라 말풍선 그림(소현 제공)과 꼬리가 바뀐다. 모서리 장식은 그대로 두고 가운데만 늘린다.
    final speaker =
        line?.speaker ??
        (order?.template.isStory == true
            ? order!.template.speaker
            : Speaker.fairy);
    if (speaker == Speaker.scientist) {
      // 과학자 말풍선 (assets/ui/bubble_lab*.png, 틀 825x780 + 꼬리 따로).
      // 꼬리는 오른쪽 아래 과학자 쪽, 틀 아래 테두리 뒤로 살짝 숨긴다.
      const art = 4.5;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: w * 0.09,
            bottom: -125 / art + 14,
            width: 130 / art,
            height: 125 / art,
            child: Image.asset(
              'assets/ui/bubble_lab_tail_r.png',
              filterQuality: FilterQuality.medium,
            ),
          ),
          const Positioned.fill(
            child: NineSlice(
              asset: 'assets/ui/bubble_lab.png',
              centerSlice: Rect.fromLTRB(180, 300, 680, 690),
              scale: art,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              175 / art,
              165 / art,
              140 / art,
              80 / art,
            ),
            child: body,
          ),
        ],
      );
    }
    // 숲 말풍선 (assets/ui/bubble_*.png, 1033x380). 꼬리는 말하는 쪽:
    // 요정(왼쪽 상체)은 왼쪽, 드워프는 오른쪽, 해설·드래곤 목소리는 꼬리 없음.
    const art = 3.5; // 그림 px → 화면 논리 px 비율
    final asset = switch (speaker) {
      Speaker.fairy => 'assets/ui/bubble_left.png',
      Speaker.dwarf => 'assets/ui/bubble_right.png',
      _ => 'assets/ui/bubble_none.png',
    };
    return Stack(
      children: [
        Positioned.fill(
          child: NineSlice(
            asset: asset,
            centerSlice: const Rect.fromLTRB(200, 165, 830, 205),
            scale: art,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            70 / art,
            100 / art,
            60 / art,
            150 / art,
          ),
          child: body,
        ),
      ],
    );
  }

  static int _storyNo(OrderTemplate t) =>
      storyOrders.indexOf(t) - (t.act - 1) * storiesPerAct + 1;

  /// 연구소 칩: 레벨, 연구 데이터, 정령 생산. 탭하면 연구소 정보.
  Widget _labChip(ForestGame g) => GestureDetector(
    onTap: _openLab,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _Ui.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB58CE0)),
      ),
      child: Text(
        '🔬Lv${g.labLevel} ${g.labResearch}${g.nextLabThreshold == null ? '' : '/${g.nextLabThreshold}'}'
        ' · ⚡+${_num(g.powerPerTick)}/10분',
        style: const TextStyle(color: Color(0xFFFFE9B0), fontSize: 12),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  /// 상단 진행 칩: 3막을 마치기 전엔 막 진행도, 그 뒤엔 첫 융합 재료.
  Widget _progressChip(ForestGame g) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: _Ui.panel,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _Ui.gold.withValues(alpha: 0.7)),
    ),
    child: Text.rich(
      g.goalRevealed
          ? TextSpan(
              children: [
                const TextSpan(text: '첫 융합 '),
                for (final (c, l) in goalParts) ...[
                  itemSpan(c, l, 20),
                  TextSpan(
                    text: g.goalDelivered.contains((c, l)) ? '✅ ' : '⬜ ',
                  ),
                ],
              ],
            )
          : TextSpan(
              text:
                  '${g.act}막 ${actTitles[g.act - 1]} ${g.actProgress}/$storiesPerAct',
            ),
      style: const TextStyle(color: Color(0xFFFFE9B0), fontSize: 12),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );

  Widget _bottomBar(ForestGame g, _Drag? drag) {
    final sellHot = drag != null && _overSell(drag.global);
    final sellable = drag?.piece is ItemPiece;
    Widget unlockButton(Chain chain) {
      final spec = generators[chain]!;
      final cost = Text.rich(
        TextSpan(
          style: const TextStyle(fontSize: 10.5),
          children: [
            resSpan(Res.leaf, spec.leafCost, 13),
            if (spec.logCost > 0) const TextSpan(text: '+ '),
            if (spec.logCost > 0) itemSpan(Chain.wood, 3, 14),
            if (spec.logCost > 0) TextSpan(text: '정령${spec.logCost}'),
          ],
        ),
      );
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  generatorImage(chain, 18),
                  Text(
                    ' ${spec.name} 열기',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              cost,
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x99000000)],
        ),
      ),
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
                  : _Ui.panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _Ui.gold, width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                resIcon(Res.coin, 18),
                Text(
                  sellable ? '여기 놓으면 판매' : '판매',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFFFE9B0),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _fusionButton(g),
          const SizedBox(width: 6),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            onPressed: _openShop,
            child: const Text('생성기', style: TextStyle(fontSize: 12)),
          ),
          const Spacer(),
          if (g.act == 1 && g.actComplete) unlockButton(Chain.flower),
          if (g.act == 2 && g.actComplete) unlockButton(Chain.stone),
          if (g.unlockedGenerators.length == Chain.values.length)
            Text(
              '머지 ${g.mergeCount}번',
              style: const TextStyle(color: Colors.white60),
            ),
        ],
      ),
    );
  }

  /// 융합 메뉴 버튼 (소현 제공 플라스크). 잠겨 있으면 흑백에 자물쇠.
  Widget _fusionButton(ForestGame g) {
    final open = g.fusionUnlocked;
    Widget flask = Image.asset(
      'assets/ui/menu_fusion.png',
      width: 32,
      height: 32,
      filterQuality: FilterQuality.medium,
    );
    if (!open) {
      flask = Opacity(
        opacity: 0.55,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: flask,
        ),
      );
    }
    return GestureDetector(
      onTap: _openFusion,
      child: Container(
        width: 60,
        height: 52,
        decoration: BoxDecoration(
          color: open ? const Color(0xE64A3466) : _Ui.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: open ? const Color(0xFFB58CE0) : _Ui.gold,
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                flask,
                Text(
                  '융합',
                  style: TextStyle(
                    fontSize: 11,
                    color: open ? Colors.white : const Color(0xB3FFE9B0),
                  ),
                ),
              ],
            ),
            if (!open)
              const Positioned(
                right: 4,
                top: 3,
                child: Text('🔒', style: TextStyle(fontSize: 11)),
              ),
          ],
        ),
      ),
    );
  }
}

/// 화면 공용 색 (상단 금빛 프레임에 맞춘다).
abstract final class _Ui {
  static const night = Color(0xFF16200F);
  static const gold = Color(0xFFC9963B);
  static const panel = Color(0xD92A1D12);
}

/// 화면 전체 배경: 보드 그림을 크게 흐려 깔고 위·아래를 살짝 어둡게.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  /// 보드 그림 맨 위 하늘색과 맨 아래 땅색을 화면 끝까지 이어, 한 장의 그림처럼 보이게 한다.
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF9CC3DF), // 하늘
          Color(0xFFC3D7E2),
          Color(0xFFC3D7E2),
          Color(0xFF7A9A4E), // 동굴 옆 풀밭
          Color(0xFF857265), // 보드 테두리 돌
          Color(0xFF6E5D54),
          Color(0xFF2E2424), // 땅
        ],
        stops: [0, 0.12, 0.26, 0.33, 0.37, 0.85, 1],
      ),
    ),
  );
}
