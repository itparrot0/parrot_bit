// 중간 해상도 그림 a: 먹을것 · 식물 (art_mid.dart 참고)
import 'dart:math' as math;

import 'art_gen.dart';
import 'art_source.dart';

bool _in(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
}

/// from 색 칸 중 타원 밖에 있는 칸을 to 로 — 한쪽 가장자리의 초승달 그림자
void _rim(
  Grid g,
  String from,
  String to,
  double cx,
  double cy,
  double rx,
  double ry,
) => g.recolor(from, to, (x, y) => !_in(x + 0.5, y + 0.5, cx, cy, rx, ry));

/// from 색 칸 중 타원 안에 있는 칸을 to 로 — 밝은 면
void _patch(
  Grid g,
  String from,
  String to,
  double cx,
  double cy,
  double rx,
  double ry,
) => g.recolor(from, to, (x, y) => _in(x + 0.5, y + 0.5, cx, cy, rx, ry));

/// 굵은 선 (양 끝이 둥근 캡슐). r 은 반지름
void _seg(
  Grid g,
  double x0,
  double y0,
  double x1,
  double y1,
  double r,
  String ch,
) => g.each((x, y) {
  final dx = x1 - x0, dy = y1 - y0;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0
      ? 0.0
      : (((x - x0) * dx + (y - y0) * dy) / len2).clamp(0.0, 1.0);
  final px = x - x0 - t * dx, py = y - y0 - t * dy;
  return px * px + py * py <= r * r;
}, ch);

/// 이미 칠한 칸 중 조건에 맞는 칸을 ch 로
void _over(Grid g, String ch, bool Function(int x, int y) where) {
  for (var y = 0; y < g.h; y++) {
    for (var x = 0; x < g.w; x++) {
      if (g.at(x, y) != '.' && where(x, y)) g.set(x, y, ch);
    }
  }
}

/// 병아리 22×22 — 그리는 방식의 본보기 (몸통 → 밝은 배 → 날개 → 얼굴 → 발)
ArtSource _chick() {
  final g = Grid(22, 22);
  g.ell(11, 14, 8.2, 6.8, 'y'); // 몸
  g.ell(11, 7.2, 5.6, 5.2, 'y'); // 머리
  g.ell(11, 15.5, 5.0, 3.6, 'l'); // 밝은 배
  g.ell(4.6, 14.2, 2.4, 3.4, 'o'); // 날개
  g.ell(17.4, 14.2, 2.4, 3.4, 'o');
  g.ell(8.6, 6.6, 0.9, 1.1, 'k'); // 눈
  g.ell(13.4, 6.6, 0.9, 1.1, 'k');
  g.each(
    (x, y) => (x - 11).abs() <= (10.2 - y) * 1.2 && y >= 8.2 && y <= 10.2,
    'r',
  ); // 부리
  g.ell(7.2, 9.0, 1.1, 0.7, 'p'); // 볼
  g.ell(14.8, 9.0, 1.1, 0.7, 'p');
  g.rect(8, 20, 9, 21, 'r'); // 발
  g.rect(12, 20, 13, 21, 'r');
  g.each((x, y) => (x - 11).abs() < 1.2 && y >= 1.0 && y <= 2.4, 'o'); // 머리털
  return makeArt('m_chick', '병아리', 'Chick', {
    'y': '#F5D90A',
    'l': '#FFF4B8',
    'o': '#F59E0B',
    'k': '#3B2F2F',
    'r': '#EF6C3A',
    'p': '#F9A8C0',
  }, g);
}

/// 바나나 두 개 22×22 — 꼭지에서 갈라지는 호 모양 띠 (가운데가 굵고 끝이 가늘다)
ArtSource _banana() {
  final g = Grid(22, 22);
  // 호 중심선에서 잰 거리(굵기의 절반 = 1)가 lo~hi 인 칸을 칠한다
  void band(
    double cx,
    double cy,
    double a0,
    double a1,
    String ch, [
    double lo = -1,
    double hi = 1,
  ]) => g.each((x, y) {
    final dx = x - cx, dy = y - cy;
    final a = math.atan2(dy, dx) * 180 / math.pi;
    if (a < a0 || a > a1) return false;
    final t = 2 * (a - a0) / (a1 - a0) - 1;
    final half = 3.5 * (1 - 0.45 * t * t);
    final d = (math.sqrt(dx * dx + dy * dy) - 16) / half;
    return d >= lo && d <= hi;
  }, ch);
  band(4.13, -1.94, 24, 100, 'y'); // 뒤 바나나
  band(4.13, -1.94, 24, 100, 'l', -0.7, -0.2);
  band(3, 3.5, 2, 92, 'o', -1.3, 1); // 앞 바나나
  band(3, 3.5, 2, 92, 'y', -1, 0.4);
  band(3, 3.5, 2, 92, 'l', -0.7, -0.2);
  _over(g, 'k', (x, y) => x <= (y >= 15 ? 3 : 2)); // 끝
  _seg(g, 18.6, 4.2, 20.4, 1.2, 1.3, 'b'); // 꼭지
  return makeArt('m_banana', '바나나', 'Banana', {
    'y': '#FCD535',
    'l': '#FFF2A8',
    'o': '#E5A50A',
    'b': '#8A5A2B',
    'k': '#4A3524',
  }, g);
}

