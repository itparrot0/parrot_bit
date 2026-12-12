// 화면 흐름. 2026-12-03 본 게임을 새 규칙(색 고르기 + 물주기, flood_game_screen.dart)으로 바꿈.
//  - 홈에는 스테이지 시작·상점·스킨 뽑기 버튼만 있다
//  - 완성하면 골드를 무작위로 받고, 완성 화면에는 [홈] [다음 스테이지]만 있다
import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/economy/gold.dart';
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/flood_game_screen.dart';
import 'package:bloom_wave/ui/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

FloodGameScreenState game(WidgetTester tester) =>
    tester.state<FloodGameScreenState>(find.byType(FloodGameScreen));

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

/// 완성 마무리 연출(보드 확대 → 한 줄씩 만개 → FULL BLOOM)이 끝나고 패널이 뜰 때까지
const finaleMs = 6000;

/// 색을 골라 물 주기: 색 동그라미를 두 번 탭 (연출이 끝날 때까지 기다린다)
Future<void> waterColor(WidgetTester tester, int c) async {
  if (game(tester).color != c) {
    await tester.tap(byKey('color-$c'));
    await tester.pump();
  }
  await tester.tap(byKey('color-$c'));
  await advance(tester, 2500);
}

/// 최소 물주기 순서대로 끝까지 (색 동그라미와 [물 주기]를 실제로 탭)
Future<void> playToClear(WidgetTester tester) async {
  final g = game(tester);
  for (final c in floodPaths[g.level.id]!) {
    await waterColor(tester, c);
  }
  expect(g.game.won, isTrue);
}

/// 1행 3칸 빨강 파랑 빨강, 물 1번: 파랑을 주면 물이 떨어져 진다
Level failLevel(String id) => Level(
  id: id,
  width: 3,
  height: 1,
  palette: const ['#e5484d', '#3e9bdb'],
  cells: const [0, 1, 0],
  starts: const [0],
  lanes: const [],
  waterOpt: 2,
  waterLimit: 1,
);

Future<void> lose(WidgetTester tester) async {
  await waterColor(tester, 1);
  await advance(tester, 1000);
}

