// 연출 상태: 보드 칸의 "보이는" 상태(엔진보다 조금 늦게 바뀜), 개화·발아 애니메이션, 물줄기, 비행, 꽃잎 등.
// TickEvent → 연출 타임라인. 각 틱의 연출은 다음 틱 전에 끝나도록 틱 간격 안에 맞춘다. 입력은 잠그지 않는다.
// 시간은 화면의 Ticker 가 update(dt) 로 밀어 준다 (테스트에서는 pump 로 결정적으로 진행).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../domain/engine.dart';
import 'game_layout.dart';

class WaterStream {
  WaterStream(this.start, this.from, this.to, this.color);
  final double start;
  final Offset from, to;
  final Color color;
}

class Fly {
  Fly(this.start, this.from, this.k0);
  final double start;
  final Offset from;
  final double k0;
}

class Petal {
  Petal(this.start, this.from, this.dx, this.dy, this.rot, this.color, this.k);
  final double start;
  final Offset from;
  final double dx, dy, rot;
  final Color color;
  final int k;
}

class _Pending {
  _Pending(this.at, this.run);
  final double at;
  final VoidCallback run;
}

class GameFx extends ChangeNotifier {
  GameFx(this.level, this.layout)
    : vis = Int8List(level.cells.length),
      animStart = Float64List(level.cells.length)
        ..fillRange(0, level.cells.length, -1e9),
      slotPulse = List.filled(level.slotCount, -1e9, growable: true),
      flying = List.filled(level.slotCount, null, growable: true);

  final Level level;

  /// 화면 배치. 슬롯이 늘면 [relayout] 으로 바꾼다
  GameLayout layout;

  /// 슬롯 수가 바뀐 배치로 갈아 끼운다 (슬롯 추가 아이템)
  void relayout(GameLayout l) {
    layout = l;
    // 줄이 사라지면 남은 줄이 새 자리로 미끄러져 간다 (그리는 x 는 [laneX])
    while (slotPulse.length < l.slots.length) {
      slotPulse.add(-1e9);
      flying.add(null);
    }
  }

  /// 즉시 개화 아이템으로 고를 수 있는 슬롯 (고르는 중일 때만)
  List<int> selectable = const [];

  /// 지금 시각 (ms)
  double now = 0;

  /// 보이는 칸 상태 (엔진 상태를 연출 시차만큼 늦게 따라간다)
  final Int8List vis;

  /// 칸별 마지막 변화(개화·발아) 시작 시각
  final Float64List animStart;
  final List<double> slotPulse;
  final List<Fly?> flying;
  final List<WaterStream> streams = [];
  final List<Petal> petals = [];
  final List<_Pending> _pending = [];
  final List<_Pending> _timers = [];

  double bounceStart = -1e9;
  List<int> bounceLanes = const [];
  double shakeStart = -1e9;
  double celebrateStart = -1e9;
  bool dim = false;
  bool failGray = false;

  /// 누르고 있는 물방울의 색 (보드 미리보기), 누르고 있는 줄
  int? previewColor;
  int? pressedLane;

  /// 메시지 한 줄 (힌트 등)
  String msg = '';
  Color msgColor = const Color(0xFF7A736A);
  double msgStart = -1e9;

  // ───── 완성 마무리 연출 (2026-11-05) ─────
  // 보드를 화면 가로에 맞춰 키운 뒤(zoom), 위에서 아래로 한 줄씩 "개화 → 만개" 애니메이션(full_<스킨> 시트)을 재생한다.
  // 재생 전 칸은 개화 그대로, 끝난 칸은 만개 모습(마지막 프레임)으로 남는다
  /// 연출 시작 시각 (없으면 null)
  double? finaleStart;

  /// 보드가 커져서 갈 자리 (논리 좌표)
  Rect? finaleTarget;
  double finaleZoomMs = 500, finaleSweepAt = 650, finaleSweepMs = 1400;

  /// 칸 하나의 만개 애니메이션 길이
  double finaleBloomMs = 400;

  /// 칸별 만개 애니메이션 시작 시각 (마무리 연출 전에는 아주 작은 값)
  late final Float64List fullStart = Float64List(level.cells.length)
    ..fillRange(0, level.cells.length, -1e9);

  /// 칸의 만개가 시작됐나
  bool fullStarted(int i) => finaleStart != null && now >= fullStart[i];

  /// 보드 확대 진행도 0~1 (부드럽게)
  double get finaleZoom {
    final s = finaleStart;
    if (s == null) return 0;
    final t = ((now - s) / finaleZoomMs).clamp(0.0, 1.0);
    return 1 - math.pow(1 - t, 3).toDouble();
  }