/// 버섯 22×22
ArtSource _mushroom() {
  final g = Grid(22, 22);
  g.ell(11, 16.5, 5.3, 5.4, 'c'); // 기둥
  _rim(g, 'c', 's', 9.8, 16, 5.0, 6.0);
  g.each(
    (x, y) =>
        (y <= 10 && _in(x, y, 11, 10, 10.7, 9.5)) ||
        _in(x, y, 11, 10, 10.7, 3.0),
    'r',
  ); // 갓
  g.recolor('r', 'd', (x, y) => y >= 11);
  g.ell(6.8, 5.6, 2.2, 1.9, 'w'); // 점
  g.ell(14.6, 4.2, 1.7, 1.4, 'w');
  g.ell(17.2, 8.4, 1.6, 1.3, 'w');
  g.ell(11.4, 8.6, 1.5, 1.2, 'w');
  g.ell(3.4, 9.2, 1.2, 1.1, 'w');
  g.ell(9, 16.2, 0.8, 1.0, 'k'); // 눈
  g.ell(13, 16.2, 0.8, 1.0, 'k');
  return makeArt('m_mushroom', '버섯', 'Mushroom', {
    'r': '#E5484D',
    'd': '#B4232A',
    'w': '#FFFFFF',
    'c': '#FBEBCB',
    's': '#E3C79A',
    'k': '#3B2F2F',
  }, g);
}

/// 레몬 22×21
ArtSource _lemon() {
  final g = Grid(22, 21);
  g.ell(14.4, 3.2, 3.7, 2.1, 'g'); // 잎
  g.recolor('g', 'n', (x, y) => y >= 3);
  g.ell(11, 12.6, 9.2, 7.8, 'y');
  g.ell(1.7, 12.6, 1.6, 2.0, 'y'); // 양 끝 꼭지
  g.ell(20.3, 12.6, 1.6, 2.0, 'y');
  _rim(g, 'y', 'o', 10.2, 11.6, 9.6, 7.9);
  _patch(g, 'y', 'l', 7, 9.6, 3.2, 2.0);
  return makeArt('m_lemon', '레몬', 'Lemon', {
    'y': '#FDE047',
    'l': '#FFF9C4',
    'o': '#E6B400',
    'g': '#6CC24A',
    'n': '#3E8E41',
  }, g);
}

/// 딸기 22×23
ArtSource _strawberry() {
  final g = Grid(22, 23);
  g.each((x, y) {
    if (y < 10) return _in(x, y, 11, 10, 10.5, 6.2);
    final t = (y - 10) / 12.8;
    return (x - 11).abs() <= 10.5 * (1 - t * t);
  }, 'r');
  _rim(g, 'r', 'd', 9.6, 11.3, 9.9, 10.9);
  _patch(g, 'r', 'h', 6, 9.8, 2.0, 2.8);
  for (final (x, y) in [
    (10, 11), (15, 11), (4, 13), (8, 15), //
    (13, 15), (17, 15), (10, 19), (6, 18), (14, 19),
  ]) {
    g.set(x, y, 's'); // 씨
  }
  g.ell(11, 4.6, 6.8, 2.0, 'g'); // 꼭지 잎
  g.poly([(4.4, 4.4), (8.2, 4.6), (5.6, 8.6)], 'g');
  g.poly([(9, 5), (13, 5), (11, 9.6)], 'g');
  g.poly([(13.8, 4.6), (17.6, 4.4), (16.4, 8.6)], 'g');
  g.rect(10, 1, 11, 3, 'n');
  return makeArt('m_strawberry', '딸기', 'Strawberry', {
    'r': '#EF4444',
    'h': '#FCA5A5',
    'd': '#B91C1C',
    'g': '#4CAF50',
    'n': '#2E7D32',
    's': '#FDE68A',
  }, g);
}

/// 사과 22×22
ArtSource _apple() {
  final g = Grid(22, 22);
  g.ell(7.6, 13.4, 7.2, 8.2, 'r');
  g.ell(14.4, 13.4, 7.2, 8.2, 'r');
  _rim(g, 'r', 'd', 9.8, 12.2, 9.9, 9.2);
  _patch(g, 'r', 'h', 5.2, 10.6, 1.7, 2.8);
  _seg(g, 11, 7.2, 11.6, 2.4, 0.8, 'b'); // 꼭지
  g.ell(15.4, 3.6, 3.2, 1.9, 'g'); // 잎
  return makeArt('m_apple', '사과', 'Apple', {
    'r': '#E5484D',
    'h': '#FFB3B3',
    'd': '#A61E2A',
    'b': '#7A4A21',
    'g': '#5DBB46',
  }, g);
}

