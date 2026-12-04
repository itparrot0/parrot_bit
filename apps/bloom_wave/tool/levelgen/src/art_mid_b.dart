// 중간 해상도 그림 b: 동물 · 캐릭터 (art_mid.dart 참고)
import 'dart:math' as math;

import 'art_gen.dart';
import 'art_source.dart';

bool _in(double x, double y, double cx, double cy, double rx, double ry) =>
    math.pow((x - cx) / rx, 2) + math.pow((y - cy) / ry, 2) <= 1;

/// 기울어진 타원. deg 는 화면에서 시계 방향 (rx 축이 오른쪽 아래로 돈다)
void _rell(
  Grid g,
  double cx,
  double cy,
  double rx,
  double ry,
  double deg,
  String ch,
) {
  final a = deg * math.pi / 180, c = math.cos(a), s = math.sin(a);
  g.each((x, y) {
    final dx = x - cx, dy = y - cy;
    final u = dx * c + dy * s, v = -dx * s + dy * c;
    return u * u / (rx * rx) + v * v / (ry * ry) <= 1;
  }, ch);
}

/// 모서리가 둥근 사각형 (x0,y0)~(x1,y1), 반지름 r
void _rrect(
  Grid g,
  double x0,
  double y0,
  double x1,
  double y1,
  double r,
  String ch,
) => g.each((x, y) {
  if (x < x0 || x > x1 || y < y0 || y > y1) return false;
  final dx = math.max(0.0, math.max(x0 + r - x, x - (x1 - r)));
  final dy = math.max(0.0, math.max(y0 + r - y, y - (y1 - r)));
  return dx * dx + dy * dy <= r * r;
}, ch);

/// from 색 칸 중 타원 밖에 있는 칸을 to 로 (가장자리 그늘)
void _rim(
  Grid g,
  String from,
  String to,
  double cx,
  double cy,
  double rx,
  double ry,
) => g.recolor(from, to, (x, y) => !_in(x + 0.5, y + 0.5, cx, cy, rx, ry));

/// from 색 칸 중 타원 안에 있는 칸을 to 로 (무늬·배)
void _patch(
  Grid g,
  String from,
  String to,
  double cx,
  double cy,
  double rx,
  double ry,
) => g.recolor(from, to, (x, y) => _in(x + 0.5, y + 0.5, cx, cy, rx, ry));

void _all(Grid g, String from, String to) =>
    g.recolor(from, to, (x, y) => true);

/// 펭귄 22×22
ArtSource _penguin() {
  final g = Grid(22, 22);
  _rell(g, 3.2, 13.0, 1.8, 4.4, 20, 'd'); // 날개
  g.ell(11, 11.4, 8.2, 10.0, 'n'); // 몸
  g.ell(11, 14.0, 5.6, 6.8, 'w'); // 배
  g.ell(8.3, 7.4, 2.8, 2.9, 'w'); // 얼굴
  g.rect(8, 7, 8, 8, 'k'); // 눈
  g.each(
    (x, y) => (x - 11).abs() <= (10.6 - y) * 1.3 && y >= 8.6 && y <= 10.6,
    'o',
  ); // 부리
  g.ell(6.4, 9.6, 1.1, 0.7, 'p'); // 볼
  g.ell(7.4, 21.2, 2.4, 0.9, 'o'); // 발
  g.mirrorX();
  return makeArt('m_penguin', '펭귄', 'Penguin', {
    'n': '#33415C',
    'd': '#1F2A40',
    'w': '#F8FAFC',
    'o': '#F59E0B',
    'p': '#F9A8C0',
    'k': '#111827',
  }, g);
}

/// 고양이 얼굴 22×20
ArtSource _cat() {
  final g = Grid(22, 20);
  g.poly([(1.6, 10), (2.4, 0.8), (9.6, 5.6)], 'o'); // 귀
  g.poly([(3.4, 7.4), (3.8, 3.2), (7.4, 5.6)], 'p');
  g.ell(11, 12, 9.8, 7.4, 'o'); // 머리
  g.ell(11, 15.4, 4.4, 3.0, 'l'); // 주둥이
  g.rect(10, 5, 10, 7, 'd'); // 줄무늬
  g.rect(7, 5, 7, 6, 'd');
  g.rect(1, 11, 3, 11, 'd');
  g.rect(2, 13, 4, 13, 'd');
  g.rect(6, 10, 7, 11, 'k'); // 눈
  g.set(6, 10, 'w');
  g.rect(10, 13, 10, 13, 'p'); // 코
  g.set(9, 15, 'k'); // 입
  g.set(10, 16, 'k');
  g.mirrorX();
  return makeArt('m_cat', '고양이', 'Cat', {
    'o': '#F4A340',
    'l': '#FFE8C2',
    'd': '#C76B1E',
    'p': '#F78FA7',
    'k': '#3B2F2F',
    'w': '#FFFFFF',
  }, g);
}

