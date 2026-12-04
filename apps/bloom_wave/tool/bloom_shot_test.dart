// temp: render the real game screen and save frames while blooming (BLOOM_ORDER from --dart-define)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/game_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

void main() {
  testWidgets('shots', (tester) async {
    final n = int.parse(Platform.environment['STAGE'] ?? '30');
    await phone(tester);
    final h = Harness(
      data: SaveData(unlocked: n, cleared: {for (final l in pack.take(n - 1)) l.id}),
    );
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: h.app));
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    for (var i = 0; i < 5; i++) {
      final ok = [byKey('btn-tutorial-ok'), byKey('btn-difficulty-ok')]
          .where((f) => f.evaluate().isNotEmpty);
      if (ok.isEmpty) break;
      await tester.tap(ok.first);
      await advance(tester, 300);
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await advance(tester, 200);
    final g = tester.state<GameScreenState>(find.byType(GameScreen));
    final c = g.controller;
    c.manual = false;
    final out = Directory(Platform.environment['OUT']!)..createSync(recursive: true);
    final log = StringBuffer('order ${bloomOrder.name} stage $n tick ${c.tickMs}\n');
    var prev = [for (final x in c.state.cell) x];
    void diff(String at) {
      final now = c.state.cell;
      final b = [for (var i = 0; i < now.length; i++) if (prev[i] != bloom && now[i] == bloom) i];
      final sp = [for (var i = 0; i < now.length; i++) if (prev[i] != sprout && now[i] == sprout) i];
      final slots = [for (final d in c.state.slots) d == null ? '_' : '${d.color}:${d.amount}'];
      final sprouts = [for (var i = 0; i < now.length; i++) if (now[i] == sprout) i].length;
      if (b.isNotEmpty || sp.isNotEmpty) {
        log.writeln('$at tick=${c.state.tick} bloomed=$b sprouted=$sp slots=$slots sproutsOnBoard=$sprouts');
      }
      prev = [for (final x in now) x];
    }
    Future<void> shot(String name) async {
      await tester.runAsync(() async {
        final ro = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await ro.toImage(pixelRatio: 0.5);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    await shot('00_start');
    // 쓸 수 있는 줄을 차례로 탭 (슬롯 여러 개를 채운다)
    var taps = 0;
    for (var lane = 0; lane < c.state.lanes.length && taps < 3; lane++) {
      if (c.usable(lane) && c.tap(lane).ok) taps++;
    }
    for (var f = 1; f <= 24; f++) {
      await advance(tester, 150);
      diff('t${f * 150}');
      await shot('${f.toString().padLeft(2, '0')}_t${f * 150}');
    }
    File('${out.path}/log.txt').writeAsStringSync(log.toString());
  });
}