/// 복숭아 22×22
ArtSource _peach() {
  final g = Grid(22, 22);
  g.ell(7.5, 4.2, 3.8, 2.0, 'g'); // 잎
  g.ell(14.5, 3.6, 3.8, 2.0, 'n');
  g.ell(7.8, 13.2, 7.4, 8.2, 'p');
  g.ell(14.2, 13.2, 7.4, 8.2, 'p');
  _rim(g, 'p', 'd', 9.8, 12.2, 9.9, 9.2);
  _patch(g, 'p', 'l', 5.8, 10.8, 2.8, 3.4);
  g.each((x, y) {
    final r = math.sqrt((x - 19.5) * (x - 19.5) + (y - 10) * (y - 10));
    return y >= 5.5 && y <= 15.5 && x < 12.6 && (r - 9).abs() <= 0.6;
  }, 'd'); // 골
  return makeArt('m_peach', '복숭아', 'Peach', {
    'p': '#FFA98F',
    'l': '#FFD9B8',
    'd': '#F0637A',
    'g': '#5DBB46',
    'n': '#3E8E41',
  }, g);
}

/// 파인애플 20×24
ArtSource _pineapple() {
  final g = Grid(20, 24);
  g.poly([(2.6, 1.6), (7.5, 5), (9.5, 10), (5, 10), (4.2, 6)], 'n'); // 잎
  g.poly([(17.4, 1.6), (12.5, 5), (10.5, 10), (15, 10), (15.8, 6)], 'n');
  g.poly([(10, 0), (12.7, 5), (12.8, 10), (7.2, 10), (7.3, 5)], 'g');
  g.ell(10, 16, 8.7, 7.8, 'y');
  _patch(g, 'y', 'l', 6.4, 13.4, 3.0, 3.4);
  g.recolor('y', 'o', (x, y) => (x + y) % 4 == 0 || (x - y) % 4 == 0);
  g.recolor('l', 'o', (x, y) => (x + y) % 4 == 0 || (x - y) % 4 == 0); // 마름모 무늬
  return makeArt('m_pineapple', '파인애플', 'Pineapple', {
    'y': '#F9C22E',
    'l': '#FFE58A',
    'o': '#C9821A',
    'g': '#4CAF50',
    'n': '#2E7D32',
  }, g);
}

/// 체리 22×22
ArtSource _cherry() {
  final g = Grid(22, 22);
  _seg(g, 6, 11.5, 12.4, 2.6, 0.75, 'b'); // 줄기
  _seg(g, 16.2, 10.5, 12.4, 2.6, 0.75, 'b');
  g.ell(16.6, 3.6, 3.9, 2.2, 'g'); // 잎
  void ball(double cx, double cy) {
    g.ell(cx, cy, 5.5, 5.5, 'd');
    g.ell(cx - 0.7, cy - 0.7, 4.7, 4.7, 'r');
    g.ell(cx - 2.2, cy - 2.2, 1.3, 1.5, 'h');
  }

  ball(5.9, 16.2);
  ball(16.3, 15.1);
  return makeArt('m_cherry', '체리', 'Cherries', {
    'r': '#E11D48',
    'd': '#9F1239',
    'h': '#FDA4AF',
    'b': '#7A4A21',
    'g': '#5DBB46',
  }, g);
}

/// 수박 조각 22×23
ArtSource _watermelon() {
  final g = Grid(22, 23);
  const k = 0.5774; // tan 30°
  for (final (ch, rad) in [('g', 21.6), ('l', 20.0), ('r', 18.8)]) {
    g.each((x, y) {
      final dx = x - 11, dy = y - 0.5;
      return dy >= 1.5 &&
          dx.abs() <= dy * k &&
          math.sqrt(dx * dx + dy * dy) <= rad;
    }, ch);
  }
  g.recolor('r', 'h', (x, y) => x - 10.5 < -(y * k - 1.8));
  g.recolor('r', 'd', (x, y) => x - 10.5 > y * k - 1.4);
  for (final (x, y) in [
    (10, 6), (8, 10), (13, 10), //
    (6, 14), (11, 14), (15, 14),
  ]) {
    g.rect(x, y, x, y + 1, 'k'); // 씨
  }
  return makeArt('m_watermelon', '수박', 'Watermelon', {
    'r': '#F0475B',
    'h': '#FF8A98',
    'd': '#C92A45',
    'g': '#2E9E4F',
    'l': '#D9F2B4',
    'k': '#2B2B2B',
  }, g);
}