/// 꿀벌 22×22
ArtSource _bee() {
  final g = Grid(22, 22);
  g.ell(4.4, 7.6, 3.9, 4.4, 'w'); // 날개
  g.ell(4.9, 8.6, 2.2, 2.6, 'b');
  g.ell(11, 13.5, 7.8, 7.4, 'y'); // 몸
  g.recolor('y', 'k', (x, y) => y == 15 || y == 16 || y == 19 || y == 20);
  g.rect(10, 21, 10, 21, 'k'); // 침
  g.rect(8, 10, 8, 11, 'k'); // 눈
  g.ell(6.4, 12.6, 1.1, 0.7, 'p'); // 볼
  g.set(10, 12, 'k'); // 입
  g.set(9, 5, 'k'); // 더듬이
  g.set(8, 4, 'k');
  g.set(8, 3, 'k');
  g.set(7, 2, 'k');
  g.rect(6, 1, 7, 1, 'k');
  g.mirrorX();
  return makeArt('m_bee', '꿀벌', 'Bee', {
    'y': '#FBCB1D',
    'k': '#3A2A1E',
    'w': '#EAF6FF',
    'b': '#BFE0F7',
    'p': '#F78FA7',
  }, g);
}

/// 무당벌레 21×21
ArtSource _ladybug() {
  final g = Grid(21, 21);
  g.ell(10.5, 12.6, 9.4, 8.0, 'r'); // 등
  _rim(g, 'r', 'd', 10.5, 11.4, 9.4, 8.0);
  g.ell(10.5, 4.4, 4.4, 2.9, 'k'); // 머리
  g.rect(7, 3, 8, 4, 'w');
  g.set(7, 1, 'k'); // 더듬이
  g.set(6, 0, 'k');
  g.ell(5.6, 12.6, 1.7, 1.7, 'k'); // 점
  g.ell(7.6, 17.2, 1.4, 1.4, 'k');
  g.ell(7.4, 8.4, 1.2, 1.2, 'k');
  g.mirrorX();
  g.rect(10, 5, 10, 20, 'k'); // 가운데 줄
  _rell(g, 3.6, 9.6, 2.4, 0.9, -60, 'l'); // 윤기
  return makeArt('m_ladybug', '무당벌레', 'Ladybug', {
    'r': '#E5392F',
    'd': '#A81F22',
    'l': '#FF8A7A',
    'k': '#1F1A1A',
    'w': '#FFFFFF',
  }, g);
}

/// 여우 얼굴 22×20
ArtSource _fox() {
  final g = Grid(22, 20);
  g.poly([(1.8, 10.5), (2.2, 0.6), (9.8, 6)], 'o'); // 귀
  g.poly([(3.4, 7.8), (3.6, 3.2), (7.4, 5.9)], 'd');
  g.ell(11, 10.5, 10.2, 6.0, 'o'); // 머리
  g.poly([(2.6, 13), (19.4, 13), (11, 19.6)], 'o');
  g.recolor('o', 'w', (x, y) {
    final cy = y + 0.5, dx = (x + 0.5 - 11).abs();
    return cy > 11 && dx >= (17.5 - cy) * 0.62 + 0.4;
  }); // 흰 볼
  g.rect(7, 9, 7, 10, 'k'); // 눈
  g.ell(4.4, 13, 1.1, 0.7, 'p'); // 볼
  g.rect(10, 17, 10, 18, 'k'); // 코
  g.mirrorX();
  return makeArt('m_fox', '여우', 'Fox', {
    'o': '#F0862B',
    'w': '#FFF7EC',
    'd': '#7A3E1A',
    'k': '#2B211C',
    'p': '#F9A8C0',
  }, g);
}

/// 곰 얼굴 22×21
ArtSource _bear() {
  final g = Grid(22, 21);
  g.ell(4.4, 4.4, 3.4, 3.4, 'b'); // 귀
  g.ell(4.7, 4.7, 1.8, 1.8, 'd');
  g.ell(11, 12, 9.8, 8.4, 'H'); // 머리
  _rim(g, 'H', 'd', 11, 11.0, 9.8, 8.4);
  _all(g, 'H', 'b');
  g.ell(11, 15.2, 4.6, 3.4, 'l'); // 주둥이
  g.rect(10, 13, 10, 13, 'k'); // 코
  g.set(10, 14, 'k');
  g.set(9, 15, 'k'); // 입
  g.set(10, 16, 'k');
  g.rect(6, 10, 6, 11, 'k'); // 눈
  g.ell(4.8, 13.8, 1.3, 0.8, 'p'); // 볼
  g.mirrorX();
  return makeArt('m_bear', '곰', 'Bear', {
    'b': '#B9763F',
    'l': '#F3D9B1',
    'd': '#8A5327',
    'k': '#2B1D14',
    'p': '#F59AA6',
  }, g);
}

