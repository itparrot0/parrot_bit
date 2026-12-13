// 테마 (2026-12-12): 배경 · 담는 그릇(화분/병/관) · 옮기는 것 7종 · 게임 오버 연출을 테마마다 다르게 그린다.
// 퍼즐 규칙은 그대로고 그림만 바뀐다. 테마는 뽑기(feature_puzzle_meta 의 테마 뽑기)로 조각을 모아 연다.
// 테마를 늘리려면: SortTheme 을 하나 더 만들고 [sortThemes] 에 넣는다 (id 는 저장에 남으니 바꾸지 않는다).
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import '../domain/sort.dart';
import 'candy.dart';
import 'garden.dart';
import 'sea.dart';

/// 게임 오버 연출 중 한 송이(한 개)의 모습
class EndPose {
  const EndPose({
    this.offset = Offset.zero,
    this.rot = 0,
    this.sx = 1,
    this.sy = 1,
    this.alpha = 1,
    this.fade = 0,
  });

  /// 제자리에서 옮겨 간 거리
  final Offset offset;
  final double rot;

  /// 가로·세로 크기 비율
  final double sx, sy;
  final double alpha;

  /// 테마마다 다른 "끝난" 정도 0~1 (화분: 시듦, 사탕: 녹음, 바다: 빛 잃음)
  final double fade;
}

/// 그릇 하나의 자리: 가운데 x, 바닥 y, 폭, 한 칸 높이
typedef PotBox = ({Offset base, double pw, double sh});

abstract class SortTheme {
  const SortTheme();
  SkinDef get def;
  String get id => def.id;

  /// 위 줄·아이템 이름 글자색
  Color get text => C.ink;
  Color get softText => C.inkSoft;

  /// 게임 오버 연출 길이
  int get endingMs;

  /// 그릇이 보통 그릇보다 위로 더 큰 높이 (화분 폭 배수 — 뚜껑 달린 그릇이 쓴다)
  double get potHeadroom => 0;

  /// 그릇 하나가 차지하는 가로 폭 (화분 폭 배수 — 받침까지 + 옆 그릇과의 틈)
  double get potSpan => 1.35;

  /// 화면 전체 배경
  void paintBackground(Canvas canvas, Size size);

  /// 그릇. [end] = 게임 오버 연출 진행 (0 = 평소),
  /// [doneT] = 다 찬 뒤 마무리 연출 진행 0~1 (뚜껑 닫기 등 — 다 찬 그릇에만 뜻이 있다)
  void paintPot(
    Canvas canvas,
    PotBox box, {
    required bool selected,
    required bool done,
    double end = 0,
    double doneT = 1,
  });

  /// 움직이는 그림의 시계 (ms). 판 화면이 매 프레임 맞춘다
  static double animMs = 0;

  /// 옮기는 것 한 개 (종류 0~6, [maxKinds]). [fade] = 끝난 정도 (게임 오버 연출),
  /// [seed] = 하나하나를 가르는 번호 (움직임이 서로 엇갈리게)
  void paintItem(Canvas canvas, int kind, Offset c, double r, {double fade = 0, int seed = 0});

  /// 게임 오버 연출 중 [pot] 화분의 아래에서 [k]번째의 모습. t = 연출 진행 0~1
  EndPose endPose(
    double t, {
    required int pot,
    required int k,
    required int pots,
    required PotBox box,
    required Size board,
  });

  /// 게임 오버 연출 때 판 위에 더 그리는 것
  void paintEndingOverlay(Canvas canvas, Size board, double t) {}

