// 중간 해상도 그림 c: 물건 · 탈것 · 작은 장면 (art_mid.dart 참고)
import 'dart:math' as math;

import 'art_gen.dart';
import 'art_source.dart';

// ───────────── 그리기 도우미 ─────────────

/// 타원 안쪽인지 (dx, dy 는 중심에서 잰 거리)
bool _in(double dx, double dy, double rx, double ry) =>
    dx * dx / (rx * rx) + dy * dy / (ry * ry) <= 1;

/// 굵은 선 (반지름 r, 양 끝 둥글게)
void _line(
  Grid g,
  double x0,
  double y0,
  double x1,
  double y1,
  double r,
  String ch,
) {
  final dx = x1 - x0, dy = y1 - y0;
  final len2 = dx * dx + dy * dy;
  g.each((x, y) {
    final t = len2 == 0
        ? 0.0
        : (((x - x0) * dx + (y - y0) * dy) / len2).clamp(0.0, 1.0);
    final px = x0 + dx * t - x, py = y0 + dy * t - y;
    return px * px + py * py <= r * r;
  }, ch);
}

/// 고리 (바깥 반지름 ro, 안쪽 반지름 ri). where 로 일부만 남길 수 있다
void _ring(
  Grid g,
  double cx,
  double cy,
  double ro,
  double ri,
  String ch, [
  bool Function(double x, double y)? where,
]) => g.each(
  (x, y) =>
      _in(x - cx, y - cy, ro, ro) &&
      !_in(x - cx, y - cy, ri, ri) &&
      (where == null || where(x, y)),
  ch,
);

/// 모서리가 둥근 사각형 (실수 좌표)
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
  final dx = x < x0 + r ? x0 + r - x : (x > x1 - r ? x - (x1 - r) : 0.0);
  final dy = y < y0 + r ? y0 + r - y : (y > y1 - r ? y - (y1 - r) : 0.0);
  return dx * dx + dy * dy <= r * r;
}, ch);

/// from 색 칸 중 타원 바깥에 있는 것을 to 로 — 초승달 모양 그늘
void _shade(
  Grid g,
  String from,
  String to,
  double cx,
  double cy,
  double rx,
  double ry,
) => g.recolor(from, to, (x, y) => !_in(x + 0.5 - cx, y + 0.5 - cy, rx, ry));

/// (cx, cy) 를 중심으로 deg 도 기울인 좌표 (u: 축 방향 오른쪽 위, v: 축에 수직 아래쪽)
void _rot(
  Grid g,
  double cx,
  double cy,
  double deg,
  bool Function(double u, double v) inside,
  String ch,
) {
  final c = math.cos(deg * math.pi / 180), s = math.sin(deg * math.pi / 180);
  g.each(
    (x, y) => inside((x - cx) * c - (y - cy) * s, (x - cx) * s + (y - cy) * c),
    ch,
  );
}

/// 별 (꼭짓점 5개)
void _star(Grid g, double cx, double cy, double ro, double ri, String ch) =>
    g.poly([
      for (var i = 0; i < 10; i++)
        (
          cx + (i.isEven ? ro : ri) * math.cos(-math.pi / 2 + i * math.pi / 5),
          cy + (i.isEven ? ro : ri) * math.sin(-math.pi / 2 + i * math.pi / 5),
        ),
    ], ch);

// ───────────── 그림 ─────────────

/// 트럼펫 24×20
ArtSource _trumpet() {
  final g = Grid(24, 20);
  double flare(double x) =>
      1.5 + 7.6 * math.pow(((x - 12) / 11.6).clamp(0.0, 1.0), 1.7);
  _rrect(g, 1.5, 10, 18, 17.2, 2.6, 'o'); // 감긴 관
  _rrect(g, 4, 12, 16, 15.2, 1.0, '.');
  for (final vx in [6, 10, 14]) {
    g.rect(vx, 3, vx + 1, 14, 's'); // 밸브
    g.rect(vx, 1, vx + 1, 2, 'r');
  }
  g.rect(2, 9, 17, 11, 'y'); // 관
  g.rect(2, 9, 15, 9, 'l');
  g.each((x, y) => x < 2.4 && (y - 10.5).abs() <= 2.6 - x * 0.5, 'o'); // 마우스피스
  g.each(
    (x, y) => x >= 12 && x <= 23.6 && (y - 10.5).abs() <= flare(x),
    'y',
  ); // 나팔
  g.each(
    (x, y) =>
        x >= 17 &&
        x < 22 &&
        y - 10.5 <= -0.35 * flare(x) &&
        y - 10.5 >= -0.72 * flare(x),
    'l',
  );
  g.each((x, y) => x >= 22 && (y - 10.5).abs() <= flare(x), 'o');
  return makeArt('m_trumpet', '트럼펫', 'Trumpet', {
    'y': '#F5C518',
    'l': '#FFF1A8',
    'o': '#C98A0C',
    's': '#CBD2DC',
    'r': '#EF4444',
  }, g);
}

