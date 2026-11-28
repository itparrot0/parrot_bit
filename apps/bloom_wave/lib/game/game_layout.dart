// 게임 화면 배치 (2026-11-04 피드백 반영, 위에서 아래로, 논리 좌표):
//  상단 바 / 보드(가로 최대 1064, 세로 최대 1300) / 활성 슬롯 한 줄(보드와 겹치지 않음) / 대기열 세로 줄들 / 하단 아이템 칸
//  2026-11-23: 대기열만 75% 로 줄이고 줄 상자를 내용 높이로, 요소 사이 여백·좌우 여백·보드 테두리를 줄여
//  남는 공간을 보드에 준다. 슬롯·아이템 칸 크기는 그대로
import 'dart:math' as math;
import 'dart:ui';

import '../domain/engine.dart';
import '../ui/theme.dart';

class GameLayout {
  /// slotCount: 지금 활성 슬롯 수 (슬롯 추가 아이템으로 늘어난다, 최대 6)
  factory GameLayout(
    Level level, {
    double safeTop = 0,
    double safeBottom = 0,
    int? slotCount,
    List<int>? laneIds,
  }) {
    final top = safeTop;
    final bottom = kH - safeBottom;
    final areaTop = top + 200; // 상단 바 아래
    // 하단 아이템 칸(가운데 bottom - 110, 높이 170 → 위 끝 bottom - 195) 위로 15 띄운다
    final areaBottom = bottom - 210;

    // 대기열 (2026-11-23 축소: 물방울 반지름 84 → 63, 줄 폭 240 → 180, 줄 간격 270 → 220).
    // 물방울이 남은 줄만 가운데 정렬로 놓는다 (2026-11-05: 다 쓴 줄은 영역째 사라진다).
    // 줄 폭·물방울 크기는 처음 줄 수로 정해 줄이 사라져도 크기가 바뀌지 않는다.
    // 줄 상자 높이는 보이는 물방울 수(visible)만큼만 — 남는 세로 공간은 보드가 쓴다
    final lanesN = level.lanes.length;
    final ids = laneIds ?? [for (var i = 0; i < lanesN; i++) i];
    final laneW = math.min(180.0, (kW - 120) / lanesN - 24);
    final gap = math.min(220.0, (kW - 120) / lanesN);
    final frontR = math.min(63.0, laneW * 0.36);
    final nextR = frontR * 0.62;
    final visible = math.max(1, level.options.visible);
    final laneHead = frontR + _laneBoxPad; // 줄 상자 위 끝 → 맨 앞 물방울 중심
    final laneTail = _dropY(visible - 1, frontR, nextR) + nextR + _laneBoxPad;
    final laneBlock = laneHead + laneTail; // 줄 상자 높이

    // 활성 슬롯 (크기·간격 그대로): 4칸이면 간격 210·반지름 78. 아이템으로 늘면 간격을 줄여 한 줄에 맞춘다
    final n = slotCount ?? level.slotCount;
    final spacing = math.min(210.0, 1000 / n);
    final slotR = math.min(78.0, spacing * 0.44);
    const slotRow = _slotGap + 78 * 2; // 보드 아래 틈 + 슬롯 줄 (반지름 78 기준, 그대로)

    // 보드: 테두리(여백)까지 포함해 가로 1064 · 세로 boardMax 안 (2026-11-23 재조정).
    //  - 가로 상한 1040 → 1064: 화면 좌우 여백 20 → 8
    //  - 보드 테두리 칸의 35% → 20%: 같은 폭에 칸이 더 크게
    //  - 세로 상한 1000 → 1300: 세로에 막혀 있던 정사각형·세로형 보드가 가로로도 커진다
    final boardMax = math.max(
      500.0,
      math.min(1300.0, areaBottom - areaTop - slotRow - _msgGap - laneBlock),
    );
    const edge = _boardPad * 2;
    final cs = math
        .min(1064 / (level.width + edge), boardMax / (level.height + edge))
        .floorToDouble();
    final boardW = cs * level.width, boardH = cs * level.height;
    final pad = (cs * _boardPad).roundToDouble();
    final outerH = boardH + pad * 2;
    // 보드·슬롯·대기열 한 덩어리를 남는 세로 공간 가운데에 놓는다 (가로로 넓은 보드는 위아래가 남는다)
    final block = outerH + slotRow + _msgGap + laneBlock;
    final boardTop =
        areaTop + math.max(0.0, (areaBottom - areaTop - block) / 2);
    final boardCenter = Offset(kW / 2, boardTop + outerH / 2);
    final boardBottom = boardTop + outerH;

    final slotY = boardBottom + _slotGap + 78;
    final slots = [
      for (var i = 0; i < n; i++)
        Offset(kW / 2 + (i - (n - 1) / 2) * spacing, slotY),
    ];

    final laneTop = slotY + 78 + _msgGap + laneHead;
    final laneBottom = laneTop + laneTail;
    final laneXs = List<double>.filled(lanesN, double.nan);
    for (var k = 0; k < ids.length; k++) {
      laneXs[ids[k]] = kW / 2 + (k - (ids.length - 1) / 2) * gap;
    }
    return GameLayout._(
      top: top,
      bottom: bottom,
      cellSize: cs,
      boardW: boardW,
      boardH: boardH,
      pad: pad,
      boardCenter: boardCenter,
      boardBottom: boardBottom,
      slotR: slotR,
      slots: slots,
      laneW: laneW,
      laneXs: laneXs,
      laneIds: ids,
      laneTop: laneTop,
      laneBottom: laneBottom,
      frontR: frontR,
      nextR: nextR,
      hitR: frontR + 24,
      msgY: slotY + 78 + _msgGap / 2,
      buttonsY: bottom - 110,
      width: level.width,
    );
  }