/// 포도 20×24
ArtSource _grapes() {
  final g = Grid(20, 24);
  _seg(g, 10, 7, 10, 1.2, 0.8, 'b'); // 꼭지
  g.ell(14.2, 3.6, 3.9, 2.4, 'g'); // 잎
  void grape(double cx, double cy) {
    g.ell(cx, cy, 3.0, 3.0, 'd');
    g.ell(cx - 0.5, cy - 0.5, 2.3, 2.3, 'p');
    g.set((cx - 1.4).floor(), (cy - 1.4).floor(), 'h');
  }

  for (final x in [3.0, 7.67, 12.33, 17.0]) {
    grape(x, 9.0);
  }
  for (final x in [5.33, 10.0, 14.67]) {
    grape(x, 13.0);
  }
  grape(7.67, 17.0);
  grape(12.33, 17.0);
  grape(10, 21.0);
  return makeArt('m_grapes', '포도', 'Grapes', {
    'p': '#8B5CF6',
    'd': '#5B21B6',
    'h': '#DDD6FE',
    'b': '#7A4A21',
    'g': '#5DBB46',
  }, g);
}

/// 당근 20×24
ArtSource _carrot() {
  final g = Grid(20, 24);
  _seg(g, 8, 6.5, 3.6, 2.4, 1.8, 'n'); // 잎
  _seg(g, 12, 6.5, 16.4, 2.4, 1.8, 'n');
  _seg(g, 10, 6, 10, 1.9, 1.9, 'g');
  g.each((x, y) {
    if (y < 7.5) return _in(x, y, 10, 7.5, 7.6, 2.2);
    return (x - 10).abs() <= 7.6 * math.pow(1 - (y - 7.5) / 16.7, 0.6);
  }, 'o');
  _rim(g, 'o', 'd', 8.2, 10, 7.8, 13.2);
  _patch(g, 'o', 'l', 5.6, 11, 1.2, 3.4);
  g.rect(11, 10, 14, 10, 'd'); // 주름
  g.rect(5, 15, 7, 15, 'd');
  g.rect(10, 18, 12, 18, 'd');
  return makeArt('m_carrot', '당근', 'Carrot', {
    'o': '#FB923C',
    'l': '#FED7AA',
    'd': '#D9601A',
    'g': '#5DBB46',
    'n': '#3E8E41',
  }, g);
}

/// 컵케이크 22×22
ArtSource _cupcake() {
  final g = Grid(22, 22);
  g.poly([(3.4, 12), (18.6, 12), (16.5, 22), (5.5, 22)], 'a'); // 컵
  g.recolor('a', 'b', (x, y) => (x - 10) % 4 < 2);
  void tier(double cy, double rx, double ry) {
    g.ell(11, cy, rx, ry, 'q');
    g.ell(11, cy - 0.9, rx - 0.6, ry - 0.7, 'p');
  }

  tier(11.4, 10.3, 3.4); // 크림 3단
  tier(7.7, 7.7, 3.2);
  tier(4.5, 4.9, 2.6);
  g.ell(6.2, 10.0, 1.8, 0.8, 'w');
  g.ell(7.6, 6.2, 1.4, 0.7, 'w');
  g.ell(11, 1.7, 1.9, 1.6, 'r'); // 체리
  return makeArt('m_cupcake', '컵케이크', 'Cupcake', {
    'p': '#F9A8D4',
    'q': '#EC6FAE',
    'w': '#FFF1F7',
    'a': '#7DD3FC',
    'b': '#38A3D9',
    'r': '#E11D48',
  }, g);
}

/// 도넛 22×22
ArtSource _donut() {
  final g = Grid(22, 22);
  g.ell(11, 11, 10.7, 10.7, 'b');
  _rim(g, 'b', 'o', 10.3, 10.3, 10.3, 10.3);
  g.each((x, y) {
    final dx = x - 11, dy = y - 11;
    return math.sqrt(dx * dx + dy * dy) <=
        8.3 + 0.9 * math.cos(7 * math.atan2(dy, dx) + 0.5);
  }, 'p'); // 아이싱
  g.recolor('p', 'l', (x, y) {
    final dx = x + 0.5 - 11, dy = y + 0.5 - 11;
    final r = math.sqrt(dx * dx + dy * dy);
    return r >= 5.6 && r <= 7.0 && dx < -1 && dy < -1;
  });
  g.ell(11, 11, 3.9, 3.9, 'o');
  g.ell(11, 11, 2.9, 2.9, '.');
  g.rect(13, 4, 13, 5, 'w'); // 스프링클
  g.rect(16, 9, 17, 9, 'y');
  g.rect(15, 15, 16, 15, 'w');
  g.rect(10, 16, 10, 17, 'y');
  g.rect(5, 14, 6, 14, 'w');
  g.rect(4, 10, 4, 11, 'y');
  g.rect(9, 4, 10, 4, 'y');
  return makeArt('m_donut', '도넛', 'Donut', {
    'b': '#E8B26A',
    'o': '#C4863C',
    'p': '#F78FB3',
    'l': '#FFD0E0',
    'w': '#FFFFFF',
    'y': '#FDE047',
  }, g);
}