/// 꽃병 20×24
ArtSource _vase() {
  final g = Grid(20, 24);
  _line(g, 10, 11, 5, 5.5, 0.6, 'g'); // 줄기
  _line(g, 10, 11, 10, 4, 0.6, 'g');
  _line(g, 10, 11, 15, 5.5, 0.6, 'g');
  g.ell(13.6, 8.6, 1.7, 1.0, 'g'); // 잎
  g.ell(6.4, 8.6, 1.7, 1.0, 'g');
  g.ell(4.6, 4.6, 3.3, 3.3, 'p'); // 꽃
  g.ell(4.6, 4.6, 1.2, 1.2, 'y');
  g.ell(15.4, 4.6, 3.3, 3.3, 'p');
  g.ell(15.4, 4.6, 1.2, 1.2, 'y');
  g.ell(10, 3.6, 3.3, 3.3, 'y');
  g.ell(10, 3.6, 1.2, 1.2, 'p');
  g.ell(10, 17, 6.8, 5.6, 'b'); // 병
  g.rect(8, 10, 11, 13, 'b');
  g.rect(7, 22, 12, 23, 'b');
  _shade(g, 'b', 'd', 8.6, 16, 6.8, 7.5);
  g.rect(7, 10, 12, 10, 'd'); // 주둥이
  g.ell(6.6, 15.6, 1.2, 2.4, 'l');
  return makeArt('m_vase', '꽃병', 'Flower Vase', {
    'b': '#4F8FE0',
    'l': '#BFDCFF',
    'd': '#2F5FB0',
    'p': '#F472B6',
    'y': '#FCD34D',
    'g': '#3FA34D',
  }, g);
}

/// 초승달 22×22 — 별과 구름
ArtSource _moon() {
  final g = Grid(22, 22);
  g.ell(9.5, 10, 9.3, 9.3, 'y');
  _shade(g, 'y', 'o', 10.8, 8.8, 9.3, 9.3);
  g.ell(14.6, 6.9, 7.3, 7.3, '.');
  _star(g, 17.3, 10.4, 3.8, 1.8, 'l');
  g.ell(12.6, 18.8, 4.6, 2.7, 'w'); // 구름
  g.ell(18.3, 16.8, 3.4, 3.6, 'w');
  g.ell(18, 18.6, 3.8, 2.9, 'w');
  g.recolor('w', 'c', (x, y) => y >= 20);
  g.set(2, 10, 'k'); // 감은 눈
  g.set(3, 11, 'k');
  g.set(4, 11, 'k');
  g.set(5, 10, 'k');
  return makeArt('m_moon', '초승달', 'Crescent Moon', {
    'y': '#FCD34D',
    'o': '#F0A92B',
    'l': '#FFF6C2',
    'w': '#FFFFFF',
    'c': '#C9DDF2',
    'k': '#5B4636',
  }, g);
}

/// 우산 24×24
ArtSource _umbrella() {
  final g = Grid(24, 24);
  g.rect(11, 12, 12, 20, 'n'); // 대
  _ring(g, 9.5, 20, 3.5, 1.5, 'n', (x, y) => y >= 20); // 손잡이
  g.each((x, y) => y < 13.4 && _in(x - 12, y - 13, 11.7, 12), 'r');
  g.each((x, y) => y < 13.4 && _in(x - 12, y - 13, 7.0, 12), 'w');
  g.each((x, y) => y < 13.4 && _in(x - 12, y - 13, 2.34, 12), 'r');
  _shade(g, 'r', 'd', 10, 13, 12, 13);
  for (var i = -2; i <= 2; i++) {
    g.ell(12 + i * 4.68, 13.4, 2.34, 1.9, '.'); // 물결 밑단
  }
  g.rect(11, 12, 12, 20, 'n');
  g.rect(11, 0, 12, 0, 'n'); // 꼭지
  g.ell(6.2, 6.4, 1.0, 2.0, 'l');
  return makeArt('m_umbrella', '우산', 'Umbrella', {
    'r': '#EF4444',
    'w': '#FFFFFF',
    'd': '#B91C1C',
    'l': '#FCA5A5',
    'n': '#8B5A2B',
  }, g);
}

/// 자전거 24×20
ArtSource _bicycle() {
  final g = Grid(24, 20);
  for (final wx in [6.0, 18.0]) {
    g.ell(wx, 13.8, 5.8, 5.8, 'k'); // 바퀴
    g.ell(wx, 13.8, 3.9, 3.9, 'l');
  }
  _line(g, 6, 13.8, 9.6, 7, 0.9, 'r'); // 뼈대
  _line(g, 9.6, 7, 16.2, 7, 0.9, 'r');
  _line(g, 9.2, 5, 11.8, 13.8, 0.9, 'r');
  _line(g, 11.8, 13.8, 16.2, 7, 0.9, 'r');
  _line(g, 6, 13.8, 11.8, 13.8, 0.9, 'r');
  _line(g, 15.6, 3.5, 18, 13.8, 0.9, 'r');
  g.ell(8.8, 3.8, 2.8, 1.3, 'n'); // 안장
  _line(g, 15.4, 2.6, 19.2, 1.6, 0.9, 'n'); // 핸들
  _line(g, 19.2, 1.6, 19.6, 3.2, 0.8, 'n');
  for (final wx in [6.0, 18.0]) {
    g.ell(wx, 13.8, 1.3, 1.3, 'y');
  }
  g.ell(11.8, 13.8, 1.7, 1.7, 'y'); // 크랭크
  return makeArt('m_bicycle', '자전거', 'Bicycle', {
    'k': '#374151',
    'l': '#E5E7EB',
    'r': '#EF4444',
    'n': '#6B4423',
    'y': '#FBBF24',
  }, g);
}