  GameLayout._({
    required this.top,
    required this.bottom,
    required this.cellSize,
    required this.boardW,
    required this.boardH,
    required this.pad,
    required this.boardCenter,
    required this.boardBottom,
    required this.slotR,
    required this.slots,
    required this.laneW,
    required this.laneXs,
    required this.laneIds,
    required this.laneTop,
    required this.laneBottom,
    required this.frontR,
    required this.nextR,
    required this.hitR,
    required this.msgY,
    required this.buttonsY,
    required this.width,
  });

  final double top, bottom;
  final double cellSize, boardW, boardH, pad;
  final Offset boardCenter;
  final double boardBottom;
  final double slotR;
  final List<Offset> slots;
  final double laneW;

  /// 대기열 줄의 가운데 x (엔진 줄 번호 → x). 사라진 줄은 NaN
  final List<double> laneXs;

  /// 화면에 보이는 줄 (물방울이 남은 줄, 엔진 줄 번호 순)
  final List<int> laneIds;

  /// 줄 맨 앞 물방울 중심 y / 줄 영역 아래 끝
  final double laneTop, laneBottom;
  final double frontR, nextR, hitR;
  final double msgY, buttonsY;
  final int width;

  Rect get boardOuter => Rect.fromCenter(
    center: boardCenter,
    width: boardW + pad * 2,
    height: boardH + pad * 2,
  );

  Offset cellCenter(int i) {
    final x = i % width, y = i ~/ width;
    return Offset(
      boardCenter.dx - boardW / 2 + (x + 0.5) * cellSize,
      boardCenter.dy - boardH / 2 + (y + 0.5) * cellSize,
    );
  }

  Offset laneFront(int lane) => Offset(laneXs[lane], laneTop);

  /// 줄의 k 번째(0 = 맨 앞) 물방울 중심
  Offset laneDrop(int lane, int k) =>
      Offset(laneXs[lane], laneTop + _dropY(k, frontR, nextR));
}

/// 줄 상자 안쪽 위아래 여백 (game_painter 의 줄 상자와 같은 값)
const double _laneBoxPad = 30;

/// 보드 아래 ↔ 슬롯 줄 (2026-11-23: 40 → 24)
const double _slotGap = 24;

/// 슬롯 줄 ↔ 대기열 상자. 안내 문구(높이 70)가 이 가운데에 뜬다 (2026-11-23: 96 → 72)
const double _msgGap = 72;

/// 보드 테두리 두께 = 칸 크기 × 이 값 (2026-11-23: 0.35 → 0.2)
const double _boardPad = 0.2;

/// 보드 모서리 둥글기: 테두리가 얇아져도 모서리 칸이 잘리지 않게 테두리에 맞춘다 (최대 36)
double boardRadius(double pad) => math.min(36, pad * 1.6 + 8);

/// 맨 앞 물방울 중심에서 k 번째 물방울 중심까지 세로 거리
double _dropY(int k, double frontR, double nextR) =>
    k == 0 ? 0 : frontR + 40 + (k - 0.5) * nextR * 2.3;
