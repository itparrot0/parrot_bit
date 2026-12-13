import 'dart:math' as math;

import 'package:bloom_triple/domain/triple.dart';
import 'package:bloom_triple/main.dart';
import 'package:bloom_triple/screens/triple_screen.dart';
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 12, 12);

Future<MetaServices> _boot(WidgetTester tester, {int gold = 0}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final save = MetaStore(
    MemoryStore(),
    key: tripleInfo.saveKey,
    itemDefs: tripleInfo.items,
  );
  await save.load(lang: 'ko');
  save.data.gold = gold;
  final ads = MockAdProvider(() async {});
  final app = MetaServices(
    info: tripleInfo,
    save: save,
    ads: Ads(ads),
    billing: DevBilling(),
    sfx: SilentSfx(),
    haptics: Haptics()..enabled = false,
    rng: math.Random(1),
    debugTools: false,
    clock: () => _now,
  );
  await tester.pumpWidget(MetaApp(services: app, home: tripleHome()));
  await tester.pump();
  return app;
}

Finder byKey(String k) => find.byKey(ValueKey(k));

Future<void> advance(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

TripleScreenState _game(WidgetTester tester) =>
    tester.state<TripleScreenState>(find.byType(TripleScreen));

void main() {
  testWidgets('홈 → 1스테이지 완성: 골드, 하트 돌려받음, 광고 없이 2스테이지 (광고는 끝자리 3·6·9 판 뒤에만)', (
    tester,
  ) async {
    final app = await _boot(tester);
    expect(find.text('스테이지 1 시작'), findsOneWidget);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    expect(app.save.data.lives.count, maxLives - 1);

    final g = _game(tester);
    final path = <int>[];
    expect(
      solveTriple(g.level.blockers, g.game.kinds, budget: 200000, path: path),
      isTrue,
    );
    for (final i in path) {
      g.pickForTest(i);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(g.game.won, isTrue);
    await advance(tester, 1500);
    expect(byKey('overlay-clear'), findsOneWidget);
    expect(byKey('gold-earned'), findsOneWidget);
    expect(app.save.data.gold, inInclusiveRange(10, 30));
    expect(app.save.data.stage, 2);
    expect(app.save.data.lives.count, maxLives);

    await tester.tap(byKey('btn-next'));
    await advance(tester, 600);
    expect((app.ads.provider as MockAdProvider).shown, 0);
    expect(tripleInfo.clearAd, same(clearAdOn369));
    expect(find.text('스테이지 2'), findsOneWidget);
    expect(app.save.data.lives.count, maxLives - 1);
  });

  testWidgets('바구니가 차면 실패 → 아이템으로 이어 하기 → 되돌리기', (tester) async {
    final app = await _boot(tester);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    final g = _game(tester);
    // 서로 다른 꽃만 골라 바구니를 채운다 (1스테이지는 꽃이 3종이라 금방 맞춰지므로 12스테이지로)
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MetaApp(
        services: app,
        home: const TripleScreen(stage: 12),
      ),
    );
    await advance(tester, 200);
    final g2 = _game(tester);
    expect(g2, isNot(same(g)));
    var guard = 0;
    while (!g2.game.stuck && guard++ < 200) {
      final free = [
        for (var k = 0; k < g2.game.total; k++)
          if (g2.game.isFree(k)) k,
      ];
      final inTray = {for (final j in g2.game.tray) g2.game.kinds[j]};
      final pick = free.firstWhere(
        (k) => !inTray.contains(g2.game.kinds[k]),
        orElse: () => free.first,
      );
      g2.pickForTest(pick);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(g2.game.stuck, isTrue);
    await advance(tester, 800);
    expect(byKey('overlay-fail'), findsOneWidget);
    await tester.tap(byKey('btn-continue'));
    await advance(tester, 300);
    expect(byKey('overlay-fail'), findsNothing);
    final before = app.save.data.itemCount('undo');
    await tester.tap(byKey('item-undo'));
    await advance(tester, 200);
    expect(g2.game.stuck, isFalse);
    expect(app.save.data.itemCount('undo'), before - 1);
  });

  testWidgets('다 쓴 아이템을 누르면 골드로 사는 패널', (tester) async {
    final app = await _boot(tester, gold: 50);
    app.save.data.items['shuffle'] = 0;
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await tester.tap(byKey('item-shuffle'));
    await advance(tester, 300);
    expect(byKey('overlay-item-buy'), findsOneWidget);
    await tester.tap(byKey('btn-item-buy'));
    await advance(tester, 100);
    expect(find.text('골드가 모자라요'), findsOneWidget);
    app.save.data.gold = 500;
    await tester.tap(byKey('btn-item-buy'));
    await advance(tester, 100);
    expect(app.save.data.itemCount('shuffle'), 3);
    expect(app.save.data.gold, 380);
    await tester.tap(byKey('btn-item-buy-close'));
    await advance(tester, 300);
    expect(byKey('overlay-item-buy'), findsNothing);
  });

  testWidgets('하트가 없으면 시작하지 않고 하트 패널', (tester) async {
    final app = await _boot(tester);
    app.save.data.lives
      ..count = 0
      ..anchorMs = _now.millisecondsSinceEpoch;
    await tester.tap(byKey('btn-start'));
    await advance(tester, 300);
    expect(byKey('overlay-lives'), findsOneWidget);
    expect(find.byType(TripleScreen), findsNothing);
  });
}
