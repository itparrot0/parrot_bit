import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_log/domain/domain.dart';
import 'package:sleep_log/widgets/calendar/calendar_month.dart';
import 'package:sleep_log/widgets/calendar/calendar_span.dart';
import 'package:sleep_log/widgets/calendar/day_calendar.dart';
import 'package:sleep_log/widgets/calendar/month_calendar.dart';
import 'package:sleep_log/widgets/calendar/week_calendar.dart';
import 'package:sleep_log/widgets/calendar/year_calendar.dart';

/// 2026-11-22는 일요일이다.
const _today = DiaryDate(2026, 11, 22);
final _target = SleepTarget(const Duration(hours: 7));
final _span = CalendarSpan.monthsBack(today: _today, monthsBack: 12);

DiaryEntry _entry(
  DiaryDate date, {
  int bedHour = 23,
  int wakeHour = 6,
  Set<MoodTag> tags = const {},
  RestFeeling? rested,
}) => DiaryEntry(
  date: date,
  sleep: SleepSession(
    bedTime: ClockTime(bedHour, 0),
    wakeTime: ClockTime(wakeHour, 0),
  ),
  tags: tags,
  rested: rested,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: SizedBox(width: 400, child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapTooltip(WidgetTester tester, String tooltip) async {
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}

void main() {
  group('CalendarSpan', () {
    test('월간 달력과 같은 범위 — monthsBack달 전의 1일부터 오늘까지', () {
      expect(_span.first, const DiaryDate(2025, 11, 1));
      expect(_span.dayAt(0), const DiaryDate(2025, 11, 1));
      expect(_span.dayAt(_span.dayCount - 1), _today);
      expect(_span.dayIndexOf(_today), _span.dayCount - 1);
    });

    test('주는 일요일부터 — 범위 첫날이 든 주부터 이번 주까지', () {
      // 2025-11-01은 토요일 → 그 주는 10-26(일)부터.
      expect(_span.weekAt(0), const DiaryDate(2025, 10, 26));
      expect(_span.weekAt(_span.weekCount - 1), _today);
      expect(
        _span.weekStartOf(const DiaryDate(2026, 11, 21)),
        const DiaryDate(2026, 11, 15),
      );
      expect(_span.weekIndexOf(_today), _span.weekCount - 1);
    });

    test('서머타임이 있어도 날 수가 어긋나지 않는다', () {
      expect(
        CalendarSpan.daysBetween(
          const DiaryDate(2026, 3, 1),
          const DiaryDate(2026, 4, 1),
        ),
        31,
      );
    });

    test('해는 범위 첫해부터 올해까지, 범위 밖의 달은 누를 수 없다', () {
      expect(_span.yearCount, 2);
      expect(_span.yearAt(0), 2025);
      expect(_span.containsMonth(const CalendarMonth(2025, 10)), isFalse);
      expect(_span.containsMonth(const CalendarMonth(2025, 11)), isTrue);
      expect(_span.containsMonth(const CalendarMonth(2026, 12)), isFalse);
    });
  });

  group('YearCalendar', () {
    testWidgets('올해로 열리고 열두 달이 보인다', (tester) async {
      await _pump(tester, YearCalendar(span: _span));

      expect(find.text('2026년'), findsOneWidget);
      for (var month = 1; month <= 12; month++) {
        expect(find.text('$month월'), findsOneWidget);
      }
      expect(find.byTooltip('다음 해'), findsNothing);
    });

    testWidgets('달을 누르면 그 달을 알린다 — 범위 밖의 달은 눌리지 않는다', (tester) async {
      CalendarMonth? tapped;
      await _pump(
        tester,
        YearCalendar(span: _span, onMonthTap: (month) => tapped = month),
      );

      await tester.tap(find.byKey(const Key('year.month.2026-3')));
      expect(tapped, const CalendarMonth(2026, 3));

      tapped = null;
      await tester.tap(find.byKey(const Key('year.month.2026-12')));
      expect(tapped, isNull, reason: '미래의 달');

      await _tapTooltip(tester, '이전 해');
      expect(find.text('2025년'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_left),
            )
            .onPressed,
        isNull,
        reason: '범위 첫해에서는 더 가지 않는다',
      );
      await tester.tap(find.byKey(const Key('year.month.2025-10')));
      expect(tapped, isNull, reason: '범위 이전의 달');
      await tester.tap(find.byKey(const Key('year.month.2025-11')));
      expect(tapped, const CalendarMonth(2025, 11));
    });
  });

  group('MonthCalendar.initialMonth', () {
    testWidgets('고른 달로 열린다', (tester) async {
      await _pump(
        tester,
        MonthCalendar(
          today: _today,
          monthsBack: 12,
          initialMonth: const CalendarMonth(2026, 3),
        ),
      );

      expect(find.text('2026년 3월'), findsOneWidget);
      await _tapTooltip(tester, '오늘');
      expect(find.text('2026년 11월'), findsOneWidget);
    });
  });

  group('WeekCalendar', () {
    testWidgets('이번 주의 이레를 보여 주고, 기록한 날은 z 표시와 시간을 쓴다', (tester) async {
      await _pump(
        tester,
        WeekCalendar(
          span: _span,
          target: _target,
          entries: {
            const DiaryDate(2026, 11, 20): _entry(
              const DiaryDate(2026, 11, 20),
              tags: {DefaultMoodTags.calm},
              rested: RestFeeling.rested,
            ),
            const DiaryDate(2026, 11, 21): DiaryEntry(
              date: const DiaryDate(2026, 11, 21),
              tags: {DefaultMoodTags.tired},
            ),
          },
        ),
      );

      expect(find.text('2026년 11월 22일 ~ 28일'), findsOneWidget);
      // 22일(일)이 이번 주 첫날이고 나머지는 미래다.
      expect(find.text('22 (일)'), findsOneWidget);
      expect(find.text('기록 없음'), findsOneWidget);

      await _tapTooltip(tester, '이전 주');
      expect(find.text('2026년 11월 15일 ~ 21일'), findsOneWidget);
      expect(find.text('20 (금)'), findsOneWidget);
      expect(find.text('zzZ'), findsOneWidget);
      expect(find.text('7시간'), findsOneWidget);
      expect(find.text('개운했어요 · 평온'), findsOneWidget);
      expect(find.text('수면 기록 없음'), findsOneWidget);
      expect(find.text('기록 없음'), findsNWidgets(5));
    });

    testWidgets('날을 누르면 그날을 알리고, 미래는 눌리지 않는다', (tester) async {
      DiaryDate? tapped;
      await _pump(
        tester,
        WeekCalendar(
          span: _span,
          target: _target,
          onDateTap: (date) => tapped = date,
        ),
      );

      await tester.tap(find.byKey(const Key('week.day.2026-11-25')));
      expect(tapped, isNull);
      await tester.tap(find.byKey(const Key('week.day.2026-11-22')));
      expect(tapped, _today);
    });

    testWidgets('쓸어 넘기고, 범위 첫 주에서는 더 가지 않는다', (tester) async {
      await _pump(tester, WeekCalendar(span: _span, target: _target));

      await tester.fling(find.text('22 (일)'), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2026년 11월 15일 ~ 21일'), findsOneWidget);

      await tester.fling(find.text('15 (일)'), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2026년 11월 22일 ~ 28일'), findsOneWidget);

      for (var i = 0; i < _span.weekCount; i++) {
        if (find.byTooltip('이전 주').evaluate().isEmpty) {
          break;
        }
        final button = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.chevron_left),
        );
        if (button.onPressed == null) {
          break;
        }
        await _tapTooltip(tester, '이전 주');
      }
      // 해를 넘는 주는 끝 날짜에 해를 붙인다.
      expect(find.text('2025년 10월 26일 ~ 11월 1일'), findsOneWidget);
    });
  });

  group('DayCalendar', () {
    testWidgets('기록 없는 날은 기록하기, 있는 날은 내용과 기록 고치기', (tester) async {
      DiaryDate? edited;
      await _pump(
        tester,
        DayCalendar(
          span: _span,
          target: _target,
          entries: {
            const DiaryDate(2026, 11, 21): _entry(
              const DiaryDate(2026, 11, 21),
              bedHour: 0,
              wakeHour: 4,
              tags: {DefaultMoodTags.anxious, DefaultMoodTags.caffeine},
              rested: RestFeeling.unrested,
            ),
          },
          onEdit: (date) => edited = date,
        ),
      );

      expect(find.text('2026년 11월 22일 (일)'), findsOneWidget);
      expect(find.text('아직 기록이 없어요.'), findsOneWidget);
      await tester.tap(find.text('기록하기'));
      expect(edited, _today);

      await _tapTooltip(tester, '이전 날');
      expect(find.text('2026년 11월 21일 (토)'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('day.sleep')))
            .textSpan!
            .toPlainText(),
        '4시간  z\n00:00 → 04:00',
      );
      expect(find.text('덜 풀렸어요'), findsOneWidget);
      expect(find.widgetWithText(Chip, '불안'), findsOneWidget);
      expect(find.widgetWithText(Chip, '커피·카페인'), findsOneWidget);
      expect(find.text('지금 상태'), findsOneWidget);
      expect(find.text('어제 하루'), findsOneWidget);

      await tester.tap(find.text('기록 고치기'));
      expect(edited, const DiaryDate(2026, 11, 21));
    });
  });
}
