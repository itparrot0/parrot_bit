// temp: 새 본 게임 화면 스크린샷 (OUT 폴더)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/ui/cell_sprites.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/app/flow_test.dart' show dismissIntros, game, waterColor;
import '../test/helpers.dart';

void main() {
  for (final n in [1, 3, 60, 1500]) {
    testWidgets('shot stage $n', (tester) async {
      await phone(tester);
      // 화단 그림은 앱 시작 때 미리 불러온다 (main.dart) — 여기서도 진짜 시간으로 먼저
      await tester.runAsync(() => CellSprites.instance.ensureBed());
      final h = Harness(
        data: SaveData(
          unlocked: n,
          cleared: {for (final l in floodPack.take(n - 1)) l.id},
        ),
      );
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: h.app));
      await tester.pump();
      final out = Directory(Platform.environment['OUT']!)
        ..createSync(recursive: true);
      Future<void> shot(String name) async {
        await tester.runAsync(() async {
          final ro =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 2.0);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${out.path}/s${n}_$name.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      await tester.tap(byKey('btn-start'));
      await advance(tester, 400);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await advance(tester, 200);
      await shot('0_intro');
      await dismissIntros(tester);
      final path = floodPaths[game(tester).level.id]!;
      await tester.tap(byKey('color-${path.first}'));
      await advance(tester, 100);
      await shot('1_preview');
      await tester.tap(byKey('color-${path.first}'));
      await advance(tester, 260);
      await shot('1b_melt');
      await advance(tester, 2500);
      await shot('1c_after');
      for (final c in path.skip(1)) {
        await waterColor(tester, c);
      }
      await shot('2_done');
      await advance(tester, 1500);
      await shot('3_finale');
      await advance(tester, 5000);
      await shot('4_clear');
    });
  }
}
