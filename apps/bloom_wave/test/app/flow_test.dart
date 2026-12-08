// 화면 흐름 (2026-11-04 요청):
//  - 홈에는 스테이지 시작 버튼만 있다 (지난 스테이지 메뉴 없음)
//  - 완성하면 골드를 무작위로 받고, 완성 화면에는 [홈] [다음 스테이지]만 있다
import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/solver.dart';
import 'package:bloom_wave/economy/gold.dart';
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/game_screen.dart';
import 'package:bloom_wave/ui/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

GameScreenState game(WidgetTester tester) =>
    tester.state<GameScreenState>(find.byType(GameScreen));

/// 시작 안내(튜토리얼·난이도 경고)를 모두 닫는다
Future<void> dismissIntros(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    final ok = [
      byKey('btn-tutorial-ok'),
      byKey('btn-difficulty-ok'),
    ].where((f) => f.evaluate().isNotEmpty);
    if (ok.isEmpty) return;
    await tester.tap(ok.first);
    await advance(tester, 400);
  }
}

/// 완성 마무리 연출(보드 확대 → 다시 개화 → FULL BLOOM)이 끝나고 패널이 뜰 때까지
const finaleMs = 6000;

/// 솔버 해법대로 끝까지 둔다 (맨 앞 물방울 동그라미를 실제로 탭)
Future<void> playToClear(WidgetTester tester) async {
  final g = game(tester);
  final c = g.controller;
  final sol = solve(c.level, c.options);
  expect(sol.solvable, isTrue);
  for (final a in sol.solution) {
    switch (a) {
      case Deploy(:final lane):
        await tester.tap(byKey('lane-front-$lane'));
        await tester.pump();
        if (!c.options.realtime) {
          while (c.step() != null) {}
        }
      case Tick():
        expect(c.step(), isNotNull);
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(c.status, Status.cleared);
}

void main() {
  testWidgets('스테이지 시작: 색 씨앗을 보여 주고 [플레이]를 누르면 흙이 덮인다 (2026-12-08)', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness(data: SaveData(unlocked: 6));
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    final g = game(tester);
    expect(g.fx.awaitingPlay, isTrue);
    expect(byKey('btn-sow-play'), findsOneWidget);
    // 기다려도 덮이지 않는다
    await advance(tester, 3000);
    expect(g.fx.awaitingPlay, isTrue);
    expect(g.fx.cover(0), 0);
    await tester.tap(byKey('btn-sow-play'));
    await advance(tester, 1200);
    expect(byKey('btn-sow-play'), findsNothing);
    expect(g.fx.covering, isFalse);
    expect(g.fx.cover(0), 1);
    // 재시작하면 다시 씨앗부터
    g.controller.restart();
    await advance(tester, 200);
    expect(g.fx.awaitingPlay, isTrue);
  });

  testWidgets('홈: 스테이지 시작·상점·스킨 뽑기 버튼과 골드 (지난 스테이지 메뉴 없음)', (tester) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(find.byType(PillButton), findsNWidgets(3));
    expect(byKey('btn-start'), findsOneWidget);
    expect(find.text('스테이지 1 시작'), findsOneWidget);
    expect(
      find.descendant(of: byKey('home-gold'), matching: find.text('0')),
      findsOneWidget,
    );
    for (final gone in ['스테이지', '정원', '설정', '이어하기']) {
      expect(find.text(gone), findsNothing);
    }
  });

  testWidgets('1스테이지 완성: 골드 지급, 완성 화면은 [홈] [다음 스테이지]만, 다음으로 가면 광고 후 2스테이지', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    // 1스테이지 시작 안내: 튜토리얼 → 길게 누르기
    expect(byKey('overlay-tutorial-wave'), findsOneWidget);
    await dismissIntros(tester);
    await playToClear(tester);
    await advance(tester, finaleMs);

    expect(byKey('overlay-clear'), findsOneWidget);
    expect(byKey('full-bloom'), findsOneWidget);
    final buttons = find.descendant(
      of: byKey('overlay-clear'),
      matching: find.byType(PillButton),
    );
    expect(buttons, findsNWidgets(2));
    expect(byKey('btn-clear-home'), findsOneWidget);
    expect(byKey('btn-next'), findsOneWidget);
    expect(find.text('다시 하기'), findsNothing);

    final gold = h.save.data.gold;
    expect(gold, inInclusiveRange(goldReward.min, goldReward.max));
    expect(find.text('+$gold'), findsOneWidget);
    expect(h.save.data.cleared, contains(pack[0].id));
    expect(h.save.data.unlocked, 2);
    expect(h.sfx.played, contains('coin'));

    await tester.tap(byKey('btn-next'));
    await advance(tester, 400);
    expect(h.ads.shown, 1);
    expect(find.text('스테이지 2'), findsOneWidget);
    // 저장도 남았다
    final again = SaveStore(h.store);
    expect((await again.load()).gold, gold);
  });

  testWidgets('완성 후 [홈]: 광고 후 홈, 버튼은 다음 스테이지를 시작하고 골드가 늘어 있다', (tester) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    await playToClear(tester);
    await advance(tester, finaleMs);
    await tester.tap(byKey('btn-clear-home'));
    await advance(tester, 400);
    expect(h.ads.shown, 1);
    expect(find.text('스테이지 2 시작'), findsOneWidget);
    expect(
      find.descendant(
        of: byKey('home-gold'),
        matching: find.text('${h.save.data.gold}'),
      ),
      findsOneWidget,
    );
    expect(h.save.data.gold, greaterThan(0));
  });

  testWidgets('광고 제거 구매자는 완성 후 광고 없이 이동', (tester) async {
    await phone(tester);
    final h = Harness(data: SaveData(noAds: true));
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    await playToClear(tester);
    await advance(tester, finaleMs);
    await tester.tap(byKey('btn-next'));
    await advance(tester, 400);
    expect(h.ads.shown, 0);
    expect(find.text('스테이지 2'), findsOneWidget);
  });

  testWidgets('마지막 스테이지 완성 화면은 [홈]만, 홈은 "모든 스테이지 완성"', (tester) async {
    await phone(tester);
    final levels = pack.sublist(0, 2);
    final h = Harness(
      levels: levels,
      data: SaveData(unlocked: 2, cleared: {levels[0].id}),
    );
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(find.text('스테이지 2 시작'), findsOneWidget);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    await playToClear(tester);
    await advance(tester, finaleMs);
    expect(byKey('btn-next'), findsNothing);
    expect(byKey('btn-clear-home'), findsOneWidget);
    await tester.tap(byKey('btn-clear-home'));
    await advance(tester, 400);
    expect(byKey('all-cleared'), findsOneWidget);
    expect(byKey('btn-start'), findsNothing);
  });

  testWidgets('실패: [다시 하기] [홈], 골드 없음, 다시 하기는 처음 상태', (tester) async {
    await phone(tester);
    // 1행 5칸 a a b a a. b 물방울 4개를 먼저 넣으면 슬롯이 모두 쓸 수 없는 물방울로 찬다
    Drop d(int c, int a) => Drop(c, a);
    final lv = Level(
      id: 'fail',
      width: 5,
      height: 1,
      palette: const ['#e5484d', '#3e9bdb'],
      cells: const [0, 0, 1, 0, 0],
      starts: const [0],
      lanes: [
        [d(1, 1), d(1, 1)],
        [d(1, 1), d(1, 1)],
        [d(0, 4)],
      ],
    );
    final h = Harness(
      levels: [
        lv,
        lv.copyWith(id: 'fail-2'),
      ],
    );
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    final g = game(tester);
    for (final lane in [0, 0, 1, 1]) {
      await tester.tap(byKey('lane-front-$lane'));
      await tester.pump();
    }
    expect(g.controller.status, Status.failed);
    await advance(tester, 1000);
    expect(byKey('overlay-fail'), findsOneWidget);
    expect(byKey('btn-retry'), findsOneWidget);
    expect(byKey('btn-fail-home'), findsOneWidget);
    expect(
      find.descendant(
        of: byKey('overlay-fail'),
        matching: find.byType(PillButton),
      ),
      findsNWidgets(2),
    );
    expect(h.save.data.gold, 0);
    expect(h.ads.shown, 0);
    await tester.tap(byKey('btn-retry'));
    await advance(tester, 400);
    expect(byKey('overlay-fail'), findsNothing);
    expect(g.controller.status, Status.playing);
    expect(g.controller.queueLeft, 5);
    // 실패 후 홈: 같은 스테이지가 그대로 남아 있다
    for (final lane in [0, 0, 1, 1]) {
      await tester.tap(byKey('lane-front-$lane'));
      await tester.pump();
    }
    await advance(tester, 1000);
    await tester.tap(byKey('btn-fail-home'));
    await advance(tester, 400);
    expect(find.text('스테이지 1 시작'), findsOneWidget);
  });

  testWidgets('일시정지 → 설정: 언어를 바꾸면 화면 문구가 바뀐다, 닫으면 일시정지로', (tester) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 400);
    expect(byKey('overlay-pause'), findsOneWidget);
    await tester.tap(byKey('btn-settings'));
    await advance(tester, 400);
    expect(byKey('overlay-settings'), findsOneWidget);
    await tester.tap(byKey('seg-en'));
    await advance(tester, 400);
    expect(h.save.data.settings.lang, 'en');
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(byKey('toggle-sound'));
    await advance(tester, 400);
    expect(h.save.data.settings.sound, isFalse);
    await tester.tap(byKey('btn-settings-close'));
    await advance(tester, 400);
    expect(byKey('overlay-pause'), findsOneWidget);
    await tester.tap(byKey('btn-pause-home'));
    await advance(tester, 400);
    expect(find.text('Start Stage 1'), findsOneWidget);
  });

  testWidgets('물방울을 누르고 있어도 색 미리보기는 없다(2026-12-08), 밖으로 빼면 취소(넣지 않음), 안에서 떼면 넣기', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    final g = game(tester);
    final center = tester.getCenter(byKey('lane-front-0'));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    expect(g.fxForTest.previewColor, isNull);
    expect(g.fxForTest.pressedLane, 0);
    await gesture.moveBy(const Offset(0, -300));
    await tester.pump();
    expect(g.fxForTest.previewColor, isNull);
    await gesture.up();
    await tester.pump();
    expect(g.controller.occupied, 0);

    await tester.tap(byKey('lane-front-0'));
    await tester.pump();
    expect(g.controller.occupied, 1);
  });

  testWidgets('어려운 스테이지는 시작 전에 난이도 경고창', (tester) async {
    await phone(tester);
    final n = pack.indexWhere((l) => l.meta?.difficulty == Difficulty.hard) + 1;
    expect(n, greaterThan(0));
    final h = Harness(
      data: SaveData(
        unlocked: n,
        cleared: {for (final l in pack.take(n - 1)) l.id},
      ),
    );
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(find.text('스테이지 $n 시작'), findsOneWidget);
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    expect(byKey('overlay-difficulty-hard'), findsOneWidget);
  });

  testWidgets('배너 광고: 스테이지 화면 맨 아래에만, 버튼과 겹치지 않음', (tester) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(byKey('banner-ad'), findsNothing); // 홈에는 없다
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    expect(byKey('banner-ad'), findsOneWidget);
    final banner = tester.getRect(byKey('banner-ad'));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(banner.bottom, closeTo(screen.height, 1));
    expect(banner.width, closeTo(screen.width, 1));
    // 하단 버튼·대기열은 배너 위에 있다
    for (final k in [
      'item-slot',
      'item-shuffle',
      'item-bloom',
      'lane-front-0',
    ]) {
      expect(
        tester.getRect(byKey(k)).bottom,
        lessThanOrEqualTo(banner.top),
        reason: k,
      );
    }
    // 안내 패널을 닫아도, 일시정지해도 배너는 그대로
    await dismissIntros(tester);
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 300);
    expect(byKey('banner-ad'), findsOneWidget);
  });

  testWidgets('광고 제거 구매자는 배너 없음, 게임 중 설정에서 사면 바로 사라짐', (tester) async {
    await phone(tester);
    final bought = Harness(data: SaveData(noAds: true));
    await tester.pumpWidget(bought.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    expect(byKey('banner-ad'), findsNothing);

    // 새 앱으로 다시 시작 (이전 앱의 화면 스택을 비운다)
    await tester.pumpWidget(const SizedBox());
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    expect(byKey('banner-ad'), findsOneWidget);
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 300);
    await tester.tap(byKey('btn-settings'));
    await advance(tester, 300);
    await tester.tap(byKey('btn-remove-ads'));
    await advance(tester, 300);
    expect(h.save.data.noAds, isTrue);
    expect(byKey('banner-ad'), findsNothing);
  });

  testWidgets(
    '완성 마무리 연출: 보드만 남고 커진 뒤 위에서부터 개화→만개, FULL BLOOM 글자, 그다음 패널 (탭하면 건너뜀)',
    (tester) async {
      await phone(tester);
      final h = Harness();
      await tester.pumpWidget(h.app);
      await tester.pump();
      await tester.tap(byKey('btn-start'));
      await advance(tester, 400);
      await dismissIntros(tester);
      await playToClear(tester);
      await advance(tester, 200);
      final g = game(tester);
      expect(g.finale, isTrue);
      // 보드가 화면 가로에 맞춰 커질 자리 (비율 유지)
      final from = g.fx.finaleTarget!;
      expect(from.width, greaterThan(1000));
      await advance(tester, 600);
      expect(g.fx.finaleZoom, closeTo(1, 0.01));
      // 화면 위젯은 사라지고 누를 수 없다
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: byKey('btn-pause'),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 0);
      expect(byKey('lane-front-0'), findsNothing);
      expect(byKey('full-bloom'), findsNothing);
      expect(byKey('overlay-clear'), findsNothing);
      // 줄마다 위에서 아래로: 각 줄에서 가장 먼저 시작하는 칸의 시각이 아래 줄일수록 늦다
      final w = g.level.width;
      final firstByRow = <int, double>{};
      for (var i = 0; i < g.level.cells.length; i++) {
        if (g.level.cells[i] == -1) continue;
        final y = i ~/ w;
        final t = g.fx.fullStart[i];
        if (t < (firstByRow[y] ?? double.infinity)) firstByRow[y] = t;
      }
      final rows = firstByRow.keys.toList()..sort();
      for (var k = 1; k < rows.length; k++) {
        expect(firstByRow[rows[k]]!, greaterThan(firstByRow[rows[k - 1]]!));
      }
      // 탭하면 바로 FULL BLOOM + 패널
      await tester.tap(byKey('finale-skip'));
      await advance(tester, 400);
      expect(byKey('full-bloom'), findsOneWidget);
      expect(byKey('overlay-clear'), findsOneWidget);
    },
  );
}