/// 아이스크림 20×24
ArtSource _iceCream() {
  final g = Grid(20, 24);
  g.poly([(3.0, 11), (17.0, 11), (10, 24.4)], 't'); // 콘
  g.recolor('t', 'u', (x, y) => (x + y) % 4 == 0 || (x - y) % 4 == 1);
  g.ell(10, 6.4, 8.9, 6.0, 'p');
  g.ell(4.6, 11.8, 2.3, 1.6, 'p'); // 흘러내린 자락
  g.ell(10, 12.4, 2.5, 1.8, 'p');
  g.ell(15.4, 11.8, 2.3, 1.6, 'p');
  _rim(g, 'p', 'd', 8.9, 5.5, 8.9, 6.6);
  _patch(g, 'p', 'l', 6, 3.8, 2.5, 1.5);
  return makeArt('m_ice_cream', '아이스크림', 'Ice Cream', {
    'p': '#F9A8D4',
    'l': '#FFE4F1',
    'd': '#E56BA8',
    't': '#F2C078',
    'u': '#C98A3C',
  }, g);
}

/// 쌍쌍 아이스바 20×24
ArtSource _popsicle() {
  final g = Grid(20, 24);
  g.rect(4, 17, 6, 23, 't'); // 막대
  g.rect(13, 17, 15, 23, 't');
  g.recolor('t', 'u', (x, y) => x == 6 || x == 15);
  for (final cx in [5.5, 14.5]) {
    g.each(
      (x, y) =>
          ((x - cx).abs() <= 4.5 && y >= 5 && y <= 16.5) ||
          _in(x, y, cx, 5, 4.5, 4.7) ||
          _in(x, y, cx, 16, 4.5, 2.0),
      'p',
    );
  }
  g.recolor('p', 'd', (x, y) => (x == 9 || x == 10 || y >= 16) && y >= 4);
  g.ell(3.2, 8, 0.9, 4.0, 'l');
  g.ell(12.2, 8, 0.9, 4.0, 'l');
  return makeArt('m_popsicle', '아이스바', 'Popsicle', {
    'p': '#5EC8F2',
    'l': '#D6F3FF',
    'd': '#2E9BD0',
    't': '#F2D3A0',
    'u': '#CFA466',
  }, g);
}

/// 타코 24×20
ArtSource _taco() {
  final g = Grid(24, 20);
  for (var deg = 22.0; deg <= 158; deg += 17) {
    final a = deg * math.pi / 180;
    g.ell(11.5 + 10.2 * math.cos(a), 19.5 - 16.0 * math.sin(a), 2.1, 2.1, 'g');
  } // 상추
  g.ell(11.8, 19.5, 10.6, 15.6, 'm'); // 고기
  for (final deg in [48.0, 88.0, 128.0]) {
    final a = deg * math.pi / 180;
    g.ell(11.8 + 9.6 * math.cos(a), 19.5 - 15.0 * math.sin(a), 1.5, 1.5, 'r');
  } // 토마토
  g.ell(12.5, 19.5, 11.2, 14.4, 's'); // 앞 껍질
  _rim(g, 's', 'o', 11.3, 19.5, 10.6, 13.4);
  _patch(g, 's', 'l', 8, 10.5, 3.2, 1.6);
  return makeArt('m_taco', '타코', 'Taco', {
    's': '#F6C453',
    'l': '#FFE9A8',
    'o': '#D99A1E',
    'g': '#6CC24A',
    'm': '#8A4B2A',
    'r': '#E5484D',
  }, g);
}

/// 만두 24×20
ArtSource _dumpling() {
  final g = Grid(24, 20);
  for (var deg = 38.0; deg <= 142; deg += 13) {
    final a = deg * math.pi / 180;
    g.ell(12 + 9.2 * math.cos(a), 19 - 16.3 * math.sin(a), 2.0, 2.0, 'c');
  } // 주름
  g.each(
    (x, y) =>
        (y <= 16 && _in(x, y, 12, 19, 11.7, 14.6)) ||
        _in(x, y, 12, 15.6, 11.5, 4.3),
    'c',
  );
  g.each((x, y) {
    final dx = (x - 12) / 9.8, dy = (y - 19) / 13.4;
    final n = dx * dx + dy * dy;
    return n >= 0.86 && n <= 1.0 && y < 12;
  }, 's'); // 주름 아래 접힌 선
  for (var deg = 44.5; deg <= 136; deg += 13) {
    final a = deg * math.pi / 180;
    final c = math.cos(a), s = math.sin(a);
    _seg(g, 12 + 8.4 * c, 19 - 14.9 * s, 12 + 10 * c, 19 - 17.6 * s, 0.5, 's');
  } // 주름 사이 골
  g.recolor(
    'c',
    's',
    (x, y) => y >= 11 && !_in(x + 0.5, y + 0.5, 11.4, 12, 11.4, 7.4),
  );
  _patch(g, 'c', 'w', 7, 11.6, 2.2, 1.0);
  g.ell(8.6, 13.6, 0.9, 1.1, 'k'); // 눈
  g.ell(15.4, 13.6, 0.9, 1.1, 'k');
  g.rect(11, 15, 12, 15, 'k');
  g.ell(6.2, 15.6, 1.2, 0.7, 'p'); // 볼
  g.ell(17.8, 15.6, 1.2, 0.7, 'p');
  return makeArt('m_dumpling', '만두', 'Dumpling', {
    'c': '#FBEBCB',
    'w': '#FFFFFF',
    's': '#DDBE8C',
    'k': '#3B2F2F',
    'p': '#F9A8C0',
  }, g);
}

