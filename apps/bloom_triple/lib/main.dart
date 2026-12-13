// Bloom Triple — 겹겹이 쌓인 꽃 타일을 바구니로 집어 같은 꽃 세 송이씩 꽃다발로 모으는 퍼즐.
// 하트·골드·아이템·상점·광고·결제·설정은 packages/feature_puzzle_meta, 규칙·생성기는 lib/domain/triple.dart.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import 'screens/triple_screen.dart';
import 'strings.dart';

const tripleInfo = GameInfo(
  name: appName,
  saveKey: 'bloomtriple.save',
  items: tripleItems,
  ko: tripleKo,
  en: tripleEn,
  // 깬 뒤 전면 광고: 스테이지 번호 끝자리가 3·6·9 일 때만
  clearAd: clearAdOn369,
);

Widget tripleHome() => HomeScreen(
  stageBuilder: (n, {debug = false}) => TripleScreen(stage: n, debug: debug),
  art: const _HomeArt(),
);

// 출시 전: AdMob 콘솔에서 만든 실제 광고 단위로 바꾼다 (지금은 Google 테스트 ID)
Future<void> main() => runPuzzleApp(
  info: tripleInfo,
  adUnits: AdUnits.test,
  home: tripleHome(),
);

/// 홈 그림: 겹쳐 쌓인 꽃 타일 몇 장
class _HomeArt extends StatelessWidget {
  const _HomeArt();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ArtPainter());
}

class _ArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final t = size.shortestSide / 3.6;
    final c = size.center(Offset.zero);
    const tiles = [
      (-1.0, 0.5, 0, 0), (0.0, 0.5, 0, 3), (1.0, 0.5, 0, 1),
      (-0.5, 0.0, 1, 2), (0.5, 0.0, 1, 0),
      (0.0, -0.5, 2, 4),
    ];
    for (final (x, y, l, k) in tiles) {
      final p = c + Offset(x * t, y * t - l * 6);
      final face = Rect.fromCenter(center: p, width: t * .94, height: t * .94);
      final r = Radius.circular(t * .15);
      canvas.drawRRect(
        RRect.fromRectAndRadius(face.shift(Offset(0, t * .05)), r),
        Paint()..color = const Color(0xFFA88C63),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(face, r),
        Paint()..color = const Color(0xFFFFF8EA),
      );
      paintFlower(canvas, k, p, t * .36);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => false;
}
