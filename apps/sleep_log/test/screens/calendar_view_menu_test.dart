import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_log/data/providers.dart';
import 'package:sleep_log/data/settings_repository.dart';
import 'package:sleep_log/domain/domain.dart';
import 'package:sleep_log/screens/calendar_screen.dart';

/// 홈의 왼쪽 메뉴 — 달력 보기 단위(년·월·주·일).
void main() {
  const today = DiaryDate(2026, 11, 22);
  late InMemoryKeyValueStore store;

  setUp(() => store = InMemoryKeyValueStore());

  /// 앱을 연다 — 같은 저장소로 다시 부르면 다음 실행이다.
  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          todayProvider.overrideWithValue(today),
          keyValueStoreProvider.overrideWithValue(store),
          diaryEntriesProvider.overrideWith((ref) => Stream.value(const [])),
          sleepTargetProvider.overrideWithValue(
            SleepTarget(const Duration(hours: 7)),
          ),
          safetyBannerProvider.overrideWith(_NoBanner.new),
          checkInPromptProvider.overrideWith(_NoPrompt.new),
          checkInsProvider.overrideWith((ref) => Stream.value(const [])),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 22, 9)),
        ],
        child: const MaterialApp(home: CalendarScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, CalendarViewMode mode) async {
    await tester.tap(find.byKey(const Key('calendar.menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('drawer.view.${mode.name}')));
    await tester.pumpAndSettle();
  }

  testWidgets('처음에는 월 단위, 메뉴에 네 가지 보기가 있다', (tester) async {
    await launch(tester);
    expect(find.text('2026년 11월'), findsOneWidget);

    await tester.tap(find.byKey(const Key('calendar.menu')));
    await tester.pumpAndSettle();

    expect(find.text('달력 보기'), findsWidgets);
    for (final label in ['년 단위', '월 단위', '주 단위', '일 단위']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('drawer.view.month')))
          .selected,
      isTrue,
    );
  });

  testWidgets('고르면 메뉴가 닫히고 그 단위로 보인다', (tester) async {
    await launch(tester);

    await choose(tester, CalendarViewMode.year);
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('2026년'), findsOneWidget);
    expect(find.text('3월'), findsOneWidget);

    await choose(tester, CalendarViewMode.week);
    expect(find.text('2026년 11월 22일 ~ 28일'), findsOneWidget);

    await choose(tester, CalendarViewMode.day);
    expect(find.text('2026년 11월 22일 (일)'), findsOneWidget);

    await choose(tester, CalendarViewMode.month);
    expect(find.text('2026년 11월'), findsOneWidget);
  });

  testWidgets('고른 보기는 다음에 열어도 그대로다', (tester) async {
    await launch(tester);
    await choose(tester, CalendarViewMode.week);

    expect(
      await SettingsRepository(store).loadCalendarViewMode(),
      CalendarViewMode.week,
    );
    await launch(tester);
    expect(find.text('2026년 11월 22일 ~ 28일'), findsOneWidget);
  });

  testWidgets('해 보기에서 달을 누르면 그 달의 월간 달력으로 간다', (tester) async {
    await launch(tester);
    await choose(tester, CalendarViewMode.year);

    await tester.tap(find.byKey(const Key('year.month.2026-4')));
    await tester.pumpAndSettle();

    expect(find.text('2026년 4월'), findsOneWidget);
    expect(
      await SettingsRepository(store).loadCalendarViewMode(),
      CalendarViewMode.month,
    );

    // 메뉴에서 월 단위를 다시 고르면 이번 달로 돌아온다.
    await choose(tester, CalendarViewMode.year);
    await choose(tester, CalendarViewMode.month);
    expect(find.text('2026년 11월'), findsOneWidget);
  });

  testWidgets('저장된 값을 읽을 수 없으면 월 단위', (tester) async {
    await store.setString(SettingsRepository.calendarViewModeKey, 'decade');
    await launch(tester);

    expect(find.text('2026년 11월'), findsOneWidget);
  });
}

class _NoBanner extends SafetyBanner {
  @override
  Future<SafetyAdvice> build() async => SafetyAdvice.none;
}

class _NoPrompt extends CheckInPrompt {
  @override
  Future<bool> build() async => false;
}