/// 너구리 얼굴 22×20
ArtSource _raccoon() {
  final g = Grid(22, 20);
  g.poly([(1.6, 9.5), (2.2, 1), (9, 4.8)], 'g'); // 귀
  g.poly([(3.2, 6.6), (3.5, 3), (6.8, 4.9)], 'k');
  g.ell(11, 11.8, 10.2, 7.4, 'g'); // 머리
  g.ell(6.2, 8.2, 3.6, 1.6, 'w'); // 눈썹
  _rell(g, 5.8, 11.4, 4.6, 2.3, -15, 'k'); // 가면
  g.rect(10, 5, 10, 11, 'd'); // 이마 줄
  g.ell(11, 15.6, 4.4, 3.2, 'w'); // 주둥이
  g.rect(6, 10, 7, 11, 'w'); // 눈
  g.set(7, 11, 'k');
  g.rect(10, 13, 10, 14, 'k'); // 코
  g.ell(4.6, 15.4, 1.2, 0.7, 'p');
  g.mirrorX();
  return makeArt('m_raccoon', '너구리', 'Raccoon', {
    'g': '#9AA3AE',
    'd': '#6B7480',
    'w': '#F8FAFC',
    'k': '#2A2F38',
    'p': '#F9A8C0',
  }, g);
}

/// 원숭이 얼굴 22×21
ArtSource _monkey() {
  final g = Grid(22, 21);
  g.ell(2.9, 11, 2.5, 3.3, 'b'); // 귀
  g.ell(3.1, 11, 1.3, 2.0, 't');
  g.ell(11, 10.5, 8.6, 9.6, 'H'); // 머리
  _rim(g, 'H', 'd', 11, 9.6, 8.6, 9.6);
  _all(g, 'H', 'b');
  g.ell(7.9, 9, 3.5, 3.9, 't'); // 얼굴
  g.ell(11, 14.8, 6.3, 4.4, 't');
  g.rect(7, 9, 7, 10, 'k'); // 눈
  g.set(9, 13, 'k'); // 콧구멍
  g.set(7, 15, 'k'); // 입
  g.set(8, 16, 'k');
  g.rect(9, 17, 10, 17, 'k');
  g.ell(5.8, 13.2, 1.1, 0.7, 'p'); // 볼
  g.mirrorX();
  return makeArt('m_monkey', '원숭이', 'Monkey', {
    'b': '#9A5B2E',
    't': '#F6D3A4',
    'd': '#6E3D1C',
    'k': '#2B1D14',
    'p': '#F59AA6',
  }, g);
}

/// 개구리 22×20
ArtSource _frog() {
  final g = Grid(22, 20);
  g.ell(5.4, 5.2, 3.8, 3.8, 'g'); // 눈두덩
  g.ell(11, 12.4, 10.2, 6.8, 'g'); // 몸
  g.ell(11, 15.8, 6.4, 3.2, 'l'); // 배
  g.ell(4.2, 19, 2.8, 1.0, 'd'); // 발
  g.ell(5.4, 5.2, 2.5, 2.5, 'w'); // 눈
  g.rect(5, 5, 6, 6, 'k');
  g.rect(7, 12, 10, 12, 'd'); // 입
  g.set(6, 11, 'd');
  g.set(5, 10, 'd');
  g.set(9, 9, 'd'); // 콧구멍
  g.ell(3.6, 13, 1.2, 0.7, 'p'); // 볼
  g.mirrorX();
  return makeArt('m_frog', '개구리', 'Frog', {
    'g': '#5DBB4B',
    'l': '#D8F2A8',
    'd': '#2F7D32',
    'w': '#FFFFFF',
    'k': '#1F2A1F',
    'p': '#F9A8C0',
  }, g);
}

/// 부엉이 20×22
ArtSource _owl() {
  final g = Grid(20, 22);
  g.poly([(1.6, 8), (2.0, 0.8), (8.4, 4.2)], 'b'); // 귀깃
  g.ell(10, 12.4, 8.6, 9.0, 'b'); // 몸
  _patch(g, 'b', 'd', 2.4, 15, 2.8, 5.2); // 날개
  g.ell(10, 16.6, 4.8, 4.4, 'l'); // 배
  g.rect(7, 15, 8, 15, 'd'); // 깃털 무늬
  g.rect(9, 17, 9, 17, 'd');
  g.rect(7, 19, 8, 19, 'd');
  g.ell(6.4, 8.6, 3.3, 3.3, 'w'); // 눈
  g.rect(6, 8, 7, 9, 'k');
  g.each(
    (x, y) => (x - 10).abs() <= (12.6 - y) * 0.95 && y >= 10.4 && y <= 12.6,
    'o',
  ); // 부리
  g.ell(6.8, 21.3, 1.9, 0.8, 'o'); // 발
  g.mirrorX();
  return makeArt('m_owl', '부엉이', 'Owl', {
    'b': '#A8703E',
    'l': '#F3DDB8',
    'd': '#74461F',
    'w': '#FFFFFF',
    'k': '#2B1D14',
    'o': '#F59E0B',
  }, g);
}

