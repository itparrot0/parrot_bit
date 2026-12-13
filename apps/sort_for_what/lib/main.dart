// Sort for What? — 그릇 사이로 옮겨 같은 것끼리 한 그릇에 모으는 정리 퍼즐 (2026-12-12, 옛 이름 Bloom Sort).
// 무엇을 정리하는지는 테마가 정한다 (수족관의 물고기, 화분의 꽃, 사탕병의 사탕 — lib/themes/).
// 하트·골드·아이템·상점·테마 뽑기·광고·결제·설정은 packages/feature_puzzle_meta, 규칙·생성기는 lib/domain/sort.dart.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import 'screens/sort_screen.dart';
import 'strings.dart';
import 'themes/sort_theme.dart';

final sortInfo = GameInfo(
  name: appName,
  saveKey: 'sortforwhat.save',
  items: sortItems,
  ko: sortKo,
  en: sortEn,
  skins: sortSkins,
  skinArt: paintSortSkin,
  // 깬 뒤 전면 광고: 스테이지 번호 끝자리가 3·6·9 일 때만
  clearAd: clearAdOn369,
);

Widget sortHome() => HomeScreen(
  stageBuilder: (n, {debug = false}) => SortScreen(stage: n, debug: debug),
  art: const _HomeArt(),
  background: const _HomeBackground(),
);

// 출시 전: AdMob 콘솔에서 만든 실제 광고 단위로 바꾼다 (지금은 Google 테스트 ID)
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeArt();
  await runPuzzleApp(info: sortInfo, adUnits: AdUnits.test, home: sortHome());
}

/// 홈 배경: 지금 쓰는 테마의 배경
class _HomeBackground extends StatelessWidget {
  const _HomeBackground();

  @override
  Widget build(BuildContext context) =>
      ThemeBackground(themeFor(MetaServices.of(context).skin));
}

/// 홈 그림: 지금 쓰는 테마의 그릇 세 개
class _HomeArt extends StatelessWidget {
  const _HomeArt();

  @override
  Widget build(BuildContext context) {
    final theme = themeFor(MetaServices.of(context).skin);
    return ClipRRect(
      borderRadius: BorderRadius.circular(60),
      child: CustomPaint(
        key: ValueKey('home-art-${theme.id}'),
        painter: _ArtPainter(theme),
        size: Size.infinite,
      ),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.theme);
  final SortTheme theme;

  @override
  void paint(Canvas canvas, Size size) =>
      theme.paintCard(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(_ArtPainter old) => old.theme != theme;
}
