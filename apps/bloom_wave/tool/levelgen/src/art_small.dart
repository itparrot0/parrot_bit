// 입문 해상도 그림 (2026-12-01). 이름은 s_ 로 시작한다.
// 튜토리얼(7~9칸)과 6스테이지부터의 중간 해상도 그림(m_, 20~24칸) 사이가 너무 크게 뛰어서,
// 그 사이를 잇는 한 변 11~17칸 그림 20장을 6 ~ [smallTo] 스테이지에 쓴다 (make_config.dart).
// 그리는 규칙: 한 변 11~17칸, 칠한 칸 50~200개, 색 2~6개, 배경은 비운다('.'). 기존 그림과 겹치지 않는 소재로
import 'dart:math' as math;

import 'art_gen.dart';
import 'art_source.dart';

/// 굵은 선 (양 끝이 둥근 캡슐). r 은 반지름
void _seg(Grid g, double x0, double y0, double x1, double y1, double r, String ch) =>
    g.each((x, y) {
      final dx = x1 - x0, dy = y1 - y0;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (((x - x0) * dx + (y - y0) * dy) / len2).clamp(0.0, 1.0);
      final px = x - x0 - t * dx, py = y - y0 - t * dy;
      return px * px + py * py <= r * r;
    }, ch);

bool _inEll(double x, double y, double cx, double cy, double rx, double ry) {
  final dx = (x - cx) / rx, dy = (y - cy) / ry;
  return dx * dx + dy * dy <= 1;
}

ArtSource _cookie() {
  final g = Grid(11, 11);
  g.ell(5.5, 5.5, 5.3, 5.3, 'c');
  g.recolor('c', 'e', (x, y) => !_inEll(x + 0.5, y + 0.5, 5.5, 5.5, 4.2, 4.2)); // 노릇한 가장자리
  g.recolor('c', 'l', (x, y) => _inEll(x + 0.5, y + 0.5, 4.4, 4.2, 2.2, 1.8)); // 밝은 면
  for (final (x, y) in [(3, 2), (7, 2), (5, 4), (2, 6), (8, 5), (4, 8), (7, 8)]) {
    g.set(x, y, 'k');
  }
  return makeArt('s_cookie', '쿠키', 'Cookie', {
    'c': '#D9A05B',
    'e': '#A8692E',
    'l': '#F0C987',
    'k': '#5B3A1E',
  }, g);
}

ArtSource _leaf() {
  final g = Grid(11, 13);
  const a = math.pi / 4; // 긴 축이 왼쪽 아래 → 오른쪽 위
  g.each((x, y) {
    final dx = x - 6.0, dy = y - 5.8;
    final u = dx * math.cos(a) - dy * math.sin(a);
    final v = dx * math.sin(a) + dy * math.cos(a);
    return (u / 6.6) * (u / 6.6) + (v / 3.4) * (v / 3.4) <= 1;
  }, 'g');
  _seg(g, 2.6, 9.6, 9.4, 2.4, 0.45, 'd'); // 잎맥
  _seg(g, 0.8, 12.4, 2.8, 9.8, 0.5, 'd'); // 꼭지
  return makeArt('s_leaf', '나뭇잎', 'Leaf', {'g': '#5DB04A', 'd': '#2F6B2A'}, g);
}

ArtSource _friedEgg() {
  final g = Grid(12, 11);
  g.ell(6, 5.6, 5.6, 4.4, 'w');
  g.ell(3.2, 7.2, 2.8, 2.6, 'w');
  g.ell(9, 3.6, 2.8, 2.4, 'w');
  g.ell(6.2, 5.2, 2.3, 2.3, 'y');
  return makeArt('s_fried_egg', '달걀프라이', 'Fried Egg', {'w': '#F4F1E8', 'y': '#F2B01E'}, g);
}

ArtSource _balloon() {
  final g = Grid(11, 15);
  g.ell(5.5, 5.8, 5.1, 5.7, 'r');
  g.recolor('r', 'd', (x, y) => !_inEll(x + 0.5, y + 0.5, 4.6, 5.0, 4.6, 5.4)); // 오른쪽 아래 그늘
  g.ell(3.6, 3.6, 1.2, 1.8, 'l');
  g.poly([(4.4, 12.4), (6.6, 12.4), (5.5, 11)], 'd'); // 매듭
  _seg(g, 5.5, 12.6, 6.6, 15, 0.45, 'k'); // 끈
  return makeArt('s_balloon', '풍선', 'Balloon', {
    'r': '#E5484D',
    'd': '#A8323A',
    'l': '#FF9A9E',
    'k': '#9AA3AD',
  }, g);
}

