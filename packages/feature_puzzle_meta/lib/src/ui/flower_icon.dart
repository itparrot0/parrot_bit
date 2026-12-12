// 꽃 아이콘 8종 (2026-12-12, 임시 그림): 색과 모양이 모두 달라 색을 못 가려도 구분된다.
// bloom_triple 타일과 sort_for_what 화분이 함께 쓴다. 전용 그림이 오면 이 파일만 바꾼다.
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum _Shape { round, daisy, four, tulip, star, six, bell }

class _Flower {
  const _Flower(this.color, this.shape);
  final Color color;
  final _Shape shape;
}

const _flowers = [
  _Flower(Color(0xFFE8424F), _Shape.round),
  _Flower(Color(0xFFF7C22E), _Shape.daisy),
  _Flower(Color(0xFF8F5FE0), _Shape.four),
  _Flower(Color(0xFFFF7FAE), _Shape.tulip),
  _Flower(Color(0xFF3D8DE0), _Shape.star),
  _Flower(Color(0xFFF27F1B), _Shape.six),
  _Flower(Color(0xFFFFFFFF), _Shape.daisy),
  _Flower(Color(0xFF2FB59A), _Shape.bell),
];

/// 꽃 종류 수
const flowerKinds = 8;

/// 꽃 [kind]의 대표 색
Color flowerColor(int kind) => _flowers[kind % flowerKinds].color;

/// (cx, cy) 를 가운데로 반지름 r 인 꽃 [kind] 를 그린다
void paintFlower(Canvas canvas, int kind, Offset c, double r, {double opacity = 1}) {
  final f = _flowers[kind % flowerKinds];
  Color a(Color col) => col.withValues(alpha: col.a * opacity);
  final fill = Paint()..color = a(f.color);
  final edge = Paint()
    ..color = a(const Color(0x59000000))
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, r * 0.05);

  void petals(int n, double d, double rad, double tan) {
    for (var k = 0; k < n; k++) {
      final ang = k * 2 * math.pi / n - math.pi / 2;
      canvas.save();
      canvas.translate(c.dx + math.cos(ang) * d, c.dy + math.sin(ang) * d);
      canvas.rotate(ang);
      final rect = Rect.fromCenter(center: Offset.zero, width: rad * 2, height: tan * 2);
      canvas.drawOval(rect, fill);
      canvas.drawOval(rect, edge);
      canvas.restore();
    }
  }

  void middle(double q, Color col) {
    canvas.drawCircle(c, q, Paint()..color = a(col));
    canvas.drawCircle(c, q, edge);
  }

  switch (f.shape) {
    case _Shape.round:
      petals(5, r * 0.48, r * 0.42, r * 0.4);
      middle(r * 0.3, const Color(0xFFFFD84A));
    case _Shape.daisy:
      petals(12, r * 0.55, r * 0.42, r * 0.13);
      middle(
        r * 0.3,
        f.color == const Color(0xFFFFFFFF)
            ? const Color(0xFFF7C22E)
            : const Color(0xFF8A5A1C),
      );
    case _Shape.four:
      petals(4, r * 0.48, r * 0.5, r * 0.36);
      middle(r * 0.22, const Color(0xFFFFF3B0));
    case _Shape.six:
      petals(6, r * 0.5, r * 0.44, r * 0.26);
      middle(r * 0.26, const Color(0xFFFFE27A));
    case _Shape.tulip:
      final p = Path()
        ..moveTo(c.dx - r * 0.62, c.dy - r * 0.55)
        ..lineTo(c.dx - r * 0.3, c.dy - r * 0.18)
        ..lineTo(c.dx, c.dy - r * 0.68)
        ..lineTo(c.dx + r * 0.3, c.dy - r * 0.18)
        ..lineTo(c.dx + r * 0.62, c.dy - r * 0.55)
        ..quadraticBezierTo(c.dx + r * 0.7, c.dy + r * 0.6, c.dx, c.dy + r * 0.65)
        ..quadraticBezierTo(c.dx - r * 0.7, c.dy + r * 0.6, c.dx - r * 0.62, c.dy - r * 0.55)
        ..close();
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
    case _Shape.star:
      final p = Path();
      for (var k = 0; k < 10; k++) {
        final ang = k * math.pi / 5 - math.pi / 2;
        final q = k.isOdd ? r * 0.4 : r * 0.85;
        final o = Offset(c.dx + math.cos(ang) * q, c.dy + math.sin(ang) * q);
        k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      p.close();
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
      middle(r * 0.2, Colors.white);
    case _Shape.bell:
      final top = c.dy - r * 0.05, bot = c.dy + r * 0.35;
      final p = Path()
        ..moveTo(c.dx - r * 0.62, bot)
        ..lineTo(c.dx - r * 0.62, top)
        ..arcTo(
          Rect.fromCircle(center: Offset(c.dx, top), radius: r * 0.62),
          math.pi,
          math.pi,
          false,
        )
        ..lineTo(c.dx + r * 0.62, bot);
      for (var k = 0; k < 3; k++) {
        final cx = c.dx + r * 0.41 - k * r * 0.41;
        p.arcTo(
          Rect.fromCircle(center: Offset(cx, bot), radius: r * 0.205),
          0,
          math.pi,
          false,
        );
      }
      p.close();
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(c.dx - r * 0.25, c.dy - r * 0.25),
          width: r * 0.24,
          height: r * 0.4,
        ),
        Paint()..color = a(const Color(0x88FFFFFF)),
      );
  }
}

/// 위젯으로 쓰는 꽃 하나 (홈 그림 등)
class FlowerIcon extends StatelessWidget {
  const FlowerIcon(this.kind, {super.key, this.size = 100});
  final int kind;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FlowerPainter(kind),
  );
}

class _FlowerPainter extends CustomPainter {
  _FlowerPainter(this.kind);
  final int kind;

  @override
  void paint(Canvas canvas, Size size) => paintFlower(
    canvas,
    kind,
    size.center(Offset.zero),
    size.shortestSide / 2,
  );

  @override
  bool shouldRepaint(_FlowerPainter old) => old.kind != kind;
}
