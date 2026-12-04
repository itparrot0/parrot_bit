// 꽃 스킨 모양. 스킨마다 128×128 상자 안의 경로(Path) 하나를 처음 한 번만 만들어 두고 재사용한다 —
// 게임 보드는 개화 칸마다 drawPath 한 번만 부르므로 어떤 스킨을 써도 그리는 비용이 같다 (성능 영향 없음).
// 스킨 카드(상점·뽑기)는 같은 경로를 크게 그리고 2×2 퍼즐 조각으로 나눠 보여 준다.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

const double _s = 128;
const Offset _c = Offset(64, 64);

Path _circles(List<(Offset, double)> cs) {
  final p = Path();
  for (final (o, r) in cs) {
    p.addOval(Rect.fromCircle(center: o, radius: r));
  }
  return p;
}

Path _union(Iterable<Path> ps) {
  Path? out;
  for (final p in ps) {
    out = out == null ? p : Path.combine(PathOperation.union, out, p);
  }
  return out ?? Path();
}

/// 종 하나: 둥근 머리 + 아래로 벌어진 치마 (꼭대기 = top)
Path _bell(Offset top, double r) {
  final c = top + Offset(0, r);
  return _union([
    _circles([(c, r)]),
    Path()
      ..moveTo(c.dx - r, c.dy)
      ..lineTo(c.dx - r * 1.45, c.dy + r * 1.05)
      ..quadraticBezierTo(c.dx, c.dy + r * 0.7, c.dx + r * 1.45, c.dy + r * 1.05)
      ..lineTo(c.dx + r, c.dy)
      ..close(),
  ]);
}

Path _build(String id) {
  switch (id) {
    case 'lily':
      // 은방울꽃: 아치 모양 꽃대에 종 세 개가 매달린다
      final arch = Path.combine(
        PathOperation.intersect,
        Path.combine(
          PathOperation.difference,
          _circles([(const Offset(64, 78), 46)]),
          _circles([(const Offset(64, 78), 40)]),
        ),
        Path()..addRect(const Rect.fromLTRB(0, 0, 128, 66)),
      );
      return _union([
        arch,
        Path()..addRect(const Rect.fromLTWH(97, 62, 7, 54)), // 꽃대 (오른쪽으로 내려온다)
        _bell(const Offset(24, 60), 12),
        _bell(const Offset(52, 38), 13),
        _bell(const Offset(84, 40), 12),
      ]);
    case 'forgetmenot':
      // 물망초: 동그란 꽃잎 다섯 장 + 가운데 고리
      final petals = _circles([
        for (var i = 0; i < 5; i++)
          (
            Offset(
              64 + math.cos(-math.pi / 2 + i * 2 * math.pi / 5) * 30,
              64 + math.sin(-math.pi / 2 + i * 2 * math.pi / 5) * 30,
            ),
            24,
          ),
      ]);
      return _union([
        Path.combine(
          PathOperation.difference,
          _union([petals, _circles([(_c, 20)])]),
          _circles([(_c, 13)]),
        ),
        _circles([(_c, 6)]),
      ]);
    case 'camellia':
      // 동백: 둥근 꽃잎 여섯 장이 겹친 꽃송이 + 안쪽 꽃잎 테두리 + 가운데 꽃술
      final outer = _circles([
        for (var i = 0; i < 6; i++)
          (
            Offset(
              64 + math.cos(-math.pi / 2 + i * math.pi / 3) * 32,
              64 + math.sin(-math.pi / 2 + i * math.pi / 3) * 32,
            ),
            22,
          ),
        (_c, 34),
      ]);
      return _union([
        Path.combine(
          PathOperation.difference,
          outer,
          Path.combine(
            PathOperation.difference,
            _circles([(_c, 24)]),
            _circles([(_c, 20)]),
          ),
        ),
        _circles([(_c, 9)]),
      ]);
    case 'tulip':
      return _union([
        Path()
          ..moveTo(32, 46)
          ..lineTo(36, 22)
          ..lineTo(50, 40)
          ..lineTo(64, 18)
          ..lineTo(78, 40)
          ..lineTo(92, 22)
          ..lineTo(96, 46)
          ..quadraticBezierTo(96, 92, 64, 96)
          ..quadraticBezierTo(32, 92, 32, 46)
          ..close(),
        Path()..addRect(const Rect.fromLTWH(60, 94, 8, 18)),
      ]);
    default: // 모르는 스킨: 동그란 꽃잎 다섯 장 + 가운데
      return _circles([
        for (var i = 0; i < 5; i++)
          (
            Offset(
              64 + math.cos(-math.pi / 2 + i * 2 * math.pi / 5) * 26,
              64 + math.sin(-math.pi / 2 + i * 2 * math.pi / 5) * 26,
            ),
            22,
          ),
        (_c, 16),
      ]);
  }
}

final Map<String, Path> _cache = {};

/// 스킨의 꽃 경로 (128 상자 좌표). 처음 한 번만 만든다
Path skinPath(String id) => _cache.putIfAbsent(id, () => _build(id));

/// 꽃 하나를 (중심 c, 한 변 size) 에 그린다
void drawSkinGlyph(
  Canvas canvas,
  Offset c,
  double size,
  Color color,
  String skinId,
) {
  canvas.save();
  canvas.translate(c.dx - size / 2, c.dy - size / 2);
  canvas.scale(size / _s);
  canvas.drawPath(skinPath(skinId), Paint()..color = color);
  canvas.restore();
}

/// 2D 회전만 필요한 작은 4×4 행렬 (Path.transform 용)
class Matrix4Lite {
  Matrix4Lite._(this.storage);
  final Float64List storage;

  factory Matrix4Lite.rotation(double a, Offset pivot) {
    final c = math.cos(a), s = math.sin(a);
    final tx = pivot.dx - c * pivot.dx + s * pivot.dy;
    final ty = pivot.dy - s * pivot.dx - c * pivot.dy;
    return Matrix4Lite._(
      Float64List.fromList([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]),
    );
  }
}
