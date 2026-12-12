import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_log/domain/domain.dart';
import 'package:sleep_log/widgets/clock_time_picker.dart';

void main() {
  const hourSelect = Key('clockPicker.hourSelect');
  const minuteSelect = Key('clockPicker.minuteSelect');
  const menu = Key('clockPicker.menu');
  const modeToggle = Key('clockPicker.modeToggle');
  const hourField = Key('clockPicker.hourField');
  const minuteField = Key('clockPicker.minuteField');

  ClockTime? result;

  Future<void> openPicker(WidgetTester tester, ClockTime initial) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await pickClockTime(
                context,
                initial: initial,
                helpText: '잠든 시각',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// 목록을 열어 [label] 항목을 고른다.
  Future<void> select(WidgetTester tester, Key dropdown, String label) async {
    await tester.tap(find.byKey(dropdown));
    await tester.pumpAndSettle();
    // 네 칸만 보이므로, 펼친 목록을 항목까지 스크롤한 뒤 누른다.
    final item = find.descendant(
      of: find.byKey(menu),
      matching: find.text(label),
    );
    await tester.scrollUntilVisible(
      item,
      48,
      scrollable: find.descendant(
        of: find.byKey(menu),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
  }

  bool confirmEnabled(WidgetTester tester) =>
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '확인'))
          .onPressed !=
      null;

  testWidgets('목록 방식으로 열리고 자정은 00시다 — 오전·오후가 없다', (tester) async {
    await openPicker(tester, ClockTime(0, 30));

    expect(find.text('잠든 시각'), findsOneWidget);
    expect(find.byKey(hourSelect), findsOneWidget);
    expect(find.byKey(hourField), findsNothing);
    expect(find.text('00'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('오전'), findsNothing);
    expect(find.text('AM'), findsNothing);

    await confirm(tester);
    expect(result, ClockTime(0, 30));
  });

  testWidgets('목록에서 시와 분을 고른다', (tester) async {
    await openPicker(tester, ClockTime(22, 10));

    await select(tester, hourSelect, '23');
    await select(tester, minuteSelect, '12');
    await confirm(tester);

    expect(result, ClockTime(23, 12));
  });

  testWidgets('펼친 목록은 고른 값부터 네 칸만 보이고 나머지는 스크롤한다', (tester) async {
    await openPicker(tester, ClockTime(22, 10));

    List<String> shown() {
      final area = tester.getRect(find.byKey(menu));
      return [
        for (final text in tester.widgetList<Text>(
          find.descendant(of: find.byKey(menu), matching: find.byType(Text)),
        ))
          if (area.contains(
            tester.getCenter(
              find.descendant(
                of: find.byKey(menu),
                matching: find.text(text.data!),
              ),
            ),
          ))
            text.data!,
      ];
    }

    await tester.tap(find.byKey(minuteSelect));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(menu)).height, 4 * 48);
    expect(shown(), ['10', '11', '12', '13']);

    await tester.drag(find.byKey(menu), const Offset(0, -96));
    await tester.pumpAndSettle();
    expect(shown(), ['12', '13', '14', '15']);
    // 목록 밖(대화상자 안)을 누르면 목록만 닫힌다.
    await tester.tap(find.text('잠든 시각'));
    await tester.pumpAndSettle();

    // 끝 쪽 값이면 마지막 네 칸이 보인다.
    expect(find.byKey(menu), findsNothing);
    await tester.tap(find.byKey(hourSelect));
    await tester.pumpAndSettle();
    expect(shown(), ['20', '21', '22', '23']);
  });

  testWidgets('키보드 방식으로 바꿔 적는다', (tester) async {
    await openPicker(tester, ClockTime(22, 10));

    await tester.tap(find.byKey(modeToggle));
    await tester.pumpAndSettle();
    expect(find.byKey(hourSelect), findsNothing);
    // 목록에서 보던 값이 그대로 채워져 있다.
    expect(find.widgetWithText(TextField, '22'), findsOneWidget);
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);

    await tester.enterText(find.byKey(hourField), '7');
    await tester.enterText(find.byKey(minuteField), '05');
    await tester.pump();
    await confirm(tester);

    expect(result, ClockTime(7, 5));
  });

  testWidgets('범위를 벗어나거나 비어 있으면 확인할 수 없다', (tester) async {
    await openPicker(tester, ClockTime(22, 10));
    await tester.tap(find.byKey(modeToggle));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(hourField), '24');
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);

    await tester.enterText(find.byKey(hourField), '23');
    await tester.enterText(find.byKey(minuteField), '60');
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);

    await tester.enterText(find.byKey(minuteField), '');
    await tester.pump();
    expect(confirmEnabled(tester), isFalse);

    await tester.enterText(find.byKey(minuteField), '59');
    await tester.pump();
    expect(confirmEnabled(tester), isTrue);
  });

  testWidgets('키보드로 적은 값이 목록 방식으로 넘어온다 — 잘못 적은 칸은 이전 값', (tester) async {
    await openPicker(tester, ClockTime(22, 10));
    await tester.tap(find.byKey(modeToggle));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(hourField), '6');
    await tester.enterText(find.byKey(minuteField), '99');
    await tester.pump();
    await tester.tap(find.byKey(modeToggle));
    await tester.pumpAndSettle();
    await confirm(tester);

    expect(result, ClockTime(6, 10));
  });

  testWidgets('취소하면 null을 돌려준다', (tester) async {
    await openPicker(tester, ClockTime(23, 10));
    await select(tester, hourSelect, '22');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(result, isNull);
  });
}