/// 고래 24×20
ArtSource _whale() {
  final g = Grid(24, 20);
  g.poly([(15.5, 10), (19.4, 5.6), (21.8, 6.4), (19, 15)], 'b'); // 꼬리
  g.each(
    (x, y) => _in(x, y, 20.5, 4.6, 3.3, 2.8) && !_in(x, y, 20.5, 2.2, 2.5, 2.4),
    'b',
  );
  g.ell(10.5, 12.2, 9.8, 7.0, 'b'); // 몸
  _patch(g, 'b', 'l', 10.5, 17.8, 9.6, 4.2); // 배
  _rell(g, 10, 17.4, 2.6, 1.2, 20, 'd'); // 지느러미
  _rell(g, 8.4, 7.6, 3.0, 0.8, -15, 's'); // 윤기
  g.rect(4, 11, 4, 12, 'k'); // 눈
  g.ell(4.0, 14.2, 1.1, 0.7, 'p'); // 볼
  g.rect(8, 3, 9, 4, 's'); // 물줄기
  g.ell(6.4, 2, 2.0, 1.2, 's');
  g.ell(11.6, 2, 2.0, 1.2, 's');
  return makeArt('m_whale', '고래', 'Whale', {
    'b': '#3F8FD8',
    'l': '#DDF0FF',
    'd': '#2563A8',
    's': '#9BD3F7',
    'k': '#10233F',
    'p': '#F9A8C0',
  }, g);
}

/// 거북이 24×20
ArtSource _turtle() {
  final g = Grid(24, 20);
  g.ell(5.6, 16.2, 2.6, 3.4, 's'); // 다리
  g.ell(15.4, 16.2, 2.6, 3.4, 's');
  g.poly([(0.4, 14), (3.6, 11.6), (3.6, 14.2)], 's'); // 꼬리
  g.rect(17, 11, 19, 13, 's'); // 목
  g.ell(20.2, 10.8, 3.5, 3.9, 's'); // 머리
  g.each((x, y) => y < 14 && _in(x, y, 10.5, 14, 9.4, 12.6), 'g'); // 등딱지
  g.recolor('g', 'd', (x, y) => y >= 12);
  g.ell(10.5, 6.4, 2.9, 2.4, 'l'); // 무늬
  g.ell(5.2, 9.2, 2.0, 1.8, 'l');
  g.ell(15.8, 9.2, 2.0, 1.8, 'l');
  g.rect(21, 10, 21, 11, 'k'); // 눈
  g.set(22, 12, 'p');
  return makeArt('m_turtle', '거북이', 'Turtle', {
    's': '#B7DD6B',
    'g': '#3E9B4F',
    'd': '#2A6B3A',
    'l': '#9BE07F',
    'k': '#1F2A1F',
    'p': '#F78FA7',
  }, g);
}

/// 달팽이 24×20
ArtSource _snail() {
  final g = Grid(24, 20);
  g.ell(12, 17.6, 11.4, 2.2, 'y'); // 발
  g.ell(4, 13.6, 3.2, 4.6, 'y'); // 머리
  g.rect(2, 6, 2, 9, 'y'); // 더듬이
  g.rect(5, 6, 5, 9, 'y');
  g.rect(1, 4, 2, 5, 'y');
  g.rect(5, 4, 6, 5, 'y');
  g.ell(14.4, 8.8, 7.8, 7.8, 'o'); // 집
  _rim(g, 'o', 'd', 13.8, 8.0, 7.8, 7.8);
  for (var t = 0.0; t < 3.6 * math.pi; t += 0.03) {
    final r = 0.5 + 0.56 * t;
    g.set(
      (14.4 + r * math.cos(t + 1.2)).floor(),
      (8.8 + r * math.sin(t + 1.2)).floor(),
      'd',
    );
  }
  _rell(g, 10.2, 4.4, 2.2, 0.8, -50, 'l'); // 윤기
  g.rect(3, 12, 3, 13, 'k'); // 눈
  g.ell(2.6, 15.2, 1.1, 0.7, 'p');
  return makeArt('m_snail', '달팽이', 'Snail', {
    'y': '#F6DFA0',
    'o': '#F0933A',
    'd': '#B5591C',
    'l': '#FFD08A',
    'k': '#3B2F2F',
    'p': '#F78FA7',
  }, g);
}

/// 나비 23×21
ArtSource _butterfly() {
  final g = Grid(23, 21);
  g.ell(7, 15.4, 4.6, 4.6, 'd'); // 아랫날개
  g.ell(7, 15.4, 2.6, 2.6, 'o');
  g.ell(5.8, 6.8, 5.5, 5.8, 'v'); // 윗날개
  g.ell(5.6, 6.6, 3.4, 3.7, 'l');
  g.ell(5.4, 6.2, 1.4, 1.4, 'w');
  g.ell(11.5, 10.8, 1.4, 7.0, 'k'); // 몸
  g.set(10, 2, 'k'); // 더듬이
  g.set(9, 1, 'k');
  g.set(8, 0, 'k');
  g.mirrorX();
  return makeArt('m_butterfly', '나비', 'Butterfly', {
    'v': '#8B5CF6',
    'd': '#6D3FD1',
    'l': '#C9B5FF',
    'o': '#FBBF24',
    'w': '#FFFFFF',
    'k': '#2A2140',
  }, g);
}