/// 기관차 24×22
ArtSource _train() {
  final g = Grid(24, 22);
  g.ell(17.5, 2.2, 2.7, 1.9, 'w'); // 연기
  g.ell(20.6, 1.6, 1.9, 1.4, 'w');
  g.rect(16, 5, 18, 9, 'k'); // 굴뚝
  g.rect(15, 4, 19, 5, 'k');
  g.ell(12.5, 9.2, 2.0, 1.9, 'y'); // 돔
  _rrect(g, 8, 9, 22.5, 17, 2.2, 'r'); // 보일러
  g.rect(2, 5, 9, 17, 'r'); // 운전실
  g.rect(1, 3, 10, 4, 'd');
  g.rect(4, 7, 7, 10, 'b');
  g.rect(10, 13, 21, 13, 'y');
  g.rect(1, 17, 22, 18, 'd'); // 차대
  g.poly([(21.5, 15.5), (24, 19), (24, 20.2), (21, 20.2)], 'd');
  g.ell(5.5, 18.5, 3.4, 3.4, 'k'); // 바퀴
  g.ell(5.5, 18.5, 1.4, 1.4, 'w');
  for (final wx in [12.5, 18.5]) {
    g.ell(wx, 19.3, 2.6, 2.6, 'k');
    g.ell(wx, 19.3, 1.0, 1.0, 'w');
  }
  return makeArt('m_train', '기관차', 'Train Engine', {
    'r': '#E0453A',
    'd': '#8E2A24',
    'k': '#2F343B',
    'y': '#FBBF24',
    'b': '#A5D8FF',
    'w': '#F3F4F6',
  }, g);
}

/// 로켓 20×24
ArtSource _rocket() {
  final g = Grid(20, 24);
  g.ell(10, 21, 2.9, 3.0, 'o'); // 불꽃
  g.ell(10, 20.6, 1.5, 2.0, 'y');
  g.poly([(5, 12), (0.4, 18.5), (0.4, 22), (5.5, 19.5)], 'r'); // 날개
  g.poly([(15, 12), (19.6, 18.5), (19.6, 22), (14.5, 19.5)], 'r');
  g.each((x, y) => y <= 19.6 && _in(x - 10, y - 11.5, 5.8, 11), 'w'); // 몸
  _shade(g, 'w', 'g', 8.4, 11.5, 5.8, 12.5);
  g.each((x, y) => y <= 5 && _in(x - 10, y - 11.5, 5.8, 11), 'r'); // 코
  g.each((x, y) => y >= 16 && y <= 18 && _in(x - 10, y - 11.5, 5.8, 11), 'r');
  g.ell(10, 10, 3.0, 3.0, 'g'); // 창
  g.ell(10, 10, 1.9, 1.9, 'b');
  return makeArt('m_rocket', '로켓', 'Rocket', {
    'w': '#F8FAFC',
    'g': '#B6C2D1',
    'r': '#EF4444',
    'b': '#38BDF8',
    'o': '#FB923C',
    'y': '#FDE047',
  }, g);
}

/// 자동차 24×20
ArtSource _car() {
  final g = Grid(24, 20);
  g.each((x, y) => y < 10 && _in(x - 11.5, y - 10, 8, 8.5), 'r'); // 지붕
  g.each(
    (x, y) =>
        y < 9 && (x - 11.5).abs() > 0.6 && _in(x - 11.5, y - 10, 6.3, 6.6),
    'b',
  );
  _rrect(g, 0.4, 9, 23.6, 17, 3.2, 'r'); // 차체
  g.recolor('r', 'd', (x, y) => y >= 14);
  g.ell(22.4, 11.5, 1.3, 1.4, 'y'); // 전조등
  g.rect(12, 11, 13, 11, 'd'); // 손잡이
  for (final wx in [6.0, 18.0]) {
    g.ell(wx, 16.6, 3.3, 3.3, 'k');
    g.ell(wx, 16.6, 1.4, 1.4, 'g');
  }
  return makeArt('m_car', '자동차', 'Car', {
    'r': '#EF4444',
    'd': '#B91C1C',
    'b': '#BAE6FD',
    'k': '#2F343B',
    'g': '#D1D5DB',
    'y': '#FDE047',
  }, g);
}

