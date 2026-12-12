import 'package:flutter/material.dart';

import '../../domain/domain.dart';
import 'calendar_month.dart';
import 'calendar_span.dart';
import 'stepped_pager.dart';

/// 한 해의 열두 달을 한 화면에 — 해 단위로 넘긴다.
///
/// 칸이 작아 날짜 숫자와 z 글자는 쓰지 않는다. 대신 **점의 크기가 수면량이다**
/// (`z`가 가장 작고 `zzZZ`가 가장 크다) — 월간 달력처럼 색은 모두 같고 길이(크기)로
/// 양을 드러낸다. 태그만 남긴 날은 속이 빈 점이다.
///
/// 달을 누르면 그 달의 월간 달력으로 간다([onMonthTap]).
class YearCalendar extends StatelessWidget {
  const YearCalendar({
    required this.span,
    this.records = const {},
    this.onMonthTap,
    super.key,
  });

  final CalendarSpan span;

  /// [MonthGrid.records]와 같은 규칙.
  final Map<DiaryDate, SleepMark?> records;

  final ValueChanged<CalendarMonth>? onMonthTap;

  @override
  Widget build(BuildContext context) {
    return SteppedPager(
      count: span.yearCount,
      unit: '해',
      labelOf: (index) => '${span.yearAt(index)}년',
      builder: (context, index) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const columns = 3;
            final width = constraints.maxWidth / columns;
            final year = span.yearAt(index);
            return Wrap(
              children: [
                for (var month = 1; month <= 12; month++)
                  SizedBox(
                    width: width,
                    child: _MiniMonth(
                      month: CalendarMonth(year, month),
                      span: span,
                      records: records,
                      onTap: onMonthTap,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.month,
    required this.span,
    required this.records,
    required this.onTap,
  });

  final CalendarMonth month;
  final CalendarSpan span;
  final Map<DiaryDate, SleepMark?> records;
  final ValueChanged<CalendarMonth>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = span.containsMonth(month);
    final isThisMonth = month == CalendarMonth.of(span.today);
    final dates = month.gridDates(firstWeekday: span.firstWeekday);

    final body = Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${month.month}월',
            style: theme.textTheme.labelLarge?.copyWith(
              color: isThisMonth ? colors.primary : null,
              fontWeight: isThisMonth ? FontWeight.w700 : null,
            ),
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final cell = constraints.maxWidth / CalendarMonth.columnCount;
              return Column(
                children: [
                  for (var row = 0; row < CalendarMonth.rowCount; row++)
                    Row(
                      children: [
                        for (
                          var col = 0;
                          col < CalendarMonth.columnCount;
                          col++
                        )
                          SizedBox.square(
                            dimension: cell,
                            child: _dot(
                              context,
                              dates[row * CalendarMonth.columnCount + col],
                              cell,
                            ),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );

    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: InkWell(
        key: Key('year.month.${month.year}-${month.month}'),
        borderRadius: BorderRadius.circular(8),
        onTap: enabled && onTap != null ? () => onTap!(month) : null,
        child: body,
      ),
    );
  }

  Widget? _dot(BuildContext context, DiaryDate date, double cell) {
    if (!month.contains(date) || date.isAfter(span.today)) {
      return null;
    }
    final colors = Theme.of(context).colorScheme;
    final isToday = date == span.today;
    final hasRecord = records.containsKey(date);
    final mark = records[date];

    Widget? dot;
    if (mark != null) {
      // 수면량이 많을수록 큰 점 — z 표시의 길이와 같은 뜻이다.
      final size = cell * (0.3 + 0.13 * mark.index);
      dot = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.onSurface,
        ),
      );
    } else if (hasRecord) {
      dot = Container(
        width: cell * 0.35,
        height: cell * 0.35,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: colors.onSurfaceVariant),
        ),
      );
    } else {
      dot = Container(
        width: 2,
        height: 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.onSurfaceVariant.withValues(alpha: 0.3),
        ),
      );
    }
    return Center(
      child: isToday
          ? Container(
              width: cell * 0.95,
              height: cell * 0.95,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.primary),
              ),
              child: dot,
            )
          : dot,
    );
  }
}