/// 잠자리 24×22
ArtSource _dragonfly() {
  final g = Grid(24, 22);
  _rell(g, 6.4, 6.0, 6.2, 3.0, 12, 'w'); // 윗날개
  _rell(g, 6.8, 11.8, 5.8, 2.7, -18, 'w'); // 아랫날개
  _rell(g, 3.4, 5.2, 2.4, 1.5, 12, 'b');
  _rell(g, 4.0, 12.8, 2.2, 1.3, -18, 'b');
  g.rect(11, 9, 11, 21, 'g'); // 꼬리
  g.recolor('g', 'd', (x, y) => y >= 11 && y % 3 == 0);
  g.ell(12, 7.6, 2.4, 3.4, 'g'); // 가슴
  g.ell(12, 2.8, 2.8, 2.3, 'g'); // 머리
  g.rect(10, 2, 10, 3, 'k'); // 눈
  g.mirrorX();
  g.ell(11.4, 6.8, 0.8, 1.6, 'l'); // 윤기
  return makeArt('m_dragonfly', '잠자리', 'Dragonfly', {
    'w': '#BDE4FA',
    'b': '#7DB9EA',
    'g': '#2FB7A0',
    'd': '#1B7F74',
    'l': '#9FF0DC',
    'k': '#12303A',
  }, g);
}

/// 물고기 24×20
ArtSource _fish() {
  final g = Grid(24, 20);
  g.poly([(16.5, 10.5), (23.4, 3.6), (21.4, 10.5), (23.4, 17.4)], 'd'); // 꼬리
  g.poly([(6.5, 5.5), (11, 1), (16, 5)], 'd'); // 등지느러미
  g.poly([(9, 15.5), (12.6, 19.6), (14.6, 15.5)], 'd');
  g.ell(10.2, 10.5, 9.2, 6.9, 'o'); // 몸
  g.recolor('o', 'w', (x, y) {
    final cx = x + 0.5, cy = y + 0.5;
    final a = _in(cx, cy, 4, 10.5, 5.8, 9) && !_in(cx, cy, 4, 10.5, 3.6, 9);
    final b =
        _in(cx, cy, 11.5, 10.5, 5.2, 10) && !_in(cx, cy, 11.5, 10.5, 3.0, 10);
    return a || b;
  }); // 흰 띠
  _rell(g, 12.4, 5.6, 1.8, 0.7, 10, 'l'); // 윤기
  g.rect(4, 9, 5, 10, 'k'); // 눈
  g.set(4, 9, 'w');
  g.ell(4.2, 13, 1.1, 0.7, 'p');
  return makeArt('m_fish', '물고기', 'Fish', {
    'o': '#F9762E',
    'w': '#FFFFFF',
    'd': '#C94F12',
    'l': '#FFB27A',
    'k': '#1F1A1A',
    'p': '#F9A8C0',
  }, g);
}

/// 토끼 20×23
ArtSource _rabbit() {
  final g = Grid(20, 23);
  g.ell(6.4, 6.2, 2.6, 5.8, 'w'); // 귀
  g.ell(6.4, 6.6, 1.2, 4.0, 'p');
  g.ell(10, 15.6, 8.8, 7.0, 'H'); // 머리
  _rim(g, 'H', 'd', 10, 14.7, 8.8, 7.0);
  _all(g, 'H', 'w');
  g.rect(6, 14, 6, 15, 'k'); // 눈
  g.rect(9, 17, 9, 17, 'p'); // 코
  g.set(9, 18, 'k'); // 입
  g.set(8, 19, 'k');
  g.ell(4.2, 17.8, 1.3, 0.8, 'r'); // 볼
  g.mirrorX();
  return makeArt('m_rabbit', '토끼', 'Rabbit', {
    'w': '#FBF7F2',
    'd': '#CFC2B8',
    'p': '#F9B4C6',
    'r': '#F27A9B',
    'k': '#3B2F2F',
  }, g);
}

/// 돼지 얼굴 22×20
ArtSource _pig() {
  final g = Grid(22, 20);
  g.poly([(1.8, 9), (2.4, 1.2), (9.4, 4.4)], 'd'); // 귀
  g.ell(11, 11.2, 9.9, 8.2, 'H'); // 머리
  _rim(g, 'H', 'd', 11, 10.3, 9.9, 8.2);
  _all(g, 'H', 'p');
  g.ell(11, 13.8, 4.6, 3.1, 'd'); // 코
  g.rect(9, 13, 9, 14, 'r');
  g.rect(6, 9, 6, 10, 'k'); // 눈
  g.ell(3.8, 13.2, 1.4, 0.9, 'c'); // 볼
  g.mirrorX();
  _rell(g, 5.6, 6.2, 2.2, 0.9, -40, 'l'); // 윤기
  return makeArt('m_pig', '돼지', 'Pig', {
    'p': '#F9B4C0',
    'd': '#EC8FA3',
    'l': '#FFE0E6',
    'r': '#B5506A',
    'c': '#F2718F',
    'k': '#3B2F2F',
  }, g);
}