ArtSource _key() {
  final g = Grid(14, 9);
  g.ell(3.6, 4.5, 3.4, 3.4, 'y');
  g.ell(3.6, 4.5, 1.3, 1.3, '.');
  g.rect(6, 4, 13, 5, 'y');
  g.rect(10, 6, 10, 7, 'y');
  g.rect(12, 6, 12, 7, 'y');
  g.recolor('y', 'd', (x, y) => y >= 5 && (x >= 6 || y >= 6)); // 아래쪽 그늘
  return makeArt('s_key', '열쇠', 'Key', {'y': '#F2C230', 'd': '#B8860B'}, g);
}

ArtSource _mug() {
  final g = Grid(13, 12);
  g.rect(1, 2, 9, 11, 'w');
  g.set(1, 11, '.');
  g.set(9, 11, '.');
  g.each(
    (x, y) => x >= 9.5 && _inEll(x, y, 10.2, 6.6, 2.6, 3.0) && !_inEll(x, y, 10.2, 6.6, 1.2, 1.6),
    'w',
  ); // 손잡이
  g.rect(2, 2, 8, 2, 'b'); // 커피
  g.rect(1, 6, 9, 7, 'r'); // 띠
  for (final (x, y) in [(3, 0), (4, 1), (6, 0), (7, 1)]) {
    g.set(x, y, 's'); // 김
  }
  return makeArt('s_mug', '머그컵', 'Mug', {
    'w': '#EDEDED',
    'b': '#6B3E26',
    'r': '#3E63DD',
    's': '#B9C4CC',
  }, g);
}

ArtSource _sock() {
  final g = Grid(12, 14);
  g.rect(3, 0, 8, 9, 'r');
  g.ell(7.4, 11.2, 4.3, 2.6, 'r');
  g.rect(3, 9, 6, 12, 'r');
  g.rect(3, 0, 8, 1, 'w'); // 목
  g.rect(3, 4, 8, 4, 'w'); // 줄무늬
  g.rect(3, 6, 8, 6, 'w');
  g.recolor('r', 'd', (x, y) => _inEll(x + 0.5, y + 0.5, 3.4, 12, 1.8, 1.8)); // 뒤꿈치
  g.recolor('r', 'd', (x, y) => x >= 10); // 발가락
  return makeArt('s_sock', '양말', 'Sock', {'r': '#E5484D', 'w': '#F5F5F5', 'd': '#9C2B2F'}, g);
}

ArtSource _avocado() {
  final g = Grid(12, 15);
  g.ell(6, 10, 5.4, 4.7, 'd');
  g.ell(6, 5, 3.7, 4.4, 'd');
  g.ell(6, 10.2, 4.2, 3.6, 'l');
  g.ell(6, 5.6, 2.6, 3.4, 'l');
  g.ell(6, 10, 2.2, 2.3, 'b'); // 씨
  return makeArt('s_avocado', '아보카도', 'Avocado', {'d': '#3B6E2A', 'l': '#CFE38A', 'b': '#8A5A2B'}, g);
}

ArtSource _candle() {
  final g = Grid(11, 15);
  g.rect(3, 6, 7, 13, 'w');
  g.set(3, 7, 'w');
  g.set(2, 7, 'w'); // 촛농
  g.set(7, 8, 'w');
  g.set(8, 8, 'w');
  g.ell(5.5, 3.2, 1.7, 2.8, 'o');
  g.ell(5.5, 4.0, 0.8, 1.4, 'y');
  g.rect(0, 13, 10, 14, 'g'); // 받침
  g.set(0, 13, '.');
  g.set(10, 13, '.');
  return makeArt('s_candle', '양초', 'Candle', {
    'w': '#F3E9D2',
    'o': '#F28C28',
    'y': '#FFE066',
    'g': '#A0A7B0',
  }, g);
}

ArtSource _crab() {
  final g = Grid(15, 12);
  g.ell(7.5, 7.2, 5.2, 3.2, 'r');
  g.ell(2.2, 2.8, 1.9, 1.9, 'r'); // 집게
  g.set(2, 1, '.');
  g.set(2, 2, '.');
  _seg(g, 2.8, 4.2, 4.6, 6.2, 0.6, 'r');
  _seg(g, 3.4, 8.4, 0.8, 10.6, 0.5, 'r'); // 다리
  _seg(g, 4.6, 9.4, 2.8, 11.6, 0.5, 'r');
  g.set(6, 3, 'r'); // 눈자루
  g.set(6, 2, 'k');
  g.ell(7.5, 6.2, 3.2, 1.3, 'l');
  g.mirrorX();
  g.set(7, 8, 'k'); // 입
  return makeArt('s_crab', '게', 'Crab', {'r': '#E5533D', 'l': '#FF8A70', 'k': '#2B2B2B'}, g);
}