/// 열기구 20×24
ArtSource _hotAirBalloon() {
  final g = Grid(20, 24);
  g.poly([(3.2, 13), (16.8, 13), (12.4, 19.2), (7.6, 19.2)], 'd'); // 아랫단
  g.ell(10, 8.8, 9.5, 8.5, 'r');
  g.ell(10, 8.8, 5.7, 8.5, 'y');
  g.ell(10, 8.8, 1.9, 8.5, 'r');
  g.ell(4.6, 6.5, 1.1, 2.4, 'l');
  g.rect(8, 19, 8, 19, 'n'); // 줄
  g.rect(11, 19, 11, 19, 'n');
  _rrect(g, 7, 20, 13, 24, 1.2, 'n'); // 바구니
  g.rect(7, 20, 12, 20, 'm');
  return makeArt('m_hot_air_balloon', '열기구', 'Hot Air Balloon', {
    'r': '#EF4444',
    'y': '#FDE047',
    'd': '#B91C1C',
    'l': '#FECACA',
    'n': '#8B5A2B',
    'm': '#C9955A',
  }, g);
}

/// 잠수함 24×20
ArtSource _submarine() {
  final g = Grid(24, 20);
  g.rect(12, 1, 13, 5, 'g'); // 잠망경
  g.rect(13, 1, 15, 2, 'g');
  g.ell(1.3, 12.5, 1.3, 3.6, 'r'); // 프로펠러
  _rrect(g, 8.5, 4.5, 16.5, 9, 1.6, 'y'); // 탑
  g.ell(12.6, 12.5, 10.8, 6.3, 'y');
  _shade(g, 'y', 'o', 12.6, 10.6, 12, 6.6);
  g.ell(8.5, 8.8, 3.2, 0.9, 'l');
  for (final px in [6.5, 12.5, 18.5]) {
    g.ell(px, 12.5, 2.55, 2.55, 'g'); // 창
    g.ell(px, 12.5, 1.5, 1.5, 'b');
  }
  return makeArt('m_submarine', '잠수함', 'Submarine', {
    'y': '#FACC15',
    'o': '#D99A06',
    'l': '#FEF3A0',
    'b': '#7DD3FC',
    'g': '#64748B',
    'r': '#EF4444',
  }, g);
}

/// 돛단배 22×22
ArtSource _sailboat() {
  final g = Grid(22, 22);
  g.rect(10, 1, 10, 15, 'd'); // 돛대
  g.poly([(11, 0.8), (21.2, 13.9), (11, 13.9)], 'w');
  g.poly([(10, 3.5), (10, 13.9), (1.5, 13.9)], 'o');
  g.poly([(0.5, 15), (21.5, 15), (18, 20.5), (4, 20.5)], 'n'); // 선체
  g.recolor('n', 'd', (x, y) => y == 15);
  g.each((x, y) => y >= 19.6 + 0.7 * math.sin(x * 1.25) && y < 22, 'b'); // 물결
  g.each((x, y) {
    final t = 19.6 + 0.7 * math.sin(x * 1.25);
    return y >= t && y < t + 1;
  }, 'l');
  return makeArt('m_sailboat', '돛단배', 'Sailboat', {
    'w': '#FFFFFF',
    'o': '#FB923C',
    'n': '#A8642E',
    'd': '#6B3F1D',
    'b': '#3B82F6',
    'l': '#BFDBFE',
  }, g);
}

/// 트랙터 24×22
ArtSource _tractor() {
  final g = Grid(24, 22);
  g.rect(18, 3, 19, 9, 'k'); // 배기관
  _rrect(g, 4, 1, 14, 12, 1.6, 'g'); // 운전실
  g.rect(3, 1, 14, 2, 'd');
  g.rect(6, 4, 11, 8, 'b');
  _rrect(g, 10, 9, 23.4, 16.5, 1.6, 'g'); // 보닛
  g.rect(13, 10, 20, 10, 'l');
  g.rect(21, 12, 22, 14, 'd');
  g.ell(7, 15, 6.7, 6.7, 'k'); // 큰 바퀴
  g.ell(7, 15, 3.7, 3.7, 'y');
  g.ell(7, 15, 1.3, 1.3, 'k');
  g.ell(19, 17.8, 3.8, 3.8, 'k'); // 작은 바퀴
  g.ell(19, 17.8, 1.7, 1.7, 'y');
  return makeArt('m_tractor', '트랙터', 'Tractor', {
    'g': '#3FA34D',
    'd': '#22703A',
    'l': '#A7E3A1',
    'b': '#BAE6FD',
    'k': '#2F343B',
    'y': '#FBBF24',
  }, g);
}

/// 찻주전자 24×20
ArtSource _teapot() {
  final g = Grid(24, 20);
  _ring(g, 5, 11, 4.7, 2.7, 'd'); // 손잡이
  g.poly([
    (17, 9),
    (21.4, 3.4),
    (23.6, 3.4),
    (23.6, 5.6),
    (21.2, 8.6),
    (19.5, 15),
  ], 't'); // 주둥이
  g.ell(11.5, 11.4, 7.7, 7.2, 't');
  _shade(g, 't', 'd', 10.3, 10.2, 7.9, 7.4);
  g.ell(7.8, 9, 1.3, 2.2, 'l');
  g.ell(11.5, 4.7, 5.2, 1.6, 'd'); // 뚜껑
  g.ell(11.5, 2.3, 1.7, 1.7, 'p');
  g.rect(8, 18, 15, 19, 'd');
  g.ell(12.5, 12.5, 2.0, 2.0, 'p'); // 꽃무늬
  g.ell(12.5, 12.5, 0.8, 0.8, 'y');
  return makeArt('m_teapot', '찻주전자', 'Teapot', {
    't': '#2DB5A8',
    'l': '#B5F0E8',
    'd': '#1C7F78',
    'p': '#F9A8C0',
    'y': '#FDE047',
  }, g);
}