/// 판다 22×22
ArtSource _panda() {
  final g = Grid(22, 22);
  g.ell(4.0, 3.4, 3.0, 2.7, 'k'); // 귀
  g.ell(11, 16.8, 8.0, 5.2, 'w'); // 몸
  g.ell(5.0, 20, 3.2, 2.0, 'k'); // 다리
  _rell(g, 3.6, 15.6, 2.0, 3.2, 20, 'k'); // 팔
  g.ell(11, 9.2, 9.4, 6.8, 'd'); // 턱 그늘
  g.ell(11, 8.2, 9.4, 6.8, 'w'); // 머리
  _rell(g, 6.8, 8.8, 2.0, 2.6, 25, 'k'); // 눈 무늬
  g.set(7, 8, 'w');
  g.rect(10, 11, 10, 11, 'k'); // 코
  g.ell(4.0, 11.8, 1.1, 0.7, 'p'); // 볼
  g.mirrorX();
  return makeArt('m_panda', '판다', 'Panda', {
    'w': '#FBFAF7',
    'k': '#2A2A30',
    'd': '#CFCBC4',
    'p': '#F9A8C0',
  }, g);
}

/// 코알라 24×20
ArtSource _koala() {
  final g = Grid(24, 20);
  g.ell(4.2, 5.6, 4.0, 4.2, 'g'); // 귀
  g.ell(4.4, 5.9, 2.3, 2.5, 'l');
  g.ell(12, 10.6, 8.6, 8.8, 'H'); // 머리
  _rim(g, 'H', 'd', 12, 9.7, 8.6, 8.8);
  _all(g, 'H', 'g');
  g.ell(12, 12.6, 1.9, 2.8, 'k'); // 코
  g.rect(8, 10, 8, 11, 'k'); // 눈
  g.ell(6.6, 13.8, 1.2, 0.8, 'p'); // 볼
  g.mirrorX();
  return makeArt('m_koala', '코알라', 'Koala', {
    'g': '#A9B1BC',
    'l': '#F3ECEF',
    'd': '#7C8591',
    'k': '#2A2F38',
    'p': '#F9A8C0',
  }, g);
}

/// 유령 22×22
ArtSource _ghost() {
  final g = Grid(22, 22);
  g.each(
    (x, y) =>
        (y <= 9.5 && _in(x, y, 11, 9.5, 8.2, 8.5)) ||
        (y > 9.5 && y <= 18.5 && (x - 11).abs() <= 8.2),
    'w',
  ); // 몸
  g.ell(5.5, 18.5, 2.7, 2.6, 'w'); // 치맛단
  g.ell(11, 18.5, 2.7, 2.9, 'w');
  g.ell(16.5, 18.5, 2.7, 2.6, 'w');
  _rim(g, 'w', 'd', 9.4, 8.6, 8.8, 11.6);
  g.ell(2.2, 12.6, 1.8, 1.5, 'w'); // 팔
  g.ell(19.8, 12.6, 1.8, 1.5, 'd');
  g.rect(7, 8, 8, 10, 'k'); // 눈
  g.rect(13, 8, 14, 10, 'k');
  g.ell(11, 13.6, 1.3, 1.6, 'k'); // 입
  g.ell(5.6, 12.4, 1.2, 0.7, 'p'); // 볼
  g.ell(16.4, 12.4, 1.2, 0.7, 'p');
  return makeArt('m_ghost', '유령', 'Ghost', {
    'w': '#F7F5FF',
    'd': '#C9C3EC',
    'k': '#2A2140',
    'p': '#F9A8C0',
  }, g);
}

/// 로봇 22×22
ArtSource _robot() {
  final g = Grid(22, 22);
  g.rect(10, 0, 10, 1, 'r'); // 안테나
  g.rect(10, 2, 10, 2, 'd');
  g.rect(1, 6, 2, 9, 'd'); // 귀
  _rrect(g, 3, 3, 19, 13, 2.5, 'g'); // 머리
  g.rect(4, 4, 6, 4, 'l');
  g.set(4, 5, 'l');
  _rrect(g, 5, 5, 17, 11, 1.5, 'k'); // 화면
  g.rect(7, 6, 8, 8, 'c'); // 눈
  g.rect(10, 9, 10, 9, 'c'); // 입
  g.rect(9, 13, 10, 13, 'd'); // 목
  _rrect(g, 1.5, 14, 5, 20, 1.2, 'd'); // 팔
  _rrect(g, 5, 14, 17, 21, 1.8, 'g'); // 몸
  g.rect(6, 21, 9, 21, 'd'); // 다리
  g.mirrorX();
  g.rect(7, 15, 14, 18, 'l'); // 가슴판
  g.rect(8, 16, 9, 17, 'r');
  g.rect(11, 16, 13, 16, 'c');
  g.rect(11, 17, 12, 17, 'd');
  return makeArt('m_robot', '로봇', 'Robot', {
    'g': '#AEB8C6',
    'l': '#E4EAF2',
    'd': '#6F7C8F',
    'k': '#1F2937',
    'c': '#4FE3F0',
    'r': '#F0503F',
  }, g);
}

