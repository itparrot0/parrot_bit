// 플레이 화면 UI 개편 (2026-11-04): 힌트·하단 재시작·뒤로 버튼 없음, x2(남은 시간), 아이템 칸 3종, 아이템 튜토리얼
@Skip('옛 슬롯·대기열 게임 전용 (2026-12-03 본 게임을 새 규칙으로 바꿈)')
library;

import 'dart:typed_data';

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/economy/items.dart';
import 'package:bloom_wave/game/game_painter.dart'
    show previewLit, showsAsMystery;
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/game_screen.dart';
import 'package:flutter/widgets.dart' hide State;
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// "?" 물방울이 처음 나오는 스테이지 (팩 기준)
final h0 =
    pack.indexWhere((l) => l.lanes.any((lane) => lane.any((d) => d.hidden))) +
    1;

GameScreenState game(WidgetTester tester) =>
    tester.state<GameScreenState>(find.byType(GameScreen));

/// n 스테이지부터 시작하는 저장 (앞 스테이지는 완성)
SaveData at(int n) =>
    SaveData(unlocked: n, cleared: {for (final l in pack.take(n - 1)) l.id});

Future<void> start(WidgetTester tester, Harness h) async {
  await tester.pumpWidget(h.app);
  await tester.pump();
  await tester.tap(byKey('btn-start'));
  await advance(tester, 400);
}

Future<void> closeTutorials(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    final ok = [
      byKey('btn-tutorial-ok'),
      byKey('btn-difficulty-ok'),
    ].where((f) => f.evaluate().isNotEmpty);
    if (ok.isEmpty) return;
    await tester.tap(ok.first);
    await advance(tester, 300);
  }
}

String itemCount(WidgetTester tester, ItemKind k) =>
    (tester.widget<Text>(byKey('item-count-${k.name}'))).data!;