/// 비치볼 22×22 — 꼭지가 왼쪽 위 앞을 향한 공
ArtSource _beachBall() {
  final g = Grid(22, 22);
  const cols = ['r', 'y', 'g', 'b', 'w', 'o'];
  final pl = math.sqrt(0.30 * 0.30 + 0.42 * 0.42 + 0.86 * 0.86);
  final px = -0.30 / pl, py = -0.42 / pl, pz = 0.86 / pl;
  final el = math.sqrt(px * px + py * py);
  final ax = py / el, ay = -px / el; // 꼭지 축에 수직인 두 방향
  final bx = -pz * ay, by = pz * ax, bz = px * ay - py * ax;
  String? colour(double x, double y) {
    final dx = (x - 11) / 10.6, dy = (y - 11) / 10.6;
    final d2 = dx * dx + dy * dy;
    if (d2 > 1) return null;
    final dz = math.sqrt(1 - d2);
    if (dx * px + dy * py + dz * pz > 0.955) return 'w';
    final lon = math.atan2(dx * bx + dy * by + dz * bz, dx * ax + dy * ay);
    return cols[((lon + math.pi + 0.5) / (math.pi / 3)).floor() % 6];
  }

  for (final ch in ['r', 'y', 'g', 'b', 'w', 'o']) {
    g.each((x, y) => colour(x, y) == ch, ch);
  }
  return makeArt('m_beach_ball', '비치볼', 'Beach Ball', {
    'r': '#EF4444',
    'o': '#FB923C',
    'y': '#FDE047',
    'g': '#4ADE80',
    'b': '#3B82F6',
    'w': '#FFFFFF',
  }, g);
}

/// 벙어리장갑 20×24
ArtSource _mitten() {
  final g = Grid(20, 24);
  g.ell(16.4, 12, 2.9, 4.3, 'r'); // 엄지
  g.ell(9, 8.5, 7.1, 7.6, 'r');
  g.rect(2, 8, 15, 17, 'r');
  _shade(g, 'r', 'd', 7.6, 9, 8.6, 13);
  g.ell(4.6, 6.5, 1.1, 2.4, 'p');
  g.ell(7.5, 9.6, 1.8, 1.8, 'w'); // 하트
  g.ell(10.5, 9.6, 1.8, 1.8, 'w');
  g.poly([(5.8, 10.2), (12.2, 10.2), (9, 14.2)], 'w');
  _rrect(g, 1, 17, 17, 23.6, 1.6, 'w'); // 소매
  for (final x in [4, 8, 12]) {
    g.rect(x, 18, x + 1, 22, 'c');
  }
  return makeArt('m_mitten', '벙어리장갑', 'Mitten', {
    'r': '#EF4444',
    'd': '#B91C1C',
    'p': '#FCA5A5',
    'w': '#FFFFFF',
    'c': '#C9DDF2',
  }, g);
}

/// 실로폰 24×20
ArtSource _xylophone() {
  final g = Grid(24, 20);
  _line(g, 0.5, 10, 23.5, 11.5, 0.6, 'n'); // 받침대
  _line(g, 0.5, 17.5, 23.5, 16, 0.6, 'n');
  const cols = ['r', 'o', 'y', 'g', 'b'];
  for (var i = 0; i < 5; i++) {
    g.each(
      (x, y) =>
          x >= i * 5 && x < i * 5 + 4 && y >= 6 + i * 0.8 && y < 20 - i * 0.8,
      cols[i],
    );
  }
  _line(g, 4.5, 2.2, 14.5, 8, 0.6, 'n'); // 채
  _line(g, 19.5, 2.2, 9.5, 8, 0.6, 'n');
  g.ell(4.5, 2.2, 2.0, 2.0, 'r');
  g.ell(19.5, 2.2, 2.0, 2.0, 'b');
  return makeArt('m_xylophone', '실로폰', 'Xylophone', {
    'r': '#EF4444',
    'o': '#FB923C',
    'y': '#FDE047',
    'g': '#4ADE80',
    'b': '#3B82F6',
    'n': '#7A4A22',
  }, g);
}