  /// 줄 하나가 다음 줄보다 늦게 시작하는 시간
  double get _rowDelay => finaleSweepMs / math.max(1, level.height);

  /// 마지막 줄까지 만개가 끝나는 시각 (연출 시작 기준 ms)
  double get finaleSweepEnd => finaleSweepAt + finaleSweepMs + finaleBloomMs;

  /// 마무리 연출 시작: 모든 칸이 위에서 아래로(같은 줄은 왼쪽부터 조금씩) 만개한다
  void startFinale(Rect target, {double? bloomMs}) {
    finaleStart = now;
    finaleTarget = target;
    if (bloomMs != null) finaleBloomMs = bloomMs;
    streams.clear();
    // 아직 처리 안 된 개화·발아(마지막 틱의 시차)는 지금 끝낸다 — 나중에 시각을 덮어쓰지 않게
    for (final p in _pending) {
      p.run();
    }
    _pending.clear();
    for (var i = 0; i < vis.length; i++) {
      if (level.cells[i] == empty) continue;
      vis[i] = bloom;
      final x = i % level.width, y = i ~/ level.width;
      fullStart[i] = now + finaleSweepAt + y * _rowDelay + x * 4;
    }
  }

  // ───── 씨앗 뿌리기 → [플레이] → 흙 덮기 (2026-12-08 기획 변경) ─────
  // 스테이지가 시작되면(안내창이 모두 닫힌 뒤) 빈 흙(화단) 위 그림 칸마다 그 색 씨앗이 떨어지고 그대로 멈춘다.
  // 플레이어는 원하는 만큼 씨앗 색을 보고(색을 미리 볼 수 있는 유일한 때) [플레이]를 누른다.
  // 누르면 위에서 아래로 흙이 덮여 씨앗이 가려지고 플레이가 시작된다. 덮인 뒤에는 그림 칸과 빈 칸이 똑같은 흙이다.
  // 시작 발아 칸은 흙이 덮인 다음에 싹이 돋는다. 규칙에는 영향이 없다(순수 연출).

  /// 씨앗 뿌리기 시작 시각 (아직 시작 전이면 null: 빈 흙만 보인다)
  double? sowStart;

  /// 흙 덮기 시작 시각 ([플레이]를 누른 때, 그전이면 null)
  double? coverStart;

  /// 씨앗이 떨어지기 시작하는 시각이 퍼지는 폭, 씨앗 하나가 떨어지는 시간
  static const sowSpreadMs = 520.0, seedFallMs = 220.0;

  /// 맨 윗줄 → 맨 아랫줄까지 흙이 덮이는 데 걸리는 시간, 칸 하나가 덮이는 시간
  static const coverSweepMs = 520.0, coverCellMs = 240.0;

  /// [플레이]를 누른 뒤 흙이 다 덮일 때까지
  static const coverTotalMs = coverSweepMs + 60 + coverCellMs;

  /// 칸마다 고정된 0~1 난수 (씨앗 떨어지는 순서·흙 결)
  static double cellNoise(int i, [int salt = 0]) {
    var h = (i * 374761393 + salt * 668265263) & 0x7fffffff;
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff;
    return (h & 0xffff) / 0x10000;
  }

  /// 씨앗을 뿌린다. 시작 발아 칸의 싹은 흙이 덮일 때까지 돋지 않는다
  void startSow() {
    sowStart = now;
    for (var i = 0; i < vis.length; i++) {
      if (vis[i] == sprout) animStart[i] = double.infinity;
    }
  }

  /// 씨앗을 다 뿌리고 [플레이]를 기다리는 중인가 (대기열은 잠긴다)
  bool get awaitingPlay => sowStart != null && coverStart == null;

  /// [플레이]: 흙을 덮기 시작한다
  void startCover() {
    if (sowStart == null) startSow();
    coverStart = now;
    for (var i = 0; i < vis.length; i++) {
      if (vis[i] == sprout && animStart[i] > now) {
        animStart[i] = now + coverTotalMs;
      }
    }
  }

  /// 흙이 덮이는 중인가
  bool get covering {
    final s = coverStart;
    return s != null && now - s < coverTotalMs;
  }

  /// 흙 덮기를 바로 끝낸다 (덮이는 중에 물방울을 넣으면)
  void finishCover() {
    if (!covering) return;
    coverStart = now - coverTotalMs;
    for (var i = 0; i < vis.length; i++) {
      if (vis[i] == sprout && animStart[i] > now) animStart[i] = now;
    }
  }

  /// 씨앗이 떨어진 정도 0~1 (아직 안 뿌렸으면 0)
  double seedFall(int i) {
    final s = sowStart;
    if (s == null) return 0;
    final t = (now - s - cellNoise(i) * sowSpreadMs) / seedFallMs;
    return t.clamp(0.0, 1.0);
  }

