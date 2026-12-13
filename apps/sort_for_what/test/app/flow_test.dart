import 'dart:math' as math;

import 'package:sort_for_what/domain/sort.dart';
import 'package:sort_for_what/main.dart';
import 'package:sort_for_what/screens/sort_screen.dart';
import 'package:sort_for_what/themes/sea.dart';
import 'package:sort_for_what/themes/sort_theme.dart';
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 12, 12);

Future<MetaServices> _boot(
  WidgetTester tester, {
  Widget? home,
  void Function(MetaStore save)? setup,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final save = MetaStore(
    MemoryStore(),
    key: sortInfo.saveKey,
    itemDefs: sortInfo.items,
    skins: sortInfo.skins,
  );
  await save.load(lang: 'ko');
  setup?.call(save);
  final app = MetaServices(
    info: sortInfo,
    save: save,
    ads: Ads(MockAdProvider(() async {})),
    billing: DevBilling(),
    sfx: SilentSfx(),
    haptics: Haptics()..enabled = false,
    rng: math.Random(1),
    debugTools: false,
    clock: () => _now,
  );
  await tester.pumpWidget(MetaApp(services: app, home: home ?? sortHome()));
  await tester.pump();
  return app;
}

Finder byKey(String k) => find.byKey(ValueKey(k));

Future<void> advance(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 판을 끝까지 푸는 옮김 순서 (같은 배치는 한 번만)
List<(int, int)> _solution(SortLevel level) {
  final g = SortGame(level);
  final seen = <String>{};
  final path = <(int, int)>[];
  String key() => (g.pots
          .map((p) => p.map((f) => g.kind[f]).join(','))
          .toList()
        ..sort())
      .join('|');
  bool rec() {
    if (g.won) return true;
    if (!seen.add(key())) return false;
    for (var a = 0; a < g.pots.length; a++) {
      for (var b = 0; b < g.pots.length; b++) {
        if (!g.canMove(a, b)) continue;
        if (g.pots[b].isEmpty && g.run(a) == g.pots[a].length) continue;
        g.move(a, b);
        path.add((a, b));
        if (rec()) return true;
        path.removeLast();
        g.undo();
      }
    }
    return false;
  }

  expect(rec(), isTrue);
  return path;
}

void main() {
  testWidgets('홈 → 1스테이지 완성: 골드, 하트 돌려받음, 다음은 2스테이지', (tester) async {
    final app = await _boot(tester);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    expect(app.save.data.lives.count, maxLives - 1);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    for (final (a, b) in _solution(s.level)) {
      s.tapPot(a);
      expect(s.selected, a);
      s.tapPot(b);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(s.game.won, isTrue);
    await advance(tester, 1500);
    expect(byKey('overlay-clear'), findsOneWidget);
    expect(app.save.data.stage, 2);
    expect(app.save.data.lives.count, maxLives);
    await tester.tap(byKey('btn-next'));
    await advance(tester, 600);
    expect(find.text('스테이지 2'), findsOneWidget);
  });

  testWidgets('화분을 탭으로 고르고 옮기기, 안 되는 곳이면 옮기지 않는다', (tester) async {
    await _boot(tester, home: const SortScreen(stage: 3));
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    final g = s.game;
    // 판 위 실제 탭: 첫 화분 → 빈 화분
    final empty = g.pots.indexWhere((p) => p.isEmpty);
    final board = byKey('board');
    final origin = tester.getTopLeft(board);
    final scale = tester.getSize(board).width / s.layoutForTest!.size.width;
    Future<void> tapPotAt(int i) async {
      final c = s.layoutForTest!.centers[i];
      await tester.tapAt(origin + Offset(c.dx, c.dy - 60) * scale);
      await tester.pump(const Duration(milliseconds: 50));
    }

    final before = g.pots[0].length;
    await tapPotAt(0);
    expect(s.selected, 0);
    await tapPotAt(empty);
    expect(s.selected, -1);
    expect(g.pots[0].length, lessThan(before));
    expect(g.pots[empty], isNotEmpty);

    // 다른 꽃 위로는 못 옮긴다
    final a = [for (var i = 0; i < g.pots.length; i++) i].firstWhere(
      (i) => g.selectable(i),
    );
    final b = [for (var i = 0; i < g.pots.length; i++) i].firstWhere(
      (i) =>
          i != a &&
          g.pots[i].isNotEmpty &&
          g.pots[i].length < potCap &&
          g.kind[g.pots[i].last] != g.kind[g.pots[a].last],
      orElse: () => -1,
    );
    if (b >= 0) {
      final moves = g.moves;
      s.tapPot(a);
      s.tapPot(b);
      expect(g.moves, moves);
    }
  });

  testWidgets('되돌리기·화분 추가 아이템', (tester) async {
    final app = await _boot(tester, home: const SortScreen(stage: 5));
    await advance(tester, 100);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    final g = s.game;
    final empty = g.pots.indexWhere((p) => p.isEmpty);
    s.tapPot(0);
    s.tapPot(empty);
    await advance(tester, 100);
    expect(g.canUndo, isTrue);
    await tester.tap(byKey('item-undo'));
    await advance(tester, 100);
    expect(g.pots[empty], isEmpty);
    expect(app.save.data.itemCount('undo'), 4);
    final pots = g.pots.length;
    await tester.tap(byKey('item-pot'));
    await advance(tester, 100);
    expect(g.pots.length, pots + 1);
    expect(app.save.data.itemCount('pot'), 1);
    // 한 판에 한 번만
    await tester.tap(byKey('item-pot'));
    await advance(tester, 100);
    expect(g.pots.length, pots + 1);
    expect(app.save.data.itemCount('pot'), 1);
  });

  testWidgets('옮길 곳이 없으면 테마 끝 연출 뒤 게임 오버 패널 (이어 하기 없음)', (tester) async {
    // 한 번 옮기면 (꽃 1 → 1 위로) 더 옮길 곳이 없는 판
    final app = await _boot(
      tester,
      home: SortScreen(
        stage: 1,
        levelForTest: SortLevel(1, [
          [5, 6, 7, 1],
          [1],
          [2, 3, 4, 0],
        ]),
      ),
    );
    await advance(tester, 100);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    s.tapPot(0);
    s.tapPot(1);
    expect(s.game.hasMoves, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    expect(s.endProgress, greaterThan(0));
    expect(byKey('overlay-fail'), findsNothing);
    await advance(tester, s.theme.endingMs + 400);
    expect(byKey('overlay-fail'), findsOneWidget);
    expect(byKey('btn-continue'), findsNothing);
    expect(app.save.data.lives.count, maxLives - 1);
    await tester.tap(byKey('btn-retry'));
    await advance(tester, 100);
    expect(s.endProgress, 0);
    expect(byKey('overlay-fail'), findsNothing);
  });

  testWidgets('테마: 연 테마를 쓰면 판 그림이 바뀌고, 뽑기 버튼이 홈에 있다', (tester) async {
    await _boot(
      tester,
      setup: (save) {
        save.data.skinPieces['candy'] = {0, 1, 2, 3};
        save.data.equippedSkin = 'candy';
      },
    );
    expect(byKey('btn-gacha'), findsOneWidget);
    expect(byKey('home-art-candy'), findsOneWidget);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 300);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    expect(s.theme.id, 'candy');
  });

  testWidgets('처음 시작하면 수족관 테마', (tester) async {
    await _boot(tester);
    expect(byKey('home-art-sea'), findsOneWidget);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 300);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    expect(s.theme.id, 'sea');
  });

  testWidgets('수족관 그림 파일을 모두 읽는다', (tester) async {
    await tester.runAsync(loadThemeArt);
    expect(SeaTheme.art.ready, isTrue);
  });

  testWidgets('테마 뽑기: 골드로 뽑으면 조각이 생기고, 상점에서 연 테마를 쓴다', (tester) async {
    final app = await _boot(
      tester,
      setup: (save) {
        save.data.gold = 1000;
      },
    );
    await tester.tap(byKey('btn-gacha'));
    await advance(tester, 400);
    await tester.tap(byKey('btn-pull'));
    await advance(tester, 3000);
    expect(app.save.data.gold, lessThan(1000));
    final pieces = (app.save.data.skinPieces['candy']?.length ?? 0) +
        (app.save.data.skinPieces['garden']?.length ?? 0);
    expect(pieces, 1); // 처음 뽑은 조각은 늘 새 조각
    expect(find.byKey(const ValueKey('gacha-title')), findsOneWidget);
  });

  testWidgets('막힘: 풀 수 없게 되면 알림이 뜨고, 되돌리면 사라지고, 포기하면 게임 오버', (tester) async {
    // 7판에서 무작위로 두다가 처음으로 "옮길 곳은 있지만 풀 수 없는" 상태가 되는 수순을 찾는다
    final level = generateSort(7);
    late List<(int, int)> path;
    for (var seed = 0; ; seed++) {
      final g = SortGame(level);
      final rng = math.Random(seed);
      path = [];
      while (!g.won && g.hasMoves && !g.deadEnd && path.length < 80) {
        final ms = [
          for (var a = 0; a < g.pots.length; a++)
            for (var b = 0; b < g.pots.length; b++)
              if (g.canMove(a, b)) (a, b),
        ];
        final m = ms[rng.nextInt(ms.length)];
        g.move(m.$1, m.$2);
        path.add(m);
      }
      if (g.deadEnd) break;
    }
    await _boot(tester, home: SortScreen(stage: 7, levelForTest: level));
    await advance(tester, 300);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    for (final (a, b) in path) {
      expect(byKey('stuck-notice'), findsNothing);
      s.tapPot(a);
      s.tapPot(b);
      await advance(tester, 50);
    }
    await advance(tester, 500);
    expect(s.deadEnd, isTrue);
    expect(byKey('stuck-notice'), findsOneWidget);
    expect(byKey('overlay-fail'), findsNothing);
    // 되돌리기 단추가 커졌다 작아지며 눈길을 끈다
    expect(tester.widget<Pulse>(byKey('item-pulse-undo')).enabled, isTrue);
    expect(tester.widget<Pulse>(byKey('item-pulse-pot')).enabled, isFalse);

    // 되돌리면 다시 풀 수 있다
    await tester.tap(byKey('item-undo'));
    await advance(tester, 500);
    expect(s.deadEnd, isFalse);
    expect(byKey('stuck-notice'), findsNothing);
    expect(tester.widget<Pulse>(byKey('item-pulse-undo')).enabled, isFalse);

    // 다시 같은 수를 두고 포기
    s.tapPot(path.last.$1);
    s.tapPot(path.last.$2);
    await advance(tester, 500);
    await tester.tap(byKey('btn-give-up'));
    await advance(tester, 4000);
    expect(byKey('overlay-fail'), findsOneWidget);
  });

  testWidgets('옮기기: 그릇 위로 올라가 건너간 뒤 내려앉는다', (tester) async {
    await _boot(
      tester,
      home: SortScreen(
        stage: 1,
        levelForTest: SortLevel(1, [
          [0, 1],
          [1, 0],
          [],
        ]),
      ),
    );
    await advance(tester, 300);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    final L = s.layoutForTest!;
    s.tapPot(0);
    await advance(tester, 300);
    s.tapPot(2);
    // 가는 도중 한 번은 그릇 위 높이까지 올라간다
    var top = double.infinity;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      top = math.min(top, s.posForTest(1)!.dy);
    }
    expect(top, lessThan(L.above(0) + 1));
    await advance(tester, 400);
    expect((s.posForTest(1)! - L.flower(2, 0)).distance, lessThan(2));
  });

  testWidgets('1판: 처음 두 수를 손가락이 안내한다', (tester) async {
    await _boot(tester, home: const SortScreen(stage: 1));
    await advance(tester, 300);
    final s = tester.state<SortScreenState>(find.byType(SortScreen));
    for (var n = 0; n < 2; n++) {
      expect(byKey('guide-text'), findsOneWidget);
      final from = s.guidePot!;
      s.tapPot(from);
      await advance(tester, 100);
      final to = s.guidePot!;
      expect(to, isNot(from));
      expect(s.game.canMove(from, to), isTrue);
      s.tapPot(to);
      await advance(tester, 600);
    }
    expect(s.guidePot, isNull);
    expect(byKey('guide-text'), findsNothing);
  });

  testWidgets('2판부터는 안내가 없다', (tester) async {
    await _boot(tester, home: const SortScreen(stage: 2));
    await advance(tester, 300);
    expect(byKey('guide-text'), findsNothing);
  });

  test('깬 뒤 광고는 끝자리가 3·6·9 인 스테이지에서만', () {
    expect([for (var s = 1; s <= 20; s++) if (clearAdOn369(s)) s], [3, 6, 9, 13, 16, 19]);
    expect(clearAdOn369(30), isFalse);
    expect(clearAdOn369(33), isTrue);
    expect(sortInfo.clearAd, same(clearAdOn369));
  });

  for (final (stage, shown) in [(2, 0), (3, 1)]) {
    testWidgets('$stage판을 깨고 다음으로 가면 광고 $shown번', (tester) async {
      final app = await _boot(
        tester,
        home: SortScreen(
          stage: stage,
          levelForTest: SortLevel(stage, [
            [0, 0, 0],
            [0],
            [],
          ]),
        ),
      );
      await advance(tester, 300);
      final s = tester.state<SortScreenState>(find.byType(SortScreen));
      s.tapPot(1);
      await advance(tester, 100);
      s.tapPot(0);
      await advance(tester, 3000);
      expect(s.game.won, isTrue);
      expect(byKey('overlay-clear'), findsOneWidget);
      await tester.tap(byKey('btn-next'));
      await advance(tester, 600);
      expect((app.ads.provider as MockAdProvider).shown, shown);
    });
  }
}