/// 슬라임 22×20
ArtSource _slime() {
  final g = Grid(22, 20);
  g.poly([(7.6, 6.4), (11, -0.6), (14.4, 6.4)], 'H'); // 꼭지
  g.ell(11, 12.4, 10.4, 8.0, 'H'); // 몸
  _rim(g, 'H', 'd', 11, 10.4, 10.4, 8.2);
  _all(g, 'H', 'g');
  _rell(g, 5.4, 8.8, 2.6, 1.1, -45, 'l'); // 윤기
  g.set(8, 5, 'l');
  g.rect(7, 11, 8, 13, 'k'); // 눈
  g.rect(13, 11, 14, 13, 'k');
  g.set(7, 11, 'w');
  g.set(13, 11, 'w');
  g.rect(10, 14, 11, 14, 'k'); // 입
  g.ell(5.2, 14.6, 1.3, 0.7, 'p'); // 볼
  g.ell(16.8, 14.6, 1.3, 0.7, 'p');
  return makeArt('m_slime', '슬라임', 'Slime', {
    'g': '#5CCB7A',
    'd': '#2F9A57',
    'l': '#C6F5CF',
    'k': '#173B28',
    'w': '#FFFFFF',
    'p': '#F9A8C0',
  }, g);
}

/// 우주비행사 22×24
ArtSource _astronaut() {
  final g = Grid(22, 24);
  _rell(g, 3.6, 17.2, 1.9, 3.3, 15, 'w'); // 팔
  g.ell(2.8, 20, 1.6, 1.3, 'd'); // 장갑
  _rrect(g, 5, 14, 17, 21, 2, 'w'); // 몸
  g.rect(6, 21, 9, 22, 'w'); // 다리
  g.rect(5, 23, 9, 23, 'd'); // 신발
  g.rect(6, 16, 10, 16, 'd'); // 턱 그늘
  g.mirrorX();
  g.ell(11, 8, 8.8, 7.6, 'H'); // 헬멧
  _rim(g, 'H', 'd', 11, 7.2, 8.8, 7.6);
  _all(g, 'H', 'w');
  g.ell(11, 8.6, 6.6, 5.0, 'b'); // 유리
  _rell(g, 8.0, 6.6, 2.4, 0.9, -35, 'c');
  g.set(14, 11, 'c');
  g.rect(8, 18, 10, 19, 'r'); // 가슴 장치
  g.rect(12, 18, 13, 18, 'c');
  g.rect(12, 19, 13, 19, 'b');
  return makeArt('m_astronaut', '우주비행사', 'Astronaut', {
    'w': '#F4F6FA',
    'd': '#B4BDCB',
    'b': '#27357A',
    'c': '#7FD8FF',
    'r': '#F0503F',
  }, g);
}

/// 마법사 22×24
ArtSource _wizard() {
  final g = Grid(22, 24);
  g.ell(11, 17.6, 7.4, 4.8, 'w'); // 수염
  g.poly([(4.8, 19.4), (17.2, 19.4), (11, 24.6)], 'w');
  g.ell(11, 14.4, 5.8, 3.2, 's'); // 얼굴
  g.ell(8.6, 16.8, 2.6, 1.2, 'w'); // 콧수염
  g.ell(13.4, 16.8, 2.6, 1.2, 'w');
  g.rect(8, 14, 8, 14, 'k'); // 눈
  g.rect(13, 14, 13, 14, 'k');
  g.poly([(4.4, 11.2), (17.6, 11.2), (13.8, 0.4)], 'v'); // 모자
  g.recolor('v', 'y', (x, y) => y == 9);
  g.ell(11, 11.5, 10.5, 1.9, 'd'); // 챙
  g.set(12, 4, 'y'); // 별
  g.rect(11, 5, 13, 5, 'y');
  g.set(12, 6, 'y');
  return makeArt('m_wizard', '마법사', 'Wizard', {
    'v': '#7C4DDB',
    'd': '#55309F',
    'y': '#FBD24B',
    's': '#F8D2B0',
    'w': '#F4F4F8',
    'k': '#2A2140',
  }, g);
}

