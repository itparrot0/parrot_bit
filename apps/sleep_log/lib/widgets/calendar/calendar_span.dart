import '../../domain/domain.dart';
import 'calendar_month.dart';

/// 달력이 넘길 수 있는 기간 — [first]부터 [today]까지. 해·주·날 보기의 페이지
/// 계산을 한 곳에 둔다. 순수 Dart라 위젯 없이 테스트한다.
final class CalendarSpan {
  CalendarSpan({
    required this.first,
    required this.today,
    this.firstWeekday = DateTime.sunday,
  }) : assert(!first.isAfter(today), 'first는 today보다 늦을 수 없다');

  /// 월간 달력과 같은 범위 — [monthsBack]달 전의 1일부터.
  factory CalendarSpan.monthsBack({
    required DiaryDate today,
    required int monthsBack,
    int firstWeekday = DateTime.sunday,
  }) => CalendarSpan(
    first: CalendarMonth.of(today).addMonths(-monthsBack).firstDay,
    today: today,
    firstWeekday: firstWeekday,
  );

  final DiaryDate first;
  final DiaryDate today;
  final int firstWeekday;

  /// [a]에서 [b]까지 며칠. 서머타임에 흔들리지 않게 UTC로 센다.
  static int daysBetween(DiaryDate a, DiaryDate b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  // ── 날 ──
  int get dayCount => daysBetween(first, today) + 1;
  DiaryDate dayAt(int index) => first.addDays(index);
  int dayIndexOf(DiaryDate date) => daysBetween(first, date);

  // ── 주 ──
  /// [date]가 든 주의 첫날.
  DiaryDate weekStartOf(DiaryDate date) =>
      date.addDays(-((date.toDateTime().weekday - firstWeekday + 7) % 7));

  int get weekCount =>
      daysBetween(weekStartOf(first), weekStartOf(today)) ~/ 7 + 1;

  /// [index]번째 주의 첫날.
  DiaryDate weekAt(int index) => weekStartOf(first).addDays(index * 7);

  int weekIndexOf(DiaryDate date) =>
      daysBetween(weekStartOf(first), weekStartOf(date)) ~/ 7;

  // ── 해 ──
  int get yearCount => today.year - first.year + 1;
  int yearAt(int index) => first.year + index;

  /// [month]가 넘길 수 있는 범위 안인가 (해 보기에서 누를 수 있는 달).
  bool containsMonth(CalendarMonth month) =>
      month.compareTo(CalendarMonth.of(first)) >= 0 &&
      month.compareTo(CalendarMonth.of(today)) <= 0;
}

/// 요일 이름 (`월`…`일`).
String weekdayName(DiaryDate date) =>
    const ['월', '화', '수', '목', '금', '토', '일'][date.toDateTime().weekday - 1];