void main() {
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

  testWidgets(
    '1스테이지(튜토리얼) 완성: 골드 지급, 완성 화면은 [홈] [다음 스테이지]만, 다음으로 가면 광고 후 2스테이지',
    (tester) async {
      await phone(tester);
      final h = Harness();
      await tester.pumpWidget(h.app);
      await tester.pump();
      await tester.tap(byKey('btn-start'));
      await advance(tester, 400);
      expect(byKey('overlay-tutorial-tut_flower'), findsOneWidget);
      await dismissIntros(tester);
      // 물 주기 버튼은 없다 (색을 두 번 눌러 물을 준다)
      expect(byKey('btn-water'), findsNothing);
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

      final gold = h.save.data.gold;
      expect(gold, inInclusiveRange(goldReward.min, goldReward.max));
      expect(find.text('+$gold'), findsOneWidget);
      expect(h.save.data.cleared, contains(floodPack[0].id));
      expect(h.save.data.unlocked, 2);
      expect(h.sfx.played, contains('coin'));

      await tester.tap(byKey('btn-next'));
      await advance(tester, 400);
      expect(h.ads.shown, 1);
      expect(find.text('스테이지 2'), findsOneWidget);
      expect(byKey('overlay-tutorial-tut_target'), findsOneWidget);
      final again = SaveStore(h.store);
      expect((await again.load()).gold, gold);
    },
  );

  testWidgets('색을 한 번 누르면 미리보기만, 같은 색을 한 번 더 누르면 물을 주고 선택이 풀린다, 숫자는 없다', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness(
      data: SaveData(unlocked: 3, cleared: {floodPack[0].id, floodPack[1].id}),
    );
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    final g = game(tester);
    expect(g.level.id, 'tut_checker');
    final limit = g.stage.limit;
    // [플레이] 전: 씨앗 색이 보이고 [플레이] 버튼 (2026-12-10). 누르면 흙이 덮이고 남은 물이 보인다
    expect(g.awaitingPlay, isTrue);
    expect(find.text('남은 물 $limit'), findsNothing);
    await tester.tap(byKey('btn-play'));
    await advance(tester, 1000);
    expect(g.awaitingPlay, isFalse);
    expect(byKey('btn-play'), findsNothing);
    expect(find.text('남은 물 $limit'), findsOneWidget);
    final c = floodPaths['tut_checker']!.first;
    final other = 1 - c;
    // 색 동그라미에 숫자가 없다
    expect(
      find.descendant(of: byKey('color-$c'), matching: find.byType(Label)),
      findsNothing,
    );
    // 한 번: 미리보기만
    await tester.tap(byKey('color-$c'));
    await advance(tester, 300);
    expect(g.color, c);
    expect(g.game.movesLeft, limit);
    // 다른 색을 누르면 선택만 바뀐다
    await tester.tap(byKey('color-$other'));
    await advance(tester, 300);
    expect(g.color, other);
    expect(g.game.movesLeft, limit);
    // 같은 색 두 번: 물을 준다
    await tester.tap(byKey('color-$c'));
    await tester.pump();
    await tester.tap(byKey('color-$c'));
    await advance(tester, 2500);
    expect(find.text('남은 물 ${limit - 1}'), findsOneWidget);
    expect(g.game.movesLeft, limit - 1);
    expect(g.color, isNull);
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
    final levels = floodPack.sublist(0, 2);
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

  testWidgets('물이 떨어지면 실패: [다시 하기] [홈], 골드 없음, 다시 하기는 처음 상태', (tester) async {
    await phone(tester);
    final h = Harness(levels: [failLevel('fail'), failLevel('fail-2')]);
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    final g = game(tester);
    await lose(tester);
    expect(g.game.lost, isTrue);
    expect(byKey('overlay-fail'), findsOneWidget);
    expect(find.text('물이 다 떨어졌어요'), findsOneWidget);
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
    expect(g.game.movesLeft, 1);
    expect(g.game.lost, isFalse);
    await lose(tester);
    await tester.tap(byKey('btn-fail-home'));
    await advance(tester, 400);
    expect(find.text('스테이지 1 시작'), findsOneWidget);
  });

  testWidgets('다 핀 색 동그라미는 뿅 사라지고, 다시 하기면 돌아온다', (tester) async {
    await phone(tester);
    // 빨강(시작) 파랑 노랑 노랑: 파랑을 주면 파랑이 다 핀다, 빨강은 처음부터 다 핀 색
    final pop = Level(
      id: 'pop',
      width: 4,
      height: 1,
      palette: const ['#e5484d', '#3e9bdb', '#f5b301'],
      cells: const [0, 1, 2, 2],
      starts: const [0],
      lanes: const [],
      waterOpt: 2,
      waterLimit: 3,
    );
    final h = Harness(levels: [pop]);
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    await dismissIntros(tester);
    final g = game(tester);
    expect(g.gone, {0});
    expect(byKey('color-0'), findsNothing);
    expect(byKey('color-1'), findsOneWidget);
    // 얼음: 꽃에 맞닿은 파랑만 녹아 있고, 노랑은 얼음
    final blue = g.game.region[1], yellow = g.game.region[2];
    expect(g.thawAt.keys, [blue]);
    await waterColor(tester, 1);
    // 파랑이 피자 노랑 얼음이 깨진다
    expect(g.thawAt.keys, containsAll([blue, yellow]));
    expect(h.sfx.played, contains('thaw'));
    expect(g.gone, {0, 1});
    expect(byKey('color-1'), findsNothing);
    expect(byKey('color-2'), findsOneWidget);
    expect(h.sfx.played, contains('click'));
    // 사라진 색은 고를 수 없다
    g.pick(1);
    expect(g.color, isNull);
    await tester.tap(byKey('btn-pause'));
    await advance(tester, 400);
    await tester.tap(byKey('btn-pause-restart'));
    await advance(tester, 1000);
    expect(g.gone, {0});
    expect(byKey('color-1'), findsOneWidget);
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
    await tester.tap(byKey('btn-settings-close'));
    await advance(tester, 400);
    expect(byKey('overlay-pause'), findsOneWidget);
    await tester.tap(byKey('btn-pause-home'));
    await advance(tester, 400);
    expect(find.text('Start Stage 1'), findsOneWidget);
  });

  testWidgets('어려운 스테이지는 시작 전에 난이도 경고창', (tester) async {
    await phone(tester);
    final n =
        floodPack.indexWhere((l) => l.meta?.difficulty == Difficulty.hard) + 1;
    expect(n, greaterThan(0));
    final h = Harness(
      data: SaveData(
        unlocked: n,
        cleared: {for (final l in floodPack.take(n - 1)) l.id},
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
    for (final k in [
      for (var c = 0; c < 10; c++)
        if (byKey('color-$c').evaluate().isNotEmpty) 'color-$c',
    ]) {
      expect(
        tester.getRect(byKey(k)).bottom,
        lessThanOrEqualTo(banner.top),
        reason: k,
      );
    }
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
    '완성 마무리 연출: 보드만 남고 커진 뒤 아래에서부터 만개, FULL BLOOM 글자, 그다음 패널 (탭하면 건너뜀)',
    (tester) async {
      await phone(tester);
      final h = Harness();
      await tester.pumpWidget(h.app);
      await tester.pump();
      await tester.tap(byKey('btn-start'));
      await advance(tester, 400);
      await dismissIntros(tester);
      await playToClear(tester);
      final g = game(tester);
      expect(g.finale, isTrue);
      expect(g.finaleTarget!.width, greaterThan(1000));
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: byKey('btn-pause'),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 0);
      expect(byKey('overlay-clear'), findsNothing);
      // 줄마다 아래에서 위로 만개
      final w = g.stage.w;
      final firstByRow = <int, double>{};
      for (final MapEntry(key: i, value: t) in g.fullAt.entries) {
        if (g.stage.seeds[i] < 0) continue;
        final y = i ~/ w;
        if (t < (firstByRow[y] ?? double.infinity)) firstByRow[y] = t;
      }
      final rows = firstByRow.keys.toList()..sort();
      expect(rows.length, g.stage.h);
      for (var k = 1; k < rows.length; k++) {
        expect(firstByRow[rows[k]]!, lessThan(firstByRow[rows[k - 1]]!));
      }
      await tester.tap(byKey('finale-skip'));
      await advance(tester, 400);
      expect(byKey('full-bloom'), findsOneWidget);
      expect(byKey('overlay-clear'), findsOneWidget);
    },
  );
}