/// 호박 24×21
ArtSource _pumpkin() {
  final g = Grid(24, 21);
  g.poly([
    (10.8, 6), (10.4, 2.6), (12, 0.8), //
    (14.4, 1.4), (13.4, 3.2), (13.4, 6),
  ], 'g');
  g.ell(6.6, 12.6, 6.3, 7.4, 'o');
  g.ell(17.4, 12.6, 6.3, 7.4, 'o');
  g.ell(12, 12.6, 6.0, 8.0, 'd');
  g.ell(12, 12.6, 4.9, 8.0, 'o');
  _rim(g, 'o', 'd', 11, 11.4, 11.6, 8.6);
  _patch(g, 'o', 'l', 4.8, 9.6, 1.7, 2.6);
  _patch(g, 'o', 'l', 11, 8.6, 1.2, 2.2);
  return makeArt('m_pumpkin', '호박', 'Pumpkin', {
    'o': '#FB923C',
    'l': '#FFD29A',
    'd': '#D05F12',
    'g': '#4B8B3B',
  }, g);
}

/// 도토리 20×24
ArtSource _acorn() {
  final g = Grid(20, 24);
  g.each((x, y) => y >= 10 && _in(x, y, 10, 11.5, 8.3, 11.2), 'n'); // 열매
  g.poly([(8.4, 21.6), (11.6, 21.6), (10, 24.2)], 'n');
  _rim(g, 'n', 's', 8.6, 13, 7.8, 10.4);
  _patch(g, 'n', 'l', 5.6, 15.6, 1.4, 2.8);
  g.each(
    (x, y) =>
        (y <= 10.5 && _in(x, y, 10, 10.5, 9.7, 8.2)) ||
        _in(x, y, 10, 10.5, 9.7, 2.3),
    'c',
  ); // 모자
  g.recolor('c', 'k', (x, y) => (x + y) % 4 == 0 || (x - y) % 4 == 1);
  _seg(g, 10, 3, 10.9, 0.9, 0.9, 'k');
  return makeArt('m_acorn', '도토리', 'Acorn', {
    'n': '#D9A05B',
    'l': '#F3D3A2',
    's': '#B5763A',
    'c': '#8A5A2B',
    'k': '#5C3A1A',
  }, g);
}

/// 화분 선인장 22×24
ArtSource _cactus() {
  final g = Grid(22, 24);
  _seg(g, 3.4, 7, 3.4, 11.6, 2.0, 'g'); // 왼팔
  _seg(g, 3.4, 11.6, 8, 11.6, 2.0, 'g');
  _seg(g, 18.6, 4.8, 18.6, 9.2, 2.0, 'g'); // 오른팔
  _seg(g, 18.6, 9.2, 14, 9.2, 2.0, 'g');
  _seg(g, 11, 5.6, 11, 17, 3.9, 'g'); // 몸
  g.recolor('g', 'd', (x, y) => g.at(x + 1, y) == '.' || x == 13);
  g.rect(9, 5, 9, 14, 'l');
  g.rect(2, 7, 2, 10, 'l');
  g.rect(17, 5, 17, 7, 'l');
  g.ell(11, 1.5, 1.7, 1.3, 'p'); // 꽃
  g.rect(4, 16, 17, 18, 't'); // 화분
  g.poly([(5, 19), (17, 19), (15.6, 24), (6.4, 24)], 't');
  g.recolor('t', 'u', (x, y) => y == 19 || (y > 19 && x >= 14));
  return makeArt('m_cactus', '선인장', 'Cactus', {
    'g': '#4CAF50',
    'l': '#A5E3A0',
    'd': '#2E7D32',
    'p': '#F472B6',
    't': '#E07B4C',
    'u': '#B5562C',
  }, g);
}

