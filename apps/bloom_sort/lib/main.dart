// Bloom Sort — 화분 사이로 꽃을 옮겨 같은 꽃끼리 한 화분에 모으는 퍼즐.
// 하트·골드·아이템·상점·광고·결제·설정은 packages/feature_puzzle_meta, 규칙·생성기는 lib/domain/sort.dart.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import 'screens/sort_screen.dart';
import 'strings.dart';

const sortInfo = GameInfo(
  name: appName,
  saveKey: 'bloomsort.save',
  items: sortItems,
  ko: sortKo,
  en: sortEn,
);

Widget sortHome() => HomeScreen(
  stageBuilder: (n, {debug = false}) => SortScreen(stage: n, debug: debug),
  art: const _HomeArt(),
);

// 출시 전: AdMob 콘솔에서 만든 실제 광고 단위로 바꾼다 (지금은 Google 테스트 ID)
Future<void> main() =>
    runPuzzleApp(info: sortInfo, adUnits: AdUnits.test, home: sortHome());

/// 홈 그림: 꽃이 꽂힌 화분 세 개
class _HomeArt extends StatelessWidget {
  const _HomeArt();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ArtPainter());
}

class _ArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pw = size.shortestSide / 4;
    final sh = pw * .82;
    const pots = [
      [0, 3, 0],
      [3, 3, 3, 3],
      [1, 0],
    ];
    for (var i = 0; i < pots.length; i++) {
      final c = Offset(size.width / 2 + (i - 1) * pw * 1.6, size.height / 2 + sh * 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(c.dx - pw / 2, c.dy - 4 * sh - 12, pw, 4 * sh + 12),
          Radius.circular(pw * .28),
        ),
        Paint()..color = const Color(0x30A67650),
      );
      final base = Path()
        ..moveTo(c.dx - pw * .62, c.dy)
        ..lineTo(c.dx + pw * .62, c.dy)
        ..lineTo(c.dx + pw * .46, c.dy + pw * .42)
        ..lineTo(c.dx - pw * .46, c.dy + pw * .42)
        ..close();
      canvas.drawPath(base, Paint()..color = const Color(0xFFC8693C));
      for (var k = 0; k < pots[i].length; k++) {
        paintFlower(
          canvas,
          pots[i][k],
          Offset(c.dx, c.dy - (k + .5) * sh - 6),
          sh * .44,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