void main() {
  test('색 미리보기는 그 색의 발아 칸만 (씨앗·개화·다른 색은 흐리게)', () {
    expect(previewLit(2, 2, sprout), isTrue);
    expect(previewLit(2, 2, seed), isFalse);
    expect(previewLit(2, 2, bloom), isFalse);
    expect(previewLit(2, 1, sprout), isFalse);
    expect(previewLit(null, 2, sprout), isFalse);
  });

  testWidgets('플레이 화면: 힌트·하단 재시작·뒤로 버튼 없음, x2 와 아이템 칸 3개, 잠긴 아이템은 해금 스테이지 표시', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness();
    await start(tester, h);
    await closeTutorials(tester);
    expect(byKey('btn-hint'), findsNothing);
    expect(byKey('btn-restart'), findsNothing);
    expect(byKey('btn-back'), findsNothing);
    expect(byKey('btn-x2'), findsOneWidget);
    for (final k in ItemKind.values) {
      expect(byKey('item-${k.name}'), findsOneWidget);
    }
    expect(find.text('8스테이지'), findsOneWidget);
    expect(find.text('12스테이지'), findsOneWidget);
    expect(find.text('17스테이지'), findsOneWidget);
    // 잠긴 아이템은 눌러도 아무 일 없음
    await tester.tap(byKey('item-slot'));
    await advance(tester, 100);
    expect(game(tester).controller.state.slots.length, 4);
    // 재시작은 일시정지 메뉴에
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 300);
    expect(byKey('btn-pause-restart'), findsOneWidget);
  });

  testWidgets('x2: 기본은 느린 속도, 켜면 빠르게, 켜 둔 동안은 플레이와 관계없이 실제 시간으로 준다', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness(data: at(3));
    final t0 = h.now;
    await start(tester, h);
    await closeTutorials(tester);
    final g = game(tester);
    expect(g.controller.tickMs, baseTickMs);
    expect(find.text('10:00'), findsOneWidget);
    // 꺼져 있으면 시간이 흘러도 줄지 않는다
    h.now = t0.add(const Duration(seconds: 30));
    await advance(tester, 100);
    expect(h.save.data.x2Ms, x2InitialMs);
    await tester.tap(byKey('btn-x2'));
    await advance(tester, 100);
    expect(h.save.data.x2On, isTrue);
    expect(g.controller.tickMs, x2TickMs);
    // 웨이브가 없어도 시간이 흐르면 준다
    h.now = h.now.add(const Duration(seconds: 1));
    await advance(tester, 100);
    expect(h.save.data.x2Ms, x2InitialMs - 1000);
    expect(find.text('9:59'), findsOneWidget);
    // 일시정지 중에도 준다
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 100);
    h.now = h.now.add(const Duration(seconds: 2));
    await advance(tester, 100);
    expect(h.save.data.x2Ms, x2InitialMs - 3000);
    await tester.tap(byKey('btn-resume'));
    await advance(tester, 100);
    // 끄면 느린 속도, 더 줄지 않는다
    await tester.tap(byKey('btn-x2'));
    await advance(tester, 100);
    expect(h.save.data.x2On, isFalse);
    expect(g.controller.tickMs, baseTickMs);
    h.now = h.now.add(const Duration(minutes: 1));
    await advance(tester, 100);
    expect(h.save.data.x2Ms, x2InitialMs - 3000);
    // 시간이 다 되면 저절로 꺼지고 다시 켤 수 없다
    h.save.data.x2Ms = 300;
    await tester.tap(byKey('btn-x2'));
    await advance(tester, 100);
    h.now = h.now.add(const Duration(milliseconds: 600));
    await advance(tester, 100);
    expect(h.save.data.x2Ms, 0);
    expect(h.save.data.x2On, isFalse);
    expect(g.controller.tickMs, baseTickMs);
    await tester.tap(byKey('btn-x2'));
    await advance(tester, 100);
    expect(h.save.data.x2On, isFalse);
  });

  test('x2: 켜 둔 채 앱을 떠나 있던 시간도 준다. 저장했다 읽어도 이어지고, 시계를 뒤로 돌려도 늘지 않는다', () async {
    final kv = MemoryStore();
    final s = SaveStore(kv);
    final t0 = DateTime(2026, 11, 22, 12);
    await s.setX2(on: true, now: t0);
    expect(s.data.x2Ms, x2InitialMs);
    // 3분 뒤 다시 읽는다 (그동안 앱은 꺼져 있었다)
    final s2 = SaveStore(kv);
    await s2.load();
    expect(s2.data.x2On, isTrue);
    expect(s2.data.settleX2(t0.add(const Duration(minutes: 3))), isFalse);
    expect(s2.data.x2Ms, x2InitialMs - 3 * 60 * 1000);
    // 시계를 뒤로 돌려도 늘지 않고, 거기서부터 다시 센다
    s2.data.settleX2(t0);
    expect(s2.data.x2Ms, x2InitialMs - 3 * 60 * 1000);
    s2.data.settleX2(t0.add(const Duration(minutes: 1)));
    expect(s2.data.x2Ms, x2InitialMs - 4 * 60 * 1000);
    // 남은 시간보다 오래 지나면 0 이 되고 꺼진다
    expect(s2.data.settleX2(t0.add(const Duration(hours: 1))), isTrue);
    expect((s2.data.x2Ms, s2.data.x2On, s2.data.x2At), (0, false, null));
    // 끄면 흐르지 않는다
    final s3 = SaveStore(MemoryStore());
    await s3.setX2(on: true, now: t0);
    await s3.setX2(on: false, now: t0.add(const Duration(seconds: 10)));
    s3.data.settleX2(t0.add(const Duration(hours: 1)));
    expect(s3.data.x2Ms, x2InitialMs - 10000);
  });

  testWidgets('8스테이지: 슬롯 추가 해금(3개) → 한 번 써야 진행 → 2개 남음', (tester) async {
    await phone(tester);
    final h = Harness(data: at(8));
    await start(tester, h);
    expect(byKey('overlay-item-slot'), findsOneWidget);
    expect(h.save.data.itemCount(ItemKind.slot), itemStartCount);
    await tester.tap(byKey('btn-item-tutorial-ok'));
    await advance(tester, 300);
    final g = game(tester);
    expect(byKey('item-prompt'), findsOneWidget);
    // 아이템을 쓰기 전에는 대기열이 잠겨 있다
    await tester.tap(byKey('lane-front-0'));
    await advance(tester, 100);
    expect(g.controller.occupied, 0);
    await tester.tap(byKey('item-slot'));
    await advance(tester, 300);
    expect(g.controller.state.slots.length, 5);
    expect(h.save.data.itemCount(ItemKind.slot), 2);
    expect(itemCount(tester, ItemKind.slot), '2');
    expect(h.save.data.itemTutorialDone, contains(ItemKind.slot));
    expect(byKey('item-prompt'), findsNothing);
    await tester.tap(byKey('lane-front-0'));
    await advance(tester, 100);
    expect(g.controller.occupied, 1);
    // 다시 들어와도 다시 주지 않고 튜토리얼도 없다
    await tester.pumpWidget(const SizedBox());
    final again = Harness(data: h.save.data);
    await start(tester, again);
    expect(byKey('overlay-item-slot'), findsNothing);
    expect(again.save.data.itemCount(ItemKind.slot), 2);
  });

  testWidgets('12스테이지: 섞기 해금 → 한 번 써야 진행 → 2개 남음, 물방울 구성은 그대로', (tester) async {
    await phone(tester);
    final h = Harness(data: at(12));
    await start(tester, h);
    expect(byKey('overlay-item-shuffle'), findsOneWidget);
    await tester.tap(byKey('btn-item-tutorial-ok'));
    await advance(tester, 300);
    final g = game(tester);
    String key(List<List<Drop>> ls) => ([
      for (final l in ls) ...l,
    ].map((d) => '${d.color}:${d.amount}').toList()..sort()).join(',');
    final before = key(g.controller.state.lanes);
    await tester.tap(byKey('item-shuffle'));
    await advance(tester, 300);
    expect(key(g.controller.state.lanes), before);
    expect(h.save.data.itemCount(ItemKind.shuffle), 2);
    expect(h.save.data.itemTutorialDone, contains(ItemKind.shuffle));
    expect(byKey('item-prompt'), findsNothing);
  });

  testWidgets('17스테이지: 즉시 개화 해금 → 묶인 물방울을 넣어 주고 → 슬롯을 골라 개화 → 2개 남음', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness(data: at(17));
    await start(tester, h);
    expect(byKey('overlay-item-bloom'), findsOneWidget);
    await tester.tap(byKey('btn-item-tutorial-ok'));
    await advance(tester, 500);
    final g = game(tester);
    final stuck = g.controller.stuck;
    expect(stuck, hasLength(1)); // 튜토리얼이 퍼질 수 없는 물방울을 슬롯에 넣어 줬다
    final slot = stuck.single;
    expect(byKey('item-prompt'), findsOneWidget);
    await tester.tap(byKey('item-bloom'));
    await advance(tester, 100);
    expect(g.picking, isTrue);
    expect(find.text('쓸 수 없는 물방울이 든 슬롯을 고르세요'), findsOneWidget);
    await tester.tap(byKey('slot-$slot'));
    await advance(tester, 300);
    expect(g.controller.state.slots[slot], isNull);
    expect(h.save.data.itemCount(ItemKind.bloom), 2);
    expect(h.save.data.itemTutorialDone, contains(ItemKind.bloom));
    expect(g.picking, isFalse);
  });

  testWidgets('아이템이 없으면 쓸 수 없다 (개수 0)', (tester) async {
    await phone(tester);
    final data = at(20)
      ..itemsUnlocked.addAll(ItemKind.values)
      ..itemTutorialDone.addAll(ItemKind.values);
    final h = Harness(data: data);
    await start(tester, h);
    await closeTutorials(tester);
    await tester.tap(byKey('item-slot'));
    await advance(tester, 100);
    expect(game(tester).controller.state.slots.length, 4);
    expect(game(tester).fxForTest.msg, '남은 아이템이 없어요');
  });

  testWidgets('시스템 뒤로 가기는 일시정지 메뉴 (홈은 거기서)', (tester) async {
    await phone(tester);
    final h = Harness(data: at(6));
    await start(tester, h);
    await closeTutorials(tester);
    await tester.binding.handlePopRoute();
    await advance(tester, 300);
    expect(byKey('overlay-pause'), findsOneWidget);
    await tester.tap(byKey('btn-pause-home'));
    await advance(tester, 400);
    expect(byKey('btn-start'), findsOneWidget);
  });

  testWidgets('다 쓴 줄은 영역째 사라지고 남은 줄이 가운데 정렬된다', (tester) async {
    await phone(tester);
    Drop d(int c, int a) => Drop(c, a);
    // 1행 5칸 a a b a a. 0번 줄은 물방울 1개뿐
    final lv = Level(
      id: 'lanes',
      width: 5,
      height: 1,
      palette: const ['#e5484d', '#3e9bdb'],
      cells: const [0, 0, 1, 0, 0],
      starts: const [0],
      lanes: [
        [d(0, 2)],
        [d(1, 1), d(0, 1)],
        [d(0, 1)],
      ],
    );
    final h = Harness(
      levels: [
        lv,
        lv.copyWith(id: 'lanes-2'),
      ],
    );
    await start(tester, h);
    await closeTutorials(tester);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    double cx(int li) => tester.getCenter(byKey('lane-front-$li')).dx;
    expect([0, 1, 2].map((i) => byKey('lane-front-$i').evaluate().length), [
      1,
      1,
      1,
    ]);
    expect(cx(1), closeTo(screen.width / 2, 1)); // 3줄일 때 가운데는 1번
    await tester.tap(byKey('lane-front-0'));
    await advance(tester, 500);
    expect(byKey('lane-front-0'), findsNothing); // 다 쓴 줄은 없어졌다
    expect((cx(1) + cx(2)) / 2, closeTo(screen.width / 2, 1)); // 남은 2줄이 가운데
    final g = game(tester);
    expect(
      g.fxForTest.laneX(1),
      closeTo(g.fxForTest.layout.laneXs[1], 1),
    ); // 그리는 자리도 따라왔다
  });

  test('"?" 물방울: 맨 위에 오기 전까지만 숨김 (맨 위에서는 색·크기가 보인다), JSON 왕복', () {
    final h = Drop(2, 14, hidden: true);
    expect(showsAsMystery(h, 1), isTrue);
    expect(showsAsMystery(h, 2), isTrue);
    expect(showsAsMystery(h, 0), isFalse);
    expect(showsAsMystery(Drop(2, 14), 1), isFalse);
    expect(Drop.fromJson(h.toJson()), h);
    expect(Drop(1, 3).toJson().containsKey('hidden'), isFalse);
    // 섞기로 자리를 옮겨도 숨김 표시가 물방울을 따라간다
    final s = State(
      cell: Int8List(0),
      seq: Int32List(0),
      bornTick: Int32List(0),
      nextSeq: 0,
      tick: 0,
      sproutCount: Int32List(3),
      remaining: 0,
      lanes: [
        [Drop(0, 1), h],
        [Drop(1, 2), Drop(1, 3)],
      ],
      slots: [null],
      status: Status.playing,
    );
    shuffleLanes(s, (m) => m - 1);
    expect(s.lanes.expand((l) => l).where((d) => d.hidden).single, h);
  });

  testWidgets('"?" 물방울이 처음 나오는 스테이지에서 안내창', (tester) async {
    await phone(tester);
    final h = Harness(data: at(h0));
    expect(h.services.firstMystery, h0);
    await start(tester, h);
    for (
      var i = 0;
      i < 4 && byKey('overlay-tutorial-mystery').evaluate().isEmpty;
      i++
    ) {
      final ok = byKey('btn-difficulty-ok');
      if (ok.evaluate().isEmpty) break;
      await tester.tap(ok);
      await advance(tester, 300);
    }
    expect(byKey('overlay-tutorial-mystery'), findsOneWidget);
    expect(byKey('tutorial-mystery-icon'), findsOneWidget);
  });
}