  /// 테마 카드(뽑기·상점)와 홈 그림: 배경 + 그릇 세 개
  void paintCard(Canvas canvas, Rect rect) {
    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rect.left, rect.top);
    paintBackground(canvas, rect.size);
    final hr = potHeadroom;
    final pw = math.min(rect.width / 4.6, rect.height / ((potCap * .82 + hr + .55) * 1.1));
    final sh = pw * .82;
    final above = (potCap * .82 + hr) * pw, below = pw * .5;
    const sample = [
      [0, 3, 0],
      [3, 3, 3, 3],
      [1, 2],
    ];
    for (var i = 0; i < 3; i++) {
      final base = Offset(
        rect.width / 2 + (i - 1) * pw * 1.45,
        rect.height / 2 + (above - below) / 2,
      );
      final box = (base: base, pw: pw, sh: sh);
      paintPot(canvas, box, selected: false, done: i == 1);
      for (var k = 0; k < sample[i].length; k++) {
        paintItem(canvas, sample[i][k], itemAt(box, k), sh * .44, seed: i * 4 + k);
      }
    }
    canvas.restore();
  }
}

/// 그릇 안 [k]번째 자리 (아래부터)
Offset itemAt(PotBox b, int k) =>
    Offset(b.base.dx, b.base.dy - (k + .5) * b.sh - 6);

/// 구간 [a, b] 안의 진행 0~1
double seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

/// [amount] 만큼 색을 빼고 [tint] 쪽으로 물들여 그린다 (게임 오버 연출에만 — saveLayer 를 쓴다)
void drawFaded(
  Canvas canvas,
  Rect bounds,
  double amount,
  Color tint,
  void Function() draw,
) {
  if (amount <= 0) {
    draw();
    return;
  }
  final a = amount.clamp(0.0, 1.0);
  // 회색으로 (밝기 유지) 섞은 뒤 tint 를 곱한다
  double l(double v, double g) => v * (1 - a) + g * a;
  final tr = tint.r, tg = tint.g, tb = tint.b;
  final m = <double>[
    l(1, .3 * tr), l(0, .59 * tr), l(0, .11 * tr), 0, 0,
    l(0, .3 * tg), l(1, .59 * tg), l(0, .11 * tg), 0, 0,
    l(0, .3 * tb), l(0, .59 * tb), l(1, .11 * tb), 0, 0,
    0, 0, 0, 1, 0,
  ];
  canvas.saveLayer(bounds, Paint()..colorFilter = ColorFilter.matrix(m));
  draw();
  canvas.restore();
}

/// 흔한 모양: 둥근 별 경로
Path starPath(Offset c, double r, {int points = 5, double inner = .45, double rot = -math.pi / 2}) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final rr = i.isEven ? r : r * inner;
    final a = rot + i * math.pi / points;
    final o = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

/// 첫 테마가 기본 (처음 시작하면 수족관)
const List<SortTheme> sortThemes = [SeaTheme(), GardenTheme(), CandyTheme()];

/// 그림 파일을 쓰는 테마의 그림을 미리 읽는다 (앱 시작 때 한 번). 못 읽으면 코드로 그린 그림을 쓴다
Future<void> loadThemeArt() => SeaTheme.art.load();

/// 뽑기·저장에 넘기는 테마 목록
final List<SkinDef> sortSkins = [for (final t in sortThemes) t.def];

SortTheme themeFor(SkinDef? s) =>
    sortThemes.firstWhere((t) => t.id == s?.id, orElse: () => sortThemes.first);

/// 테마 카드 그림 (GameInfo.skinArt)
void paintSortSkin(Canvas canvas, Rect rect, SkinDef skin) =>
    themeFor(skin).paintCard(canvas, rect);

/// 화면 전체 배경 위젯
class ThemeBackground extends StatelessWidget {
  const ThemeBackground(this.theme, {super.key});
  final SortTheme theme;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BgPainter(theme), size: Size.infinite);
}

class _BgPainter extends CustomPainter {
  _BgPainter(this.theme);
  final SortTheme theme;

  @override
  void paint(Canvas canvas, Size size) => theme.paintBackground(canvas, size);

  @override
  bool shouldRepaint(_BgPainter old) => old.theme != theme;
}