/// 꽃 화분 20×24
ArtSource _flowerpot() {
  final g = Grid(20, 24);
  g.rect(9, 10, 10, 16, 'g'); // 줄기
  g.ell(5.8, 14.0, 3.4, 1.6, 'g'); // 잎
  g.ell(14.2, 14.0, 3.4, 1.6, 'g');
  for (var i = 0; i < 5; i++) {
    final a = (-90 + 72 * i) * math.pi / 180;
    g.ell(10 + 3.6 * math.cos(a), 6.5 + 3.6 * math.sin(a), 2.7, 2.7, 'p');
  } // 꽃잎
  g.ell(10, 6.5, 3.3, 3.3, 'q');
  g.ell(10, 6.5, 2.3, 2.3, 'y');
  g.rect(2, 16, 17, 18, 't'); // 화분
  g.poly([(3.4, 19), (16.6, 19), (15, 24), (5, 24)], 't');
  g.recolor('t', 'u', (x, y) => y == 19 || (y > 19 && x >= 13));
  return makeArt('m_flowerpot', '꽃 화분', 'Flowerpot', {
    'p': '#F9A8D4',
    'q': '#EC6FAE',
    'y': '#FDE047',
    'g': '#4CAF50',
    't': '#E07B4C',
    'u': '#B5562C',
  }, g);
}

/// 장미 22×24
ArtSource _rose() {
  final g = Grid(22, 24);
  g.rect(10, 15, 11, 23, 'n'); // 줄기
  g.ell(6.2, 19.4, 3.9, 1.9, 'g'); // 잎
  g.ell(15.8, 20.8, 3.9, 1.9, 'g');
  g.poly([(6.5, 14), (15.5, 14), (11, 18)], 'g'); // 꽃받침
  g.ell(11, 8, 9.5, 7.6, 'd'); // 겹겹의 꽃잎
  g.ell(10.5, 7.3, 8.7, 6.6, 'r');
  g.ell(11.6, 8.0, 6.3, 5.0, 'd');
  g.ell(11, 7.4, 5.6, 4.2, 'r');
  g.ell(11.4, 7.6, 3.3, 2.6, 'd');
  g.ell(11, 7.2, 2.5, 1.8, 'r');
  _patch(g, 'r', 'h', 4.6, 5.4, 2.0, 2.2);
  return makeArt('m_rose', '장미', 'Rose', {
    'r': '#EF4444',
    'd': '#B01E2E',
    'h': '#FCA5A5',
    'g': '#4CAF50',
    'n': '#2E7D32',
  }, g);
}

/// 튤립 20×24
ArtSource _tulip() {
  final g = Grid(20, 24);
  g.poly([(10, 23.6), (5, 19.5), (1.6, 11.5), (6.8, 15), (10, 20)], 'n'); // 잎
  g.poly([(10, 23.6), (15, 19.5), (18.4, 11.5), (13.2, 15), (10, 20)], 'g');
  g.rect(9, 13, 10, 23, 'g'); // 줄기
  g.each((x, y) => y >= 5 && _in(x, y, 10, 8.6, 8.3, 6.6), 'd'); // 꽃
  g.poly([(1.7, 9), (2.6, 0.8), (8.6, 7)], 'd'); // 옆 꽃잎 끝
  g.poly([(18.3, 9), (17.4, 0.8), (11.4, 7)], 'd');
  g.ell(10, 9, 4.7, 6.4, 'p'); // 가운데 꽃잎
  g.poly([(5.6, 7.5), (10, 0.2), (14.4, 7.5)], 'p');
  g.ell(8.6, 8, 1.1, 3.0, 'h');
  return makeArt('m_tulip', '튤립', 'Tulip', {
    'p': '#F8719D',
    'd': '#D6336C',
    'h': '#FFC2D4',
    'g': '#5DBB46',
    'n': '#3E8E41',
  }, g);
}

/// 해바라기 22×24
ArtSource _sunflower() {
  final g = Grid(22, 24);
  g.rect(10, 17, 11, 23, 'g'); // 줄기
  g.ell(6.4, 20.6, 3.7, 1.8, 'g'); // 잎
  g.ell(15.6, 20.6, 3.7, 1.8, 'n');
  void petals(double rot, double len, String ch) => g.each((x, y) {
    final dx = x - 11, dy = y - 9.8;
    final c = math.cos(6 * (math.atan2(dy, dx) + rot)).abs();
    return math.sqrt(dx * dx + dy * dy) <= 5 + len * math.pow(c, 1.6);
  }, ch);
  petals(math.pi / 12, 2.8, 'o'); // 뒤 꽃잎
  petals(0, 4.7, 'y'); // 앞 꽃잎 12장
  g.ell(11, 9.8, 4.8, 4.8, 'b');
  g.ell(10.4, 9.2, 3.3, 3.3, 'c');
  return makeArt('m_sunflower', '해바라기', 'Sunflower', {
    'y': '#FDD835',
    'o': '#F59E0B',
    'b': '#6B4423',
    'c': '#9A6B3A',
    'g': '#5DBB46',
    'n': '#3E8E41',
  }, g);
}