ArtSource _paperPlane() {
  final g = Grid(15, 12);
  g.poly([(0, 6), (15, 0), (6.5, 8.2)], 'w');
  g.poly([(6.5, 8.2), (15, 0), (8.5, 11.5)], 'b');
  g.poly([(4.6, 8.4), (6.8, 7.8), (5.4, 11.4)], 'd');
  return makeArt('s_paper_plane', '종이비행기', 'Paper Plane', {
    'w': '#F7F9FC',
    'b': '#9EC9F0',
    'd': '#5A8FC4',
  }, g);
}

ArtSource _book() {
  final g = Grid(14, 13);
  g.poly([(0, 3), (7, 4), (14, 3), (14, 13), (7, 13), (0, 13)], 'r'); // 표지
  g.poly([(0.5, 2), (6.8, 3), (6.8, 12), (0.5, 11.4)], 'w');
  g.poly([(7.2, 3), (13.5, 2), (13.5, 11.4), (7.2, 12)], 'w');
  for (final y in [5, 7, 9]) {
    g.rect(1, y, 5, y, 'g');
    g.rect(9, y, 12, y, 'g');
  }
  _seg(g, 7, 3.6, 7, 12.6, 0.5, 'd');
  return makeArt('s_book', '책', 'Book', {
    'w': '#FAF6EA',
    'r': '#C0392B',
    'g': '#B7B0A0',
    'd': '#7A2418',
  }, g);
}

ArtSource _rainBoot() {
  final g = Grid(13, 15);
  g.rect(2, 0, 8, 12, 'y');
  g.ell(7.4, 11.4, 5.4, 2.6, 'y');
  g.rect(1, 13, 12, 14, 'd'); // 밑창
  g.set(12, 13, '.');
  g.rect(2, 0, 8, 1, 'd'); // 입구
  _seg(g, 3.6, 2.6, 3.6, 9.6, 0.45, 'l'); // 반짝임
  return makeArt('s_rain_boot', '장화', 'Rain Boot', {'y': '#F2C230', 'd': '#7A5A10', 'l': '#FFE48A'}, g);
}

ArtSource _sheep() {
  final g = Grid(15, 14);
  for (final (cx, cy, rx, ry) in [
    (8.2, 6.6, 5.6, 3.6),
    (5.0, 5.0, 2.6, 2.6),
    (11.4, 5.0, 2.6, 2.6),
    (5.0, 8.4, 2.6, 2.4),
    (11.4, 8.4, 2.6, 2.4),
    (8.2, 3.8, 3.0, 2.2),
  ]) {
    g.ell(cx, cy, rx, ry, 'w');
  }
  g.recolor('w', 'g', (x, y) => y >= 9); // 아래쪽 그늘
  for (final x in [5, 7, 10, 12]) {
    g.rect(x, 11, x, 13, 'k'); // 다리
  }
  g.ell(2.6, 6.6, 2.0, 2.4, 'k'); // 얼굴
  g.ell(1.0, 4.8, 1.1, 0.8, 'k'); // 귀
  g.set(2, 6, 'w'); // 눈
  return makeArt('s_sheep', '양', 'Sheep', {'w': '#F2EFE8', 'g': '#C9C3B6', 'k': '#3A3A3A'}, g);
}

ArtSource _sparrow() {
  final g = Grid(15, 14);
  g.poly([(3, 7), (0, 4.6), (0, 7.6), (3.4, 9.6)], 'd'); // 꼬리
  g.ell(7.2, 8.2, 5.0, 3.6, 'b');
  g.ell(10.6, 4.8, 2.9, 2.7, 'b');
  g.ell(7.8, 9.8, 3.6, 2.0, 'l'); // 배
  g.ell(10.6, 3.4, 2.5, 1.4, 'd'); // 머리 깃
  g.ell(6.2, 7.4, 3.1, 1.8, 'd'); // 날개
  g.poly([(13, 4.4), (15, 5.3), (13, 6.2)], 'o'); // 부리
  g.set(11, 4, 'k');
  for (final x in [6, 9]) {
    g.rect(x, 12, x, 13, 'o'); // 다리
  }
  return makeArt('s_sparrow', '참새', 'Sparrow', {
    'b': '#9A6B3F',
    'l': '#E9D2A8',
    'd': '#5C3B22',
    'o': '#E8A33A',
    'k': '#1F1F1F',
  }, g);
}

ArtSource _bus() {
  final g = Grid(16, 13);
  g.rect(0, 1, 15, 10, 'y');
  for (final (x, y) in [(0, 1), (15, 1), (0, 10), (15, 10)]) {
    g.set(x, y, '.');
  }
  for (final x0 in [1, 6, 11]) {
    g.rect(x0, 3, x0 + 3, 5, 'c'); // 창문
  }
  g.rect(0, 7, 15, 7, 'd'); // 띠
  g.ell(3.6, 11, 1.9, 1.9, 'k'); // 바퀴
  g.ell(12.4, 11, 1.9, 1.9, 'k');
  g.set(3, 11, 'h');
  g.set(12, 11, 'h');
  return makeArt('s_bus', '버스', 'Bus', {
    'y': '#F2C230',
    'c': '#9ED8F0',
    'd': '#C98A1A',
    'k': '#2B2B2B',
    'h': '#9A9A9A',
  }, g);
}

