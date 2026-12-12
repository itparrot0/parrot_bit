import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_log/data/providers.dart';
import 'package:sleep_log/data/settings_repository.dart';
import 'package:sleep_log/domain/domain.dart';
import 'package:sleep_log/screens/entry_screen.dart';

import '../support/in_memory_diary_repository.dart';

/// 기록 화면의 항목 편집 — 더하기(+) · 빼기(−) · 순서 바꾸기(=).
void main() {
  const today = DiaryDate(2026, 11, 5);
  const yesterday = DiaryDate(2026, 11, 4);

  late InMemoryDiaryRepository repository;
  late InMemoryKeyValueStore store;

  setUp(() {
    repository = InMemoryDiaryRepository();
    store = InMemoryKeyValueStore();
  });

  /// 기록 화면을 연다 — 같은 저장소로 다시 부르면 다음에 연 것이다.
  Future<void> openEntry(WidgetTester tester, [DiaryDate date = today]) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          diaryRepositoryProvider.overrideWithValue(repository),
          keyValueStoreProvider.overrideWithValue(store),
          todayProvider.overrideWithValue(today),
          sleepTargetProvider.overrideWithValue(
            SleepTarget(const Duration(hours: 7)),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EntryScreen(date: date.toIso()),
                  ),
                ),
                child: const Text('home'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  /// [category]의 +를 눌러 [label]을 더한다. [slot]은 "지금 상태"의 어느 쪽.
  Future<void> addItem(
    WidgetTester tester,
    String category,
    String label, {
    String? slot,
  }) async {
    await tapKey(tester, 'entry.$category.add');
    await tester.enterText(find.byKey(const Key('entry.addItem.text')), label);
    await tester.pump();
    if (slot != null) {
      await tapKey(tester, 'entry.addItem.slot.$slot');
    }
    await tester.tap(find.text('더하기'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();
  }

  Future<PaletteSlot> savedSlot(String key) async =>
      (await SettingsRepository(store).loadEntryPalette()).slot(key);

  /// [title] 카테고리가 흐려져 있는가.
  bool dimmed(WidgetTester tester, String title) =>
      tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(
                  of: find.text(title),
                  matching: find.byType(AnimatedOpacity),
                )
                .first,
          )
          .opacity <
      1;

  double left(WidgetTester tester, String label) =>
      tester.getTopLeft(find.text(label)).dx;

  group('더하기 (+)', () {
    testWidgets('어제 하루에 더한 항목을 골라 저장한다', (tester) async {
      await openEntry(tester);

      await addItem(tester, 'lifestyle', '반신욕');
      expect(find.widgetWithText(FilterChip, '반신욕'), findsOneWidget);

      await tester.tap(find.text('반신욕'));
      await tester.pump();
      await save(tester);

      final entry = await repository.find(today);
      expect(entry!.tags.single.label, '반신욕');
      expect(entry.tags.single.group, MoodGroup.lifestyle);
    });

    testWidgets('더한 항목은 다음에 열어도 있다', (tester) async {
      await openEntry(tester);
      await addItem(tester, 'lifestyle', '반신욕');

      await openEntry(tester);

      expect(find.text('반신욕'), findsOneWidget);
    });

    testWidgets('지금 상태는 어느 쪽인지 골라야 더할 수 있다', (tester) async {
      await openEntry(tester);

      await tapKey(tester, 'entry.mood.add');
      await tester.enterText(
        find.byKey(const Key('entry.addItem.text')),
        '막막함',
      );
      await tester.pump();
      TextButton addButton() =>
          tester.widget<TextButton>(find.widgetWithText(TextButton, '더하기'));
      expect(addButton().onPressed, isNull);

      await tapKey(tester, 'entry.addItem.slot.negative');
      expect(addButton().onPressed, isNotNull);
      await tester.tap(find.text('더하기'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('막막함'));
      await tester.pump();
      await save(tester);

      // 힘든 마음 쪽에 둔 항목은 안전 안내 판정이 읽는 부정 기분이다.
      expect((await repository.find(today))!.hasNegativeMood, isTrue);
    });

    testWidgets('일어났을 때에 더한 항목은 하나만 고르는 칸이다', (tester) async {
      await openEntry(tester);

      await addItem(tester, 'wake', '악몽을 꿨어요');
      await tester.tap(find.text('개운했어요'));
      await tester.pump();
      await tester.tap(find.text('악몽을 꿨어요'));
      await tester.pump();
      await save(tester);

      expect(
        (await repository.find(today))!.rested,
        RestFeeling.custom('악몽을 꿨어요'),
      );
    });

    testWidgets('이름이 비어 있으면 더할 수 없다', (tester) async {
      await openEntry(tester);

      await tapKey(tester, 'entry.lifestyle.add');
      await tester.enterText(find.byKey(const Key('entry.addItem.text')), '  ');
      await tester.pump();

      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '더하기'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('이미 있는 이름은 더하지 않는다', (tester) async {
      await openEntry(tester);

      await addItem(tester, 'lifestyle', '운동');

      expect(find.text('이미 있는 항목이에요.'), findsOneWidget);
      expect(find.text('운동'), findsOneWidget);
    });
  });

  group('빼기 (−)', () {
    testWidgets('켜면 그 카테고리 항목마다 −가 붙고, 누르면 빠진다', (tester) async {
      await openEntry(tester);
      expect(find.byKey(const Key('entry.remove.caffeine')), findsNothing);

      await tapKey(tester, 'entry.lifestyle.remove');
      expect(find.byKey(const Key('entry.remove.caffeine')), findsOneWidget);
      // 다른 카테고리에는 붙지 않는다.
      expect(find.byKey(const Key('entry.remove.calm')), findsNothing);

      await tapKey(tester, 'entry.remove.caffeine');
      expect(find.text('커피·카페인'), findsNothing);
      expect(find.text('술'), findsOneWidget);

      // 끄면 −가 사라지고 다시 고를 수 있다.
      await tapKey(tester, 'entry.lifestyle.remove');
      expect(find.byKey(const Key('entry.remove.alcohol')), findsNothing);
      expect(find.widgetWithText(FilterChip, '술'), findsOneWidget);
    });

    testWidgets('뺀 항목은 다음에 열어도 없다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.remove');
      await tapKey(tester, 'entry.remove.caffeine');

      await openEntry(tester);

      expect(find.text('커피·카페인'), findsNothing);
      expect((await savedSlot('lifestyle')).hidden, {'caffeine'});
    });

    testWidgets('빼도 지난 기록의 값은 그대로다', (tester) async {
      final bath = MoodTag.custom(label: '반신욕', group: MoodGroup.lifestyle);
      await repository.save(
        DiaryEntry(
          date: yesterday,
          tags: {DefaultMoodTags.caffeine, bath},
          rested: RestFeeling.unrested,
        ),
      );
      await openEntry(tester);
      await addItem(tester, 'lifestyle', '반신욕');

      await tapKey(tester, 'entry.lifestyle.remove');
      await tapKey(tester, 'entry.remove.caffeine');
      await tapKey(tester, 'entry.remove.${bath.id}');
      await tapKey(tester, 'entry.lifestyle.remove');
      await tapKey(tester, 'entry.wake.remove');
      await tapKey(tester, 'entry.remove.unrested');
      await tapKey(tester, 'entry.wake.remove');

      final kept = await repository.find(yesterday);
      expect(kept!.tags, {DefaultMoodTags.caffeine, bath});
      expect(kept.rested, RestFeeling.unrested);

      // 그 기록을 열면 뺀 항목도 골라진 채로 보여서, 풀 수도 그대로 둘 수도 있다.
      await openEntry(tester, yesterday);
      for (final label in ['커피·카페인', '반신욕']) {
        expect(
          tester
              .widget<FilterChip>(find.widgetWithText(FilterChip, label))
              .selected,
          isTrue,
          reason: label,
        );
      }
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '덜 풀렸어요'))
            .selected,
        isTrue,
      );
    });

    testWidgets('골라 둔 항목을 빼도 지금 쓰는 기록에서는 풀리지 않는다', (tester) async {
      await openEntry(tester);
      await tester.tap(find.text('커피·카페인'));
      await tester.pump();

      await tapKey(tester, 'entry.lifestyle.remove');
      await tapKey(tester, 'entry.remove.caffeine');
      await tapKey(tester, 'entry.lifestyle.remove');
      await save(tester);

      expect((await repository.find(today))!.tags, {DefaultMoodTags.caffeine});
    });

    testWidgets('뺀 기본 항목은 같은 이름으로 더하면 되살아난다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.remove');
      await tapKey(tester, 'entry.remove.caffeine');
      await tapKey(tester, 'entry.lifestyle.remove');

      await addItem(tester, 'lifestyle', '커피·카페인');
      await tester.tap(find.text('커피·카페인'));
      await tester.pump();
      await save(tester);

      // 새 항목이 아니라 원래 항목이다 — 지난 기록과 이어진다.
      expect((await repository.find(today))!.tags, {DefaultMoodTags.caffeine});
      expect((await savedSlot('lifestyle')).custom, isEmpty);
    });
  });

  group('순서 바꾸기 (=)', () {
    Rect pill(WidgetTester tester, String id) => tester.getRect(
      find.descendant(
        of: find.byKey(Key('entry.sort.$id')),
        matching: find.byType(Container),
      ),
    );

    /// [start]를 잡자마자(길게 누르지 않고) 끌어 [end]에 놓는다.
    Future<void> dragTo(WidgetTester tester, Offset start, Offset end) async {
      final gesture = await tester.startGesture(start);
      for (var step = 1; step <= 8; step++) {
        await gesture.moveTo(Offset.lerp(start, end, step / 8)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    /// [start]를 잡아 [to] 항목 위에 놓는다 — 왼쪽 반이면 그 앞, 오른쪽 반이면
    /// 그 뒤로 간다.
    Future<void> dragFrom(
      WidgetTester tester,
      Offset start,
      String to, {
      required bool after,
    }) {
      final target = pill(tester, to);
      return dragTo(
        tester,
        start,
        Offset(
          target.left + target.width * (after ? 0.75 : 0.25),
          target.center.dy,
        ),
      );
    }

    /// [from]을 [to] 자리로 — 앞에서 오면 그 뒤에, 뒤에서 오면 그 앞에 놓는다.
    Future<void> drag(WidgetTester tester, String from, String to) => dragFrom(
      tester,
      pill(tester, from).center,
      to,
      after: pill(tester, from).center.dx < pill(tester, to).center.dx,
    );

    Future<List<String>> order(String slot, [int count = 4]) async =>
        (await savedSlot(slot)).order!.take(count).toList();

    testWidgets('항목 위에 놓으면 왼쪽 반은 그 앞, 오른쪽 반은 그 뒤', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      // 기본: 커피, 술, 운동, 낮잠
      await dragFrom(
        tester,
        pill(tester, 'nap').center,
        'alcohol',
        after: false,
      );
      expect(await order('lifestyle'), [
        'caffeine',
        'nap',
        'alcohol',
        'exercise',
      ]);

      await dragFrom(
        tester,
        pill(tester, 'caffeine').center,
        'alcohol',
        after: true,
      );
      expect(await order('lifestyle'), [
        'nap',
        'alcohol',
        'caffeine',
        'exercise',
      ]);
    });

    testWidgets('항목 사이의 틈에 놓으면 그 사이로 간다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      // 술과 운동 사이의 틈
      final gap = Offset(
        (pill(tester, 'alcohol').right + pill(tester, 'exercise').left) / 2,
        pill(tester, 'alcohol').center.dy,
      );
      await dragTo(tester, pill(tester, 'nap').center, gap);

      expect(await order('lifestyle'), [
        'caffeine',
        'alcohol',
        'nap',
        'exercise',
      ]);
    });

    testWidgets('줄 끝의 빈 곳에 놓으면 맨 뒤로, 줄 앞의 여백이면 맨 앞으로 간다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.wake.sort');
      final y = pill(tester, 'rested').center.dy;

      // 기본: 개운했어요, 그저 그랬어요, 덜 풀렸어요 (한 행)
      await dragTo(tester, pill(tester, 'rested').center, Offset(780, y));
      expect(await order(EntryPalette.restedKey), [
        'soso',
        'unrested',
        'rested',
      ]);

      await dragTo(tester, pill(tester, 'unrested').center, Offset(4, y));
      expect(await order(EntryPalette.restedKey), [
        'unrested',
        'soso',
        'rested',
      ]);
    });

    testWidgets('여러 행이면 놓은 행의 끝으로 간다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');
      // 화면 폭 때문에 생활 항목은 두 행으로 나뉜다.
      final firstRowY = pill(tester, 'caffeine').center.dy;
      final lastId = (await SettingsRepository(store).loadEntryPalette())
          .slot('lifestyle')
          .visible(const [
            'caffeine',
            'alcohol',
            'exercise',
            'nap',
            'screen_at_bed',
            'late_meal',
            'late_work',
          ])
          .last;
      expect(pill(tester, lastId).center.dy, greaterThan(firstRowY));
      final firstRow = [
        for (final id in const [
          'alcohol',
          'exercise',
          'nap',
          'screen_at_bed',
          'late_meal',
          'late_work',
        ])
          if ((pill(tester, id).center.dy - firstRowY).abs() < 1) id,
      ];

      await dragTo(
        tester,
        pill(tester, 'caffeine').center,
        Offset(780, firstRowY),
      );

      // 첫 행의 마지막 항목 바로 뒤다 — 다음 행의 항목보다는 앞.
      final saved = (await savedSlot('lifestyle')).order!;
      expect(saved.indexOf('caffeine'), saved.indexOf(firstRow.last) + 1);
      expect(saved.indexOf('caffeine'), lessThan(saved.indexOf(lastId)));
    });

    testWidgets('줄 위아래의 여백에 놓아도 가까운 자리로 간다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      // 항목 상자 바로 위(줄의 여백) — 운동의 왼쪽 반 위
      final exercise = pill(tester, 'exercise');
      await dragTo(
        tester,
        pill(tester, 'caffeine').center,
        Offset(exercise.left + 4, exercise.top - 6),
      );

      expect(await order('lifestyle', 3), ['alcohol', 'caffeine', 'exercise']);
    });

    testWidgets('끄는 동안 들어갈 자리를 막대로 보여 주고, 놓으면 사라진다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');
      const bar = Key('entry.sort.bar');
      expect(find.byKey(bar), findsNothing);

      final start = pill(tester, 'caffeine').center;
      final exercise = pill(tester, 'exercise');
      final gesture = await tester.startGesture(start);
      for (var step = 1; step <= 8; step++) {
        await gesture.moveTo(
          Offset.lerp(
            start,
            exercise.centerRight - const Offset(6, 0),
            step / 8,
          )!,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }

      // 운동의 오른쪽 반 위 → 운동과 낮잠 사이에 막대가 선다.
      final shown = tester.getRect(find.byKey(bar));
      expect(shown.center.dx, greaterThan(exercise.right));
      expect(shown.center.dx, lessThan(pill(tester, 'nap').left));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(bar), findsNothing);
      expect(await order('lifestyle', 3), ['alcohol', 'exercise', 'caffeine']);
    });

    testWidgets('막대가 선 자리로 간다 — 화면을 그리기 전에 바로 손을 떼도', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      final start = pill(tester, 'caffeine').center;
      final end = pill(tester, 'exercise').centerRight - const Offset(6, 0);
      final gesture = await tester.startGesture(start);
      // 실제 손가락처럼 — 프레임 사이에 여러 번 움직이고, 마지막 움직임 직후 뗀다.
      for (var step = 1; step <= 20; step++) {
        await gesture.moveTo(Offset.lerp(start, end, step / 20)!);
        if (step.isEven) {
          await tester.pump(const Duration(milliseconds: 8));
        }
      }
      await gesture.moveBy(const Offset(1, -2));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(await order('lifestyle', 3), ['alcohol', 'exercise', 'caffeine']);
    });

    testWidgets('끌기가 끊겨도(시스템이 터치를 가져감) 막대가 선 자리로 간다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      final start = pill(tester, 'caffeine').center;
      final end = pill(tester, 'exercise').centerRight - const Offset(6, 0);
      final gesture = await tester.startGesture(start);
      for (var step = 1; step <= 8; step++) {
        await gesture.moveTo(Offset.lerp(start, end, step / 8)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(const Key('entry.sort.bar')), findsOneWidget);
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('entry.sort.bar')), findsNothing);
      expect(await order('lifestyle', 3), ['alcohol', 'exercise', 'caffeine']);
    });

    testWidgets('줄 밖으로 끌고 나가 놓으면 아무것도 바뀌지 않는다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      final start = pill(tester, 'caffeine').center;
      final gesture = await tester.startGesture(start);
      for (var step = 1; step <= 8; step++) {
        await gesture.moveTo(start + Offset(10.0 * step, -40.0 * step));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(const Key('entry.sort.bar')), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();

      expect((await savedSlot('lifestyle')).order, isNull);
    });

    testWidgets('제자리에 놓으면 아무것도 바뀌지 않는다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      final alcohol = pill(tester, 'alcohol');
      await dragTo(tester, alcohol.center, alcohol.center + const Offset(6, 3));

      expect((await savedSlot('lifestyle')).order, isNull);
    });

    testWidgets('항목 어디를 잡아도 끌린다 — 글자, 손잡이, 가장자리', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');
      Future<List<String>> firstThree() => order('lifestyle', 3);

      // 글자를 잡고
      await dragFrom(
        tester,
        tester.getCenter(find.text('커피·카페인')),
        'alcohol',
        after: true,
      );
      expect(await firstThree(), ['alcohol', 'caffeine', 'exercise']);

      // 손잡이 아이콘을 잡고
      await dragFrom(
        tester,
        tester.getCenter(
          find.descendant(
            of: find.byKey(const Key('entry.sort.exercise')),
            matching: find.byIcon(Icons.drag_indicator),
          ),
        ),
        'alcohol',
        after: false,
      );
      expect(await firstThree(), ['exercise', 'alcohol', 'caffeine']);

      // 오른쪽 가장자리 빈 곳을 잡고
      await dragFrom(
        tester,
        pill(tester, 'caffeine').centerRight - const Offset(5, 0),
        'exercise',
        after: false,
      );
      expect(await firstThree(), ['caffeine', 'exercise', 'alcohol']);
    });

    testWidgets('위아래로 끌어도 화면이 아니라 항목이 움직인다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.mood.sort');
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final start = tester.getCenter(find.byKey(const Key('entry.sort.calm')));

      final gesture = await tester.startGesture(start);
      for (var step = 1; step <= 6; step++) {
        await gesture.moveTo(start + Offset(0, 20.0 * step));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // 끌려가는 항목이 손가락을 따라온다.
      expect(find.text('평온'), findsNWidgets(2));
      expect(scroll.pixels, 0);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('켜고 끌어다 놓으면 그 자리로 간다', (tester) async {
      await openEntry(tester);
      expect(left(tester, '커피·카페인'), lessThan(left(tester, '술')));

      await tapKey(tester, 'entry.lifestyle.sort');
      await drag(tester, 'caffeine', 'exercise');

      expect((await savedSlot('lifestyle')).order!.take(4), [
        'alcohol',
        'exercise',
        'caffeine',
        'nap',
      ]);
      expect(left(tester, '술'), lessThan(left(tester, '운동')));
      expect(left(tester, '운동'), lessThan(left(tester, '커피·카페인')));

      // 뒤의 것을 앞으로도 옮긴다.
      await drag(tester, 'nap', 'alcohol');
      expect((await savedSlot('lifestyle')).order!.take(4), [
        'nap',
        'alcohol',
        'exercise',
        'caffeine',
      ]);
    });

    testWidgets('정한 순서는 다음에 열어도 그대로다 — 최근에 쓴 순보다 우선', (tester) async {
      await repository.save(
        DiaryEntry(date: yesterday, tags: {DefaultMoodTags.exercise}),
      );
      await openEntry(tester);
      // 순서를 정하기 전에는 최근에 쓴 운동이 맨 앞이다.
      expect(left(tester, '운동'), lessThan(left(tester, '커피·카페인')));

      await tapKey(tester, 'entry.lifestyle.sort');
      await drag(tester, 'exercise', 'alcohol');
      await openEntry(tester);

      expect(left(tester, '커피·카페인'), lessThan(left(tester, '술')));
      expect(left(tester, '술'), lessThan(left(tester, '운동')));
    });

    testWidgets('지금 상태는 묶음을 가리지 않고 한 줄로 쭉 늘어놓는다', (tester) async {
      await openEntry(tester);
      // 평소에는 묶음마다 줄이 따로다 — 평온(좋은 마음)은 불안(힘든 마음) 아래 줄.
      expect(
        tester.getCenter(find.text('평온')).dy,
        greaterThan(tester.getCenter(find.text('불안')).dy),
      );

      await tapKey(tester, 'entry.mood.sort');

      // 열다섯 개가 한 흐름이다: 힘든 마음의 마지막 항목 바로 옆에 좋은 마음의
      // 첫 항목이 이어진다 (줄을 바꾸지 않는다).
      const ids = [
        'anxious', 'down', 'irritated', 'listless', 'lonely', //
        'calm', 'joyful', 'excited', 'proud', 'grateful', //
        'tired', 'sleepy', 'refreshed', 'heavy', 'headache',
      ];
      for (final id in ids) {
        expect(find.byKey(Key('entry.sort.$id')), findsOneWidget, reason: id);
      }
      expect(pill(tester, 'calm').center.dy, pill(tester, 'lonely').center.dy);
      expect(
        pill(tester, 'calm').left,
        greaterThan(pill(tester, 'lonely').right),
      );
      expect(
        pill(tester, 'tired').center.dy,
        pill(tester, 'grateful').center.dy,
      );
    });

    testWidgets('지금 상태는 다른 묶음의 항목 사이로도 옮긴다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.mood.sort');

      // 불안(힘든 마음)을 평온과 기쁨(좋은 마음) 사이로
      await drag(tester, 'anxious', 'calm');

      expect(await order('mood', 6), [
        'down',
        'irritated',
        'listless',
        'lonely',
        'calm',
        'anxious',
      ]);

      // 끄면 정한 순서 그대로 한 줄로 이어져 보인다.
      await tapKey(tester, 'entry.mood.sort');
      expect(left(tester, '평온'), lessThan(left(tester, '불안')));
      expect(left(tester, '불안'), lessThan(left(tester, '기쁨')));
      expect(
        tester.getCenter(find.text('불안')).dy,
        tester.getCenter(find.text('평온')).dy,
      );

      // 옮겨도 묶음은 그대로다 — 불안은 여전히 힘든 마음으로 센다.
      await tester.tap(find.text('불안'));
      await tester.pump();
      await save(tester);
      expect((await repository.find(today))!.hasNegativeMood, isTrue);

      // 다음에 열어도 그 순서다.
      await openEntry(tester);
      expect(left(tester, '평온'), lessThan(left(tester, '불안')));
      expect(left(tester, '불안'), lessThan(left(tester, '기쁨')));
    });

    testWidgets('한 줄로 정한 뒤에도 더하기·빼기가 된다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.mood.sort');
      await drag(tester, 'anxious', 'calm');
      await tapKey(tester, 'entry.mood.sort');

      await addItem(tester, 'mood', '막막함', slot: 'negative');
      // 새 항목은 맨 뒤에 온다.
      expect(
        tester.getCenter(find.text('막막함')).dy,
        greaterThanOrEqualTo(tester.getCenter(find.text('두통')).dy),
      );

      await tapKey(tester, 'entry.mood.remove');
      await tapKey(tester, 'entry.remove.calm');
      await tapKey(tester, 'entry.mood.remove');
      expect(find.text('평온'), findsNothing);
      expect((await savedSlot('positive')).hidden, {'calm'});

      await tester.tap(find.text('막막함'));
      await tester.pump();
      await save(tester);
      expect((await repository.find(today))!.hasNegativeMood, isTrue);
    });

    testWidgets('다른 카테고리로는 옮겨지지 않는다', (tester) async {
      await openEntry(tester);
      await tapKey(tester, 'entry.lifestyle.sort');

      final start = pill(tester, 'caffeine').center;
      await dragTo(tester, start, tester.getCenter(find.text('평온')));

      expect((await savedSlot('lifestyle')).order, isNull);
      expect((await savedSlot('mood')).order, isNull);
    });

    testWidgets('켠 동안에는 눌러도 골라지지 않는다', (tester) async {
      await openEntry(tester);

      await tapKey(tester, 'entry.lifestyle.sort');
      await tester.tap(find.text('술'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tapKey(tester, 'entry.lifestyle.sort');

      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, '술'))
            .selected,
        isFalse,
      );
    });
  });

  testWidgets('화면을 끝까지 끌어도 늘어나지 않고 위아래로만 움직인다', (tester) async {
    await openEntry(tester);

    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    expect(find.byType(GlowingOverscrollIndicator), findsNothing);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.physics, isA<ClampingScrollPhysics>());
  });

  group('편집 중 다른 카테고리', () {
    testWidgets('−나 =를 켜면 다른 카테고리는 흐려지고 눌리지 않는다', (tester) async {
      await openEntry(tester);
      for (final title in ['수면', '일어났을 때', '지금 상태', '어제 하루']) {
        expect(dimmed(tester, title), isFalse, reason: title);
      }

      await tapKey(tester, 'entry.lifestyle.remove');
      expect(dimmed(tester, '어제 하루'), isFalse);
      for (final title in ['수면', '일어났을 때', '지금 상태']) {
        expect(dimmed(tester, title), isTrue, reason: title);
      }
      await tester.tap(find.text('평온'), warnIfMissed: false);
      await tester.pumpAndSettle();

      // 다른 방식으로 바꾸면 그 방식만 켜진다.
      await tapKey(tester, 'entry.lifestyle.sort');
      expect(find.byKey(const Key('entry.remove.caffeine')), findsNothing);
      expect(find.byKey(const Key('entry.sort.caffeine')), findsOneWidget);
      expect(dimmed(tester, '지금 상태'), isTrue);

      await tapKey(tester, 'entry.lifestyle.sort');
      for (final title in ['수면', '일어났을 때', '지금 상태', '어제 하루']) {
        expect(dimmed(tester, title), isFalse, reason: title);
      }
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, '평온'))
            .selected,
        isFalse,
      );
    });
  });
}