  /// 흙이 덮인 정도 0~1. 보드의 모든 칸(빈 칸 포함)에 같은 흙이 덮인다
  double cover(int i) {
    final s = coverStart;
    if (s == null) return 0;
    final y = i ~/ level.width;
    final at =
        coverSweepMs * y / math.max(1, level.height - 1) + cellNoise(i, 1) * 60;
    return ((now - s - at) / coverCellMs).clamp(0.0, 1.0);
  }

  final Map<int, double> _laneX = {};

  /// 줄을 그릴 x: 배치가 바뀌면 목표 자리로 부드럽게 따라간다 (약 0.25초)
  double laneX(int lane) => _laneX[lane] ?? layout.laneXs[lane];

  void update(double dt) {
    now += dt;
    final k = 1 - math.exp(-dt / 70);
    for (final li in layout.laneIds) {
      final target = layout.laneXs[li];
      final cur = _laneX[li];
      _laneX[li] = cur == null || (cur - target).abs() < 0.5
          ? target
          : cur + (target - cur) * k;
    }
    if (_pending.isNotEmpty) {
      final due = _pending.where((p) => p.at <= now).toList();
      _pending.removeWhere((p) => p.at <= now);
      for (final p in due) {
        p.run();
      }
    }
    if (_timers.isNotEmpty) {
      final due = _timers.where((p) => p.at <= now).toList();
      _timers.removeWhere((p) => p.at <= now);
      for (final p in due) {
        p.run();
      }
    }
    streams.removeWhere((s) => now - s.start > 320);
    petals.removeWhere((p) => now - p.start > 1400);
    notifyListeners();
  }

  /// ms 뒤에 한 번 (연출 시계 기준)
  void after(double ms, VoidCallback run) =>
      _timers.add(_Pending(now + ms, run));

  /// 진행 중인 칸 연출은 버리고 상태를 그대로 그린다 (재시작)
  void syncBoard(State s) {
    _pending.clear();
    for (var i = 0; i < vis.length; i++) {
      vis[i] = s.cell[i];
      animStart[i] = -1e9;
    }
    streams.clear();
    petals.clear();
    for (var i = 0; i < flying.length; i++) {
      flying[i] = null;
    }
    dim = false;
    failGray = false;
    celebrateStart = -1e9;
    sowStart = null; // 재시작하면 빈 흙부터 다시 뿌리고 [플레이]를 기다린다
    coverStart = null;
    notifyListeners();
  }

  void _setCell(int i, int st) {
    vis[i] = st;
    animStart[i] = now;
  }

  void onTick(TickEvent ev, int tickMs) {
    final budget = tickMs * 0.8;
    for (final b in ev.blooms) {
      final stagger = math.min(40.0, budget / math.max(1, b.cells.length));
      final from = layout.slots[b.slot];
      final color = Color(
        0xFF000000 | int.parse(level.palette[b.color].substring(1), radix: 16),
      );
      for (var k = 0; k < b.cells.length; k++) {
        final i = b.cells[k];
        _pending.add(
          _Pending(now + k * stagger + 70, () => _setCell(i, bloom)),
        );
        streams.add(
          WaterStream(now + k * stagger, from, layout.cellCenter(i), color),
        );
      }
      slotPulse[b.slot] = now;
    }
    // 전염: 개화와 같은 프레임 (조금 늦게 돋아 보이도록)
    final sStagger = math.min(24.0, budget / math.max(1, ev.sprouted.length));
    for (var k = 0; k < ev.sprouted.length; k++) {
      final i = ev.sprouted[k];
      _pending.add(
        _Pending(now + 80 + k * sStagger + 60, () => _setCell(i, sprout)),
      );
    }
  }

  /// 줄 맨 앞 → 슬롯 곡선 비행 (엔진 상태는 이미 슬롯에 있음)
  void fly(int slot, int lane) {
    flying[slot] = Fly(
      now,
      layout.laneFront(lane),
      layout.frontR / (layout.slotR * 0.8),
    );
  }

  void bounceFront() {
    bounceLanes = List.of(layout.laneIds);
    bounceStart = now;
  }

  void bounceLane(int lane) {
    bounceLanes = [lane];
    bounceStart = now;
  }

  void shake() => shakeStart = now;

  void failFx() {
    shake();
    failGray = true;
    dim = true;
  }