ArtSource _deskLamp() {
  final g = Grid(15, 16);
  g.rect(1, 14, 9, 15, 'g'); // 받침
  g.set(1, 14, '.');
  g.set(9, 14, '.');
  _seg(g, 5, 14, 3, 8, 0.6, 'd'); // 팔
  _seg(g, 3, 8, 8.4, 3.6, 0.6, 'd');
  g.ell(3, 8, 1.0, 1.0, 'd');
  g.poly([(7, 1.4), (10.4, 0), (14.8, 5.4), (12, 7.2)], 'r'); // 갓
  g.ell(12.2, 7.0, 1.4, 1.0, 'y'); // 전구
  return makeArt('s_desk_lamp', '스탠드', 'Desk Lamp', {
    'g': '#596270',
    'd': '#8A94A3',
    'r': '#2F9E72',
    'y': '#FFE066',
  }, g);
}

ArtSource _tent() {
  final g = Grid(16, 15);
  g.poly([(8, 1.5), (15.8, 14), (0.2, 14)], 'o');
  g.poly([(8, 1.5), (15.8, 14), (8, 14)], 'd'); // 그늘진 면
  g.poly([(8, 6), (11.2, 14), (4.8, 14)], 'k'); // 입구
  g.set(8, 0, 'r'); // 깃발
  g.set(9, 0, 'r');
  g.set(8, 1, 'r');
  g.set(10, 0, 'r');
  g.rect(0, 14, 15, 14, 'g'); // 풀밭
  return makeArt('s_tent', '텐트', 'Tent', {
    'o': '#F28C28',
    'd': '#C0631A',
    'k': '#5A3010',
    'r': '#E5484D',
    'g': '#46A758',
  }, g);
}

ArtSource _hedgehog() {
  final g = Grid(17, 15);
  g.ell(9, 10.6, 6.6, 3.0, 'l'); // 몸 아래
  g.each((x, y) {
    final dx = (x - 7.6) / 7.4, dy = (y - 10.0) / 6.6;
    final r = math.sqrt(dx * dx + dy * dy);
    final a = math.atan2(dy, dx);
    return y < 10.6 && x < 13 && r <= 0.8 + 0.2 * (math.sin(a * 9) + 1) / 2;
  }, 'b'); // 가시
  g.ell(13.4, 10.2, 3.2, 2.5, 'l'); // 얼굴
  g.ell(16.3, 10.4, 0.7, 0.7, 'k'); // 코
  g.set(14, 9, 'k');
  for (final x in [5, 11]) {
    g.rect(x, 13, x + 1, 14, 'd'); // 발
  }
  return makeArt('s_hedgehog', '고슴도치', 'Hedgehog', {
    'b': '#6B4A2F',
    'l': '#D9B48A',
    'k': '#1F1F1F',
    'd': '#8A6A4A',
  }, g);
}

ArtSource _windmill() {
  final g = Grid(16, 17);
  g.poly([(5.6, 6), (10.4, 6), (12, 16), (4, 16)], 'w');
  g.poly([(5, 6.6), (8, 2.8), (11, 6.6)], 'r'); // 지붕
  g.rect(7, 13, 8, 16, 'd'); // 문
  g.ell(8, 9.6, 1.0, 1.0, 'c'); // 창
  for (final (x, y) in [(1.0, 0.4), (15.0, 0.4), (1.4, 10.4), (14.6, 10.4)]) {
    _seg(g, 8, 5, x, y, 0.75, 'b'); // 날개
  }
  g.ell(8, 5, 1.1, 1.1, 'd'); // 축
  g.rect(2, 16, 13, 16, 'g');
  g.rect(7, 16, 8, 16, 'd');
  return makeArt('s_windmill', '네덜란드 풍차', 'Dutch Windmill', {
    'w': '#EDE3CF',
    'r': '#C0392B',
    'd': '#6B3E26',
    'c': '#9ED8F0',
    'b': '#B9864A',
    'g': '#46A758',
  }, g);
}

List<ArtSource> smallArts() => [
  _cookie(),
  _leaf(),
  _friedEgg(),
  _balloon(),
  _key(),
  _mug(),
  _sock(),
  _avocado(),
  _candle(),
  _crab(),
  _paperPlane(),
  _book(),
  _rainBoot(),
  _sheep(),
  _sparrow(),
  _bus(),
  _deskLamp(),
  _tent(),
  _hedgehog(),
  _windmill(),
];