/// 기타 24×24 — 비스듬히 (왼쪽 아래 몸통 → 오른쪽 위 머리)
ArtSource _guitar() {
  final g = Grid(24, 24);
  void r(bool Function(double u, double v) f, String ch) =>
      _rot(g, 12, 12, 45, f, ch);
  bool body(double u, double v) =>
      _in(u + 7, v, 6.0, 7.2) || _in(u + 0.6, v, 4.6, 5.4);
  r((u, v) => (u - 10.8).abs() <= 0.5 && v.abs() <= 3.3, 'k'); // 줄감개
  r((u, v) => (u - 12.8).abs() <= 0.5 && v.abs() <= 3.3, 'k');
  r((u, v) => (u - 11.5).abs() <= 2.2 && v.abs() <= 2.3, 'n'); // 머리
  r((u, v) => u >= 1 && u <= 10 && v.abs() <= 1.5, 'n'); // 목
  r(body, 'o');
  r((u, v) => body(u, v) && !body(u, v + 1.3), 'd');
  r((u, v) => _in(u + 7.5, v + 4.3, 2.4, 1.0), 'l');
  r((u, v) => u >= -9.5 && u <= 13 && v.abs() < 0.36, 'l'); // 줄
  r((u, v) => _in(u + 2.6, v, 2.1, 2.1), 'k'); // 울림구멍
  r((u, v) => (u + 9.5).abs() <= 0.75 && v.abs() <= 2.8, 'k');
  return makeArt('m_guitar', '기타', 'Guitar', {
    'o': '#F0A040',
    'd': '#C06A1C',
    'l': '#FFE9B8',
    'n': '#7A4A22',
    'k': '#3B2A1E',
  }, g);
}

/// 등대 20×24
ArtSource _lighthouse() {
  final g = Grid(20, 24);
  g.poly([(8, 4.5), (0, 1.4), (0, 8.2)], 'l'); // 불빛
  g.poly([(12, 4.5), (20, 1.4), (20, 8.2)], 'l');
  g.poly([(10, -0.2), (14.6, 3.2), (5.4, 3.2)], 'k'); // 지붕
  g.rect(7, 3, 12, 6, 'y');
  g.rect(5, 7, 14, 7, 'k');
  g.poly([(6.3, 8), (13.7, 8), (15.6, 21), (4.4, 21)], 'r'); // 탑
  g.recolor('r', 'w', (x, y) => ((y - 8) ~/ 3).isOdd);
  g.rect(9, 17, 10, 19, 'k');
  g.rect(9, 12, 10, 12, 'k');
  g.ell(10, 22.4, 9.7, 2.7, 'g'); // 바위
  return makeArt('m_lighthouse', '등대', 'Lighthouse', {
    'r': '#EF4444',
    'w': '#FFFFFF',
    'y': '#FDE047',
    'l': '#FFF6C2',
    'k': '#374151',
    'g': '#94A3B8',
  }, g);
}

/// 집 22×22
ArtSource _house() {
  final g = Grid(22, 22);
  g.rect(15, 2, 17, 7, 'd'); // 굴뚝
  g.rect(3, 10, 18, 20, 'c'); // 벽
  g.poly([(11, 0.4), (22, 10.6), (0, 10.6)], 'r'); // 지붕
  g.recolor('r', 'd', (x, y) => y >= 9);
  g.ell(11, 6.4, 1.7, 1.7, 'b');
  g.ell(11, 15, 2.0, 2.0, 'n'); // 문
  g.rect(9, 15, 12, 20, 'n');
  g.rect(4, 12, 6, 15, 'b'); // 창
  g.rect(15, 12, 17, 15, 'b');
  g.rect(1, 21, 20, 21, 'g'); // 잔디
  g.ell(2.2, 20.4, 2.0, 1.7, 'g');
  g.ell(19.8, 20.4, 2.0, 1.7, 'g');
  return makeArt('m_house', '집', 'House', {
    'r': '#EF4444',
    'd': '#A32A2A',
    'c': '#FFF1D6',
    'n': '#8B5A2B',
    'b': '#93C5FD',
    'g': '#4CAF50',
  }, g);
}

/// 선물 상자 22×22
ArtSource _giftBox() {
  final g = Grid(22, 22);
  g.ell(7, 4, 3.9, 2.9, 'y'); // 리본
  g.ell(15, 4, 3.9, 2.9, 'y');
  g.ell(7, 4, 1.7, 1.0, 'o');
  g.ell(15, 4, 1.7, 1.0, 'o');
  g.rect(2, 11, 19, 21, 'r'); // 상자
  g.rect(2, 11, 19, 11, 'd');
  g.rect(18, 12, 19, 21, 'd');
  _rrect(g, 1, 7, 21, 11, 1.0, 'r'); // 뚜껑
  g.rect(3, 8, 6, 8, 'l');
  g.rect(9, 7, 12, 21, 'y');
  g.rect(9, 11, 12, 11, 'o');
  g.rect(10, 3, 11, 6, 'o'); // 매듭
  return makeArt('m_gift_box', '선물 상자', 'Gift Box', {
    'r': '#EF4444',
    'd': '#B91C1C',
    'l': '#FCA5A5',
    'y': '#FDE047',
    'o': '#E0A106',
  }, g);
}

/// 왕관 24×20
ArtSource _crown() {
  final g = Grid(24, 20);
  g.poly([
    (2, 15),
    (1.2, 5),
    (7, 10.5),
    (12, 2.5),
    (17, 10.5),
    (22.8, 5),
    (22, 15),
  ], 'y');
  g.recolor('y', 'l', (x, y) => x >= 8 && x < 12 && y < 14);
  g.ell(1.9, 4.2, 1.7, 1.7, 'y');
  g.ell(12, 2.1, 1.9, 1.9, 'y');
  g.ell(22.1, 4.2, 1.7, 1.7, 'y');
  _rrect(g, 2, 14, 22, 19.6, 1.0, 'o'); // 띠
  g.rect(3, 14, 20, 14, 'y');
  g.ell(12, 17, 1.7, 1.7, 'r');
  g.ell(6.5, 17, 1.2, 1.2, 'b');
  g.ell(17.5, 17, 1.2, 1.2, 'b');
  return makeArt('m_crown', '왕관', 'Crown', {
    'y': '#FCD34D',
    'l': '#FFF1A8',
    'o': '#E0A106',
    'r': '#EF4444',
    'b': '#3B82F6',
  }, g);
}