  void celebrate(math.Random rng) {
    celebrateStart = now;
    final colors = [
      for (final h in level.palette)
        Color(0xFF000000 | int.parse(h.substring(1), radix: 16)),
    ];
    final o = layout.boardOuter;
    for (var k = 0; k < 40; k++) {
      petals.add(
        Petal(
          now + k * 18,
          Offset(
            o.center.dx + (rng.nextDouble() - 0.5) * layout.boardW,
            o.center.dy - layout.boardH / 2 - 40,
          ),
          (rng.nextDouble() - 0.5) * 400,
          500 + rng.nextDouble() * 500,
          (rng.nextDouble() - 0.5) * 8,
          colors[k % colors.length],
          k,
        ),
      );
    }
  }

  void flash(String text, Color color) {
    msg = text;
    msgColor = color;
    msgStart = now;
  }

  // ---------- 그리기용 계산 ----------

  /// 칸의 크기 배율 (개화 0.6→1.15→1, 클리어 반짝, 만개) — 스프라이트가 없을 때의 코드 그리기용
  double cellScale(int i) {
    var s = 1.0;
    if (vis[i] == bloom) {
      final t = (now - animStart[i]) / 260;
      if (t >= 0 && t < 1) {
        s = t < 0.5 ? 0.6 + 0.55 * (t / 0.5) : 1.15 - 0.15 * ((t - 0.5) / 0.5);
      }
    }
    // 시트가 없을 때(코드 그리기): 만개하면 꽃이 조금 더 커진 채로 남는다
    if (fullStarted(i)) {
      final t = ((now - fullStart[i]) / finaleBloomMs).clamp(0.0, 1.0);
      s *= 1 + 0.12 * t;
    }
    return s * celebrateScale(i);
  }

  /// 완성 반짝임 배율 (대각선 순서로 1→1.18→1). 스프라이트로 그릴 때는 이것만 쓴다.
  /// 마무리 연출 중에는 그 칸의 다시 개화가 끝난 뒤 한 번 톡 (만개)
  double celebrateScale(int i) {
    if (finaleStart != null) return 1; // 만개는 시트 애니메이션이 맡는다
    final x = i % level.width, y = i ~/ level.width;
    final c = (now - celebrateStart - (x + y) * 35) / 520;
    return c >= 0 && c < 1 ? 1 + 0.18 * math.sin(c * math.pi) : 1;
  }

  /// 싹 글자의 세로 배율 (돋는 연출)
  double sproutScaleY(int i) {
    if (vis[i] != sprout) return 1;
    final t = (now - animStart[i]) / 260;
    if (t < 0 || t >= 1) return 1;
    return 0.3 + 0.7 * _outBack(t);
  }

  double get glowAlpha => 0.35 + 0.35 * (0.5 + 0.5 * math.sin(now / 180));

  /// 슬롯 물방울 위치·배율 (비행 중이면 곡선 위)
  (Offset, double) slotDrop(int slot) {
    final to = layout.slots[slot];
    final f = flying[slot];
    var scale = 1.0;
    var pos = to;
    if (f != null) {
      final k0 = (now - f.start) / 380;
      if (k0 >= 1) {
        flying[slot] = null;
      } else {
        final k = _inOutSine(math.max(0, k0));
        final mx = (f.from.dx + to.dx) / 2,
            my = math.min(f.from.dy, to.dy) - 160;
        final a = (1 - k) * (1 - k), b = 2 * (1 - k) * k, c = k * k;
        pos = Offset(
          a * f.from.dx + b * mx + c * to.dx,
          a * f.from.dy + b * my + c * to.dy,
        );
        scale = f.k0 + (1 - f.k0) * k;
      }
    }
    final p = (now - slotPulse[slot]) / 220;
    if (p >= 0 && p < 1) scale *= 1 + 0.12 * math.sin(p * math.pi);
    return (pos, scale);
  }

  double slotShakeX() {
    final k = (now - shakeStart) / 320;
    if (k < 0 || k >= 1) return 0;
    return math.sin(k * math.pi * 6) * 14 * (1 - k);
  }

  double laneBounce(int lane) {
    final k = (now - bounceStart) / 900;
    if (k < 0 || k >= 1 || !bounceLanes.contains(lane)) return 0;
    return (math.sin(k * math.pi * 2)).abs() * 22 * math.max(0, 1 - k);
  }

  double get msgAlpha {
    final k = (now - msgStart) / 2200;
    if (k < 0 || k >= 1) return 0;
    return k < 0.8 ? 1 : 1 - (k - 0.8) / 0.2;
  }
}

double _outBack(double t) {
  const c1 = 1.70158, c3 = c1 + 1;
  return 1 + c3 * math.pow(t - 1, 3) + c1 * math.pow(t - 1, 2);
}

double _inOutSine(double t) => -(math.cos(math.pi * t) - 1) / 2;
