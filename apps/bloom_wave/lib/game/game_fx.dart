// 연출 상태: 보드 칸의 "보이는" 상태(엔진보다 조금 늦게 바뀜), 개화·발아 애니메이션, 물뿌리개·물줄기, 비행, 꽃잎 등.
// TickEvent → 연출 타임라인. 각 틱의 연출은 다음 틱 전에 끝나도록 틱 간격 안에 맞춘다. 입력은 잠그지 않는다.
// 시간은 화면의 Ticker 가 update(dt) 로 밀어 준다 (테스트에서는 pump 로 결정적으로 진행).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../domain/engine.dart';
import '../ui/theme.dart' show kW;
import 'game_layout.dart';

class WaterStream {
  WaterStream(
    this.start,
    this.from,
    this.to,
    this.color, {
    this.ms = 320,
    this.arc = 60,
  });
  final double start;
  final Offset from, to;
  final Color color;

  /// 물줄기가 보이는 시간, 위로 휘는 높이 (물뿌리개에서 떨어지는 물은 짧고 곧다)
  final double ms, arc;
}

/// 보드 위 물뿌리개 그림의 너비 (논리 좌표). 칸 크기에 맞추되 너무 작거나 크지 않게
double canWidth(double cellSize) => (cellSize * 2.4).clamp(130.0, 220.0);

/// 슬롯 하나의 물뿌리개 (2026-11-29): 이번 틱에 필 칸들 위를 윗줄부터, 한 칸씩 옮겨 가며 물을 준다.
/// [keys] = (시각, 꼭지 자리) — 그 사이는 부드럽게 옮겨 간다
class CanTrack {
  CanTrack(this.color, this.born);
  Color color;
  final double born;
  final List<(double, Offset)> keys = [];

  /// 이 시각부터 사라진다 (다음 틱이 이어지면 뒤로 밀린다)
  double fadeAt = 1e18;

  static const fadeInMs = 210.0, fadeOutMs = 330.0;

  /// t 시각의 꼭지 자리
  Offset spoutAt(double t) {
    if (t <= keys.first.$1) return keys.first.$2;
    for (var k = 1; k < keys.length; k++) {
      final (t1, p1) = keys[k];
      if (t <= t1) {
        final (t0, p0) = keys[k - 1];
        final u = t1 <= t0 ? 1.0 : (t - t0) / (t1 - t0);
        final e = u * u * (3 - 2 * u); // 부드럽게 출발·도착
        return Offset.lerp(p0, p1, e)!;
      }
    }
    return keys.last.$2;
  }

  /// 0~1: 나타나기·사라지기
  double alphaAt(double t) {
    final a = ((t - born) / fadeInMs).clamp(0.0, 1.0);
    final b = 1 - ((t - fadeAt) / fadeOutMs).clamp(0.0, 1.0);
    return math.min(a, b);
  }

  bool gone(double t) => t > fadeAt + fadeOutMs;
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