/// 무지개 24×20 — 양 끝에 구름
ArtSource _rainbow() {
  final g = Grid(24, 20);
  const bands = [(11.8, 'r'), (9.8, 'y'), (7.8, 'g'), (5.8, 'b'), (3.8, '.')];
  for (final (r, ch) in bands) {
    g.each((x, y) => y < 14 && _in(x - 12, y - 12.8, r, r), ch);
  }
  g.ell(3.6, 16, 3.5, 3.3, 'w'); // 구름
  g.ell(7.8, 16.8, 3.2, 2.7, 'w');
  g.ell(5.6, 13.6, 2.9, 2.6, 'w');
  g.recolor('w', 'c', (x, y) => y >= 18);
  g.mirrorX();
  return makeArt('m_rainbow', '무지개', 'Rainbow', {
    'r': '#EF4444',
    'y': '#FDE047',
    'g': '#4ADE80',
    'b': '#3B82F6',
    'w': '#FFFFFF',
    'c': '#C9DDF2',
  }, g);
}

/// 눈사람 20×24
ArtSource _snowman() {
  final g = Grid(20, 24);
  _line(g, 4.5, 15.5, 0.8, 11, 0.6, 'n'); // 팔
  _line(g, 15.5, 15.5, 19.2, 11, 0.6, 'n');
  g.ell(10, 18, 7.3, 6.0, 'w'); // 몸
  _shade(g, 'w', 'c', 8.8, 17, 7.6, 6.4);
  g.ell(10, 9.5, 5.3, 4.9, 'w'); // 머리
  g.recolor(
    'w',
    'c',
    (x, y) => y < 13 && !_in(x + 0.5 - 9, y + 0.5 - 9, 5.6, 5.2),
  );
  g.rect(7, 0, 12, 3, 'k'); // 모자
  g.rect(7, 3, 12, 3, 'r');
  g.rect(5, 4, 14, 4, 'k');
  g.each((x, y) => _in(x - 10, y - 13.6, 5.8, 1.5), 'r'); // 목도리
  g.rect(12, 14, 13, 17, 'r');
  g.set(8, 8, 'k');
  g.set(11, 8, 'k');
  g.rect(9, 10, 11, 10, 'o');
  g.rect(9, 18, 10, 18, 'k');
  g.rect(9, 21, 10, 21, 'k');
  return makeArt('m_snowman', '눈사람', 'Snowman', {
    'w': '#FFFFFF',
    'c': '#C9DDF2',
    'k': '#2F343B',
    'r': '#EF4444',
    'o': '#FB923C',
    'n': '#7A4A22',
  }, g);
}

/// 랜턴 20×24
ArtSource _lantern() {
  final g = Grid(20, 24);
  _ring(g, 10, 7.6, 8.6, 7.2, 'd', (x, y) => y < 7.6); // 손잡이
  g.poly([(4, 7), (16, 7), (13, 3), (7, 3)], 't'); // 갓
  g.rect(9, 2, 10, 2, 'd');
  g.rect(1, 7, 18, 8, 't');
  _rrect(g, 3.4, 9, 16.6, 19, 3.4, 'l'); // 유리
  g.ell(5.8, 12.5, 0.9, 2.2, 'w');
  g.ell(10, 14.4, 2.4, 3.3, 'o'); // 불꽃
  g.ell(10, 15.4, 1.2, 1.9, 'y');
  _rrect(g, 2, 19, 18, 24, 1.6, 't'); // 받침
  g.recolor('t', 'd', (x, y) => y >= 22);
  return makeArt('m_lantern', '랜턴', 'Lantern', {
    't': '#2DB5A8',
    'd': '#1C7F78',
    'l': '#FFF3B0',
    'w': '#FFFFFF',
    'o': '#FB923C',
    'y': '#FDE047',
  }, g);
}

/// 종 22×22
ArtSource _bell() {
  final g = Grid(22, 22);
  g.ell(11, 20.4, 2.1, 1.6, 'n'); // 추
  g.ell(11, 9.4, 5.7, 5.7, 'y');
  g.poly([
    (5.3, 9.4),
    (16.7, 9.4),
    (18, 14),
    (20.6, 18),
    (1.4, 18),
    (4, 14),
  ], 'y');
  _shade(g, 'y', 'o', 9.2, 10, 8.2, 13);
  g.ell(7.4, 9.5, 1.1, 3.0, 'l');
  _rrect(g, 1, 17, 21, 19.6, 1.2, 'o'); // 밑단
  g.ell(8.2, 2.8, 2.7, 1.9, 'r'); // 리본
  g.ell(13.8, 2.8, 2.7, 1.9, 'r');
  g.rect(10, 2, 11, 4, 'n');
  return makeArt('m_bell', '종', 'Bell', {
    'y': '#FCD34D',
    'o': '#E0A106',
    'l': '#FFF6C2',
    'r': '#EF4444',
    'n': '#8E2A24',
  }, g);
}