/// 크리스마스트리 22×24
ArtSource _christmasTree() {
  final g = Grid(22, 24);
  g.rect(9, 21, 12, 23, 'b'); // 기둥
  void tier(double top, double bottom, double half) {
    g.poly([(11, top), (11 + half, bottom), (11 - half, bottom)], 'd');
    g.poly([
      (11, top - 1.6),
      (11 + half, bottom - 1.6),
      (11 - half, bottom - 1.6),
    ], 'g');
  }

  tier(9.5, 21, 10.7);
  tier(5, 15, 8.2);
  tier(1.5, 9, 5.6);
  g.each((x, y) => (x - 11).abs() + (y - 2.2).abs() <= 2.3, 'y'); // 별
  g.rect(10, 6, 11, 7, 'r'); // 장식
  g.rect(7, 11, 8, 12, 'u');
  g.rect(13, 10, 14, 11, 'y');
  g.rect(5, 17, 6, 18, 'r');
  g.rect(10, 16, 11, 17, 'y');
  g.rect(15, 17, 16, 18, 'u');
  return makeArt('m_christmas_tree', '크리스마스트리', 'Christmas Tree', {
    'g': '#2E9E4F',
    'd': '#1B6B35',
    'b': '#7A4A21',
    'y': '#FDE047',
    'r': '#EF4444',
    'u': '#60A5FA',
  }, g);
}

/// 네잎클로버 22×23
ArtSource _clover() {
  final g = Grid(22, 23);
  const cx = 11.0, cy = 10.2;
  _seg(g, 11, 17, 12.6, 22.4, 0.85, 'd'); // 줄기
  for (final deg in [45.0, 135.0, 225.0, 315.0]) {
    final a = deg * math.pi / 180;
    final ux = math.cos(a), uy = math.sin(a);
    final ax = cx + ux * 6.2, ay = cy + uy * 6.2;
    g.ell(ax - uy * 3.2, ay + ux * 3.2, 3.3, 3.3, 'g');
    g.ell(ax + uy * 3.2, ay - ux * 3.2, 3.3, 3.3, 'g');
    g.poly([
      (cx, cy),
      (ax - uy * 5.9, ay + ux * 5.9),
      (ax + uy * 5.9, ay - ux * 5.9),
    ], 'g');
  }
  for (final deg in [0.0, 90.0, 180.0, 270.0]) {
    final a = deg * math.pi / 180;
    _seg(g, cx, cy, cx + 4.6 * math.cos(a), cy + 4.6 * math.sin(a), 0.55, 'd');
  } // 잎 사이 골
  _patch(g, 'g', 'l', 6.2, 3.4, 1.8, 1.5);
  _patch(g, 'g', 'l', 17.6, 5.2, 1.5, 1.8);
  _patch(g, 'g', 'l', 4.2, 14.8, 1.5, 1.8);
  _patch(g, 'g', 'l', 15.6, 17.0, 1.8, 1.5);
  return makeArt('m_clover', '네잎클로버', 'Four-Leaf Clover', {
    'g': '#4CAF50',
    'l': '#A5E3A0',
    'd': '#2E7D32',
  }, g);
}

/// 배 20×24
ArtSource _pear() {
  final g = Grid(20, 24);
  g.ell(10, 16.2, 8.9, 7.6, 'y');
  g.ell(10, 8.6, 5.2, 5.4, 'y');
  g.poly([(4.9, 8.6), (15.1, 8.6), (18, 13.6), (2, 13.6)], 'y');
  _rim(g, 'y', 'd', 8.7, 14, 8.8, 11.4);
  _patch(g, 'y', 'l', 5.4, 15, 1.8, 3.0);
  _seg(g, 10, 4, 10.6, 0.9, 0.8, 'b'); // 꼭지
  g.ell(14.2, 2.6, 3.3, 1.7, 'g'); // 잎
  return makeArt('m_pear', '배', 'Pear', {
    'y': '#C5D94A',
    'l': '#EEF5A6',
    'd': '#8FA82A',
    'b': '#7A4A21',
    'g': '#4CAF50',
  }, g);
}

List<ArtSource> midArtsA() => [
  _chick(),
  _banana(),
  _mushroom(),
  _lemon(),
  _strawberry(),
  _apple(),
  _peach(),
  _pineapple(),
  _cherry(),
  _watermelon(),
  _grapes(),
  _carrot(),
  _cupcake(),
  _donut(),
  _iceCream(),
  _popsicle(),
  _taco(),
  _dumpling(),
  _pumpkin(),
  _acorn(),
  _cactus(),
  _flowerpot(),
  _rose(),
  _tulip(),
  _sunflower(),
  _christmasTree(),
  _clover(),
  _pear(),
];