  /// 슬롯별 물뿌리개 (물을 주는 동안만)
  final Map<int, CanTrack> cans = {};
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
    cans.clear();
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
    streams.removeWhere((s) => now - s.start > s.ms);
    cans.removeWhere((_, c) => c.gone(now));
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
    cans.clear();
    petals.clear();
    for (var i = 0; i < flying.length; i++) {
      flying[i] = null;
    }
    dim = false;
    failGray = false;
    celebrateStart = -1e9;
    notifyListeners();
  }

  void _setCell(int i, int st) {
    // 늦게 도착한 발아가 이미 핀 칸을 되돌리지 않게
    if (st == sprout && vis[i] == bloom) return;
    vis[i] = st;
    animStart[i] = now;
  }

  // ───── 물뿌리개 웨이브 (2026-11-29, docs/09) ─────
  // 슬롯마다 물뿌리개 하나가 이번 틱에 필 칸들을 윗줄부터, 같은 줄은 왼쪽부터 한 칸씩 찾아가 물을 준다.
  // 꼭지에서 떨어진 물이 닿는 순간 그 칸이 피고, 그 꽃 때문에 발아하는 이웃 칸은 조금 뒤에 돋는다.
  // 시간은 모두 틱 간격에 비례한다 (2026-11-29: 틱을 늘려 연출을 느리게). 기본 틱 675ms 기준으로
  // 첫 칸으로 옮겨 가기 90 · 칸 사이 최대 108(칸 전체는 틱의 50% 이내, 그중 40%는 멈춰 붓기)
  // · 물 떨어지기 108 · 핀 뒤 이웃 발아 148ms

  /// 물뿌리개가 첫 칸으로 옮겨 가는 시간, 칸 사이 최대 간격, 칸 위에서 멈추는 몫,
  /// 꼭지에서 칸까지 물이 떨어지는 시간, 꽃이 핀 뒤 이웃이 발아하기까지 (틱 간격에 대한 비율)
  static const canGlide = 0.133,
      cellStepMax = 0.16,
      cellHold = 0.4,
      dropFall = 0.16,
      sproutAfter = 0.22;

  /// 줄 위 꼭지 자리: 그 줄 칸들의 가운데 위, 꽃이 솟은 높이보다 조금 위.
  /// 몸통이 꼭지 오른쪽으로 그림 너비의 약 85% 뻗으므로 화면 밖으로 나가지 않게 가로를 묶는다
  Offset _spoutOver(List<int> row) {
    final cs = layout.cellSize;
    var x = 0.0;
    for (final i in row) {
      x += layout.cellCenter(i).dx;
    }
    x /= row.length;
    final y = layout.cellCenter(row.first).dy - cs * 0.95;
    final w = canWidth(cs);
    return Offset(x.clamp(16.0, kW - w * 0.9), y);
  }

  void onTick(TickEvent ev, int tickMs) {
    final w = level.width;
    final bloomAt = <int, double>{};
    final glideMs = tickMs * canGlide, fallMs = tickMs * dropFall;
    for (final b in ev.blooms) {
      final color = Color(
        0xFF000000 | int.parse(level.palette[b.color].substring(1), radix: 16),
      );
      // 줄(y)마다 묶고 위에서 아래로, 같은 줄은 왼쪽부터
      final byRow = <int, List<int>>{};
      for (final i in b.cells) {
        (byRow[i ~/ w] ??= []).add(i);
      }
      final ys = byRow.keys.toList()..sort();
      final rows = [for (final y in ys) byRow[y]!..sort()];
      // 한 칸씩: 칸 위로 옮겨 가서 잠깐 멈춰 물을 붓고 다음 칸으로 (2026-11-29)
      final order = [for (final r in rows) ...r];
      final step = math.min(
        tickMs * cellStepMax,
        tickMs * 0.5 / math.max(1, order.length),
      );
      final hold = step * cellHold;

      final track = cans[b.slot];
      final can = track == null || track.gone(now)
          ? (cans[b.slot] = CanTrack(color, now))
          : track;
      can.color = color;
      // 지금 자리(처음이면 첫 칸 바로 위)에서 첫 칸으로
      final first = _spoutOver([order.first]);
      final here = can.keys.isEmpty
          ? first - const Offset(0, 40)
          : can.spoutAt(now);
      can.keys
        ..removeWhere((k) => k.$1 >= now)
        ..add((now, here));
      var last = now;
      for (var k = 0; k < order.length; k++) {
        final i = order[k];
        final pour = now + glideMs + k * step;
        final spout = _spoutOver([i]);
        can.keys
          ..add((pour, spout))
          ..add((pour + hold, spout));
        streams.add(
          WaterStream(
            pour,
            spout,
            layout.cellCenter(i),
            color,
            ms: fallMs * 2.3,
            arc: 0,
          ),
        );
        final at = pour + fallMs;
        bloomAt[i] = at;
        _pending.add(_Pending(at, () => _setCell(i, bloom)));
        last = math.max(last, at);
      }
      // 물이 다 떨어지면 사라진다. 다음 틱이 이어지면 그때 다시 미룬다
      can.fadeAt = ev.emptied.contains(b.slot)
          ? last + tickMs * 0.13
          : last + tickMs;
      slotPulse[b.slot] = now;
    }
    // 전염: 이 칸을 발아시킨 꽃(8방향 이웃 중 가장 먼저 핀 칸)이 핀 직후에 돋는다
    final h = level.height;
    for (final j in ev.sprouted) {
      var t = double.infinity;
      final x = j % w, y = j ~/ w;
      for (final (dx, dy) in dir8) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        final at = bloomAt[ny * w + nx];
        if (at != null && at < t) t = at;
      }
      final at = t.isFinite ? t + tickMs * sproutAfter : now + tickMs * 0.31;
      _pending.add(_Pending(at, () => _setCell(j, sprout)));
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