/// 닻 23×24
ArtSource _anchor() {
  final g = Grid(23, 24);
  _ring(g, 11.5, 12, 11.2, 7.4, 'n', (x, y) => y >= 14.5); // 팔
  _ring(g, 11.5, 12, 11.2, 10.2, 'k', (x, y) => y >= 14.5);
  g.poly([(-0.6, 16.2), (2.2, 9.4), (6.6, 16.2)], 'n'); // 갈고리
  g.poly([(23.6, 16.2), (20.8, 9.4), (16.4, 16.2)], 'n');
  _ring(g, 11.5, 3.7, 3.6, 1.5, 'n'); // 고리
  g.rect(10, 6, 12, 22, 'n'); // 기둥
  g.rect(10, 7, 10, 20, 's');
  _rrect(g, 4.5, 8, 18.5, 11, 1.5, 'n'); // 가로대
  g.rect(6, 8, 16, 8, 's');
  return makeArt('m_anchor', '닻', 'Anchor', {
    'n': '#3B5B92',
    's': '#8FB1E3',
    'k': '#24395E',
  }, g);
}

/// 연 23×24
ArtSource _kite() {
  final g = Grid(23, 24);
  g.poly([(11.5, 0.3), (22.8, 7.8), (11.5, 19.4), (0.2, 7.8)], 'r');
  g.recolor('r', 'y', (x, y) => x >= 12 && y < 8);
  g.recolor('r', 'b', (x, y) => x < 11 && y >= 8);
  g.recolor('r', 'g', (x, y) => x >= 12 && y >= 8);
  g.recolor('r', 'w', (x, y) => x == 11 || y == 7);
  g.recolor('y', 'w', (x, y) => y == 7);
  _line(g, 11.5, 19.2, 13.5, 20.6, 0.75, 'n'); // 꼬리
  _line(g, 13.5, 20.6, 10.5, 22.2, 0.75, 'n');
  _line(g, 10.5, 22.2, 12.5, 23.6, 0.75, 'n');
  g.ell(15.4, 20.5, 2.1, 1.4, 'r');
  g.ell(8.4, 22.4, 2.1, 1.4, 'y');
  return makeArt('m_kite', '연', 'Kite', {
    'r': '#EF4444',
    'y': '#FDE047',
    'b': '#3B82F6',
    'g': '#4ADE80',
    'w': '#FFFFFF',
    'n': '#7A4A22',
  }, g);
}

/// 북 22×22
ArtSource _drum() {
  final g = Grid(22, 22);
  double arc(double x, double ry) =>
      ry * math.sqrt(math.max(0, 1 - math.pow((x - 11) / 9.6, 2)));
  g.each((x, y) => (x - 11).abs() <= 9.6 && y >= 8 && y <= 18, 'r'); // 몸통
  g.ell(11, 18, 9.6, 3.5, 'r');
  g.recolor('r', 'd', (x, y) => x >= 17);
  g.each(
    (x, y) => _in(x - 11, y - 18, 9.6, 3.5) && !_in(x - 11, y - 16, 9.6, 3.5),
    'y',
  ); // 아래 테
  g.each((x, y) {
    if ((x - 11).abs() > 9.6) return false;
    final t = ((x - 1.4) / 3.2) % 2; // 지그재그 끈
    final zig = 11.6 + arc(x, 3.5) + 3.6 * (t < 1 ? t : 2 - t);
    return (y - zig).abs() <= 0.8;
  }, 'c');
  g.ell(11, 9.8, 9.6, 3.6, 'y'); // 위 테
  g.ell(11, 8, 9.6, 3.6, 'y');
  g.ell(11, 7.8, 8.4, 2.7, 'c');
  _line(g, 3, 1.3, 12.5, 7.6, 0.7, 'n'); // 채
  _line(g, 19, 1.3, 9.5, 7.6, 0.7, 'n');
  g.ell(3, 1.4, 1.4, 1.4, 'n');
  g.ell(19, 1.4, 1.4, 1.4, 'n');
  return makeArt('m_drum', '북', 'Drum', {
    'r': '#EF4444',
    'd': '#B91C1C',
    'y': '#FCD34D',
    'c': '#FFF6E0',
    'n': '#7A4A22',
  }, g);
}

List<ArtSource> midArtsC() => [
  _trumpet(),
  _vase(),
  _moon(),
  _umbrella(),
  _bicycle(),
  _train(),
  _rocket(),
  _car(),
  _hotAirBalloon(),
  _submarine(),
  _sailboat(),
  _tractor(),
  _teapot(),
  _beachBall(),
  _mitten(),
  _xylophone(),
  _guitar(),
  _lighthouse(),
  _house(),
  _giftBox(),
  _crown(),
  _rainbow(),
  _snowman(),
  _lantern(),
  _bell(),
  _anchor(),
  _kite(),
  _drum(),
];