/// 닌자 22×22
ArtSource _ninja() {
  final g = Grid(22, 22);
  _rell(g, 19.6, 4.6, 2.4, 1.0, -35, 'r'); // 머리띠 매듭
  _rell(g, 19.8, 8.2, 2.2, 0.9, 35, 'r');
  g.ell(3.8, 17.2, 2.0, 2.6, 'n'); // 팔
  g.ell(16.6, 17.2, 2.0, 2.6, 'n');
  g.ell(10.2, 18, 6.2, 4.6, 'n'); // 몸
  g.recolor('n', 'r', (x, y) => y == 18); // 허리띠
  g.ell(6.6, 21.3, 2.4, 0.9, 'd'); // 발
  g.ell(13.8, 21.3, 2.4, 0.9, 'd');
  g.ell(10.2, 8.6, 9.0, 7.6, 'H'); // 머리
  _rim(g, 'H', 'd', 10.2, 7.6, 9.0, 7.6);
  g.recolor('H', 'r', (x, y) => y == 5 || y == 6);
  _all(g, 'H', 'n');
  g.rect(8, 5, 11, 6, 'l'); // 이마 보호대
  g.ell(10, 10.2, 6.6, 2.3, 's'); // 눈가
  g.rect(6, 9, 7, 10, 'k'); // 눈
  g.rect(12, 9, 13, 10, 'k');
  return makeArt('m_ninja', '닌자', 'Ninja', {
    'n': '#34405A',
    'd': '#1E2638',
    's': '#F8D2B0',
    'k': '#111827',
    'r': '#E5392F',
    'l': '#CBD5E1',
  }, g);
}

/// 아기 용 22×22
ArtSource _babyDragon() {
  final g = Grid(22, 22);
  g.poly([(6.5, 12.5), (0.6, 8.4), (1.4, 15.8), (5, 17.4)], 'd'); // 날개
  g.ell(11, 16.6, 6.0, 5.0, 'g'); // 몸
  g.ell(6.8, 21, 2.4, 1.0, 'd'); // 발
  g.poly([(5.4, 4), (4.4, 0.4), (8.4, 2.4)], 'y'); // 뿔
  g.ell(11, 7.6, 7.6, 5.8, 'g'); // 머리
  g.rect(7, 6, 8, 8, 'k'); // 눈
  g.set(9, 10, 'd'); // 콧구멍
  g.rect(4, 10, 5, 10, 'p'); // 볼
  g.mirrorX();
  _rell(g, 17.4, 19.6, 4.0, 1.5, -15, 'g'); // 꼬리
  g.poly([(19.4, 17.6), (21.8, 14.8), (21.6, 18.6)], 'y');
  g.ell(11, 17.4, 3.6, 3.8, 'l'); // 배
  g.rect(9, 16, 12, 16, 'y');
  g.rect(9, 18, 12, 18, 'y');
  g.ell(15.2, 21, 2.4, 1.0, 'd');
  g.set(7, 6, 'l');
  g.set(13, 6, 'l');
  return makeArt('m_baby_dragon', '아기 용', 'Baby Dragon', {
    'g': '#4FBF7A',
    'l': '#FFF2B8',
    'd': '#2C8556',
    'y': '#F9B93A',
    'k': '#173B28',
    'p': '#F9A8C0',
  }, g);
}

/// 문어 22×21
ArtSource _octopus() {
  final g = Grid(22, 21);
  _rell(g, 2.8, 16.4, 1.7, 3.8, 25, 'p'); // 다리
  g.ell(6.6, 17.4, 1.8, 3.4, 'p');
  g.ell(11, 17.6, 1.9, 3.4, 'p');
  g.ell(11, 8.4, 8.8, 7.6, 'H'); // 머리
  _rim(g, 'H', 'd', 11, 7.4, 8.8, 7.6);
  _all(g, 'H', 'p');
  g.rect(7, 8, 8, 10, 'k'); // 눈
  g.set(7, 8, 'w');
  g.rect(10, 12, 10, 12, 'k'); // 입
  g.ell(5.0, 11.8, 1.2, 0.7, 'c'); // 볼
  g.mirrorX();
  _rell(g, 6.0, 4.6, 2.4, 1.0, -40, 'l'); // 윤기
  return makeArt('m_octopus', '문어', 'Octopus', {
    'p': '#E86A8E',
    'd': '#B8456B',
    'l': '#FFB6C8',
    'k': '#3A1F2B',
    'w': '#FFFFFF',
    'c': '#FF9A9A',
  }, g);
}

List<ArtSource> midArtsB() => [
  _penguin(),
  _cat(),
  _bee(),
  _ladybug(),
  _fox(),
  _bear(),
  _raccoon(),
  _monkey(),
  _frog(),
  _owl(),
  _whale(),
  _turtle(),
  _snail(),
  _butterfly(),
  _dragonfly(),
  _fish(),
  _rabbit(),
  _pig(),
  _panda(),
  _koala(),
  _ghost(),
  _robot(),
  _slime(),
  _astronaut(),
  _wizard(),
  _ninja(),
  _babyDragon(),
  _octopus(),
];
