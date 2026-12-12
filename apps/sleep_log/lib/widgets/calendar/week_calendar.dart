import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../domain/domain.dart';
import 'calendar_span.dart';
import 'stepped_pager.dart';

/// 한 주의 이레를 줄마다 — z 표시, 수면시간, 그날 남긴 것. 주 단위로 넘긴다.
///
/// 날을 누르면 그날의 기록으로 간다([onDateTap]). 미래는 누를 수 없다.
class WeekCalendar extends StatelessWidget {
  const WeekCalendar({
    required this.span,
    required this.target,
    this.entries = const {},
    this.onDateTap,
    this.initialDate,
    super.key,
  });

  final CalendarSpan span;
  final SleepTarget target;
  final Map<DiaryDate, DiaryEntry> entries;
  final ValueChanged<DiaryDate>? onDateTap;

  /// 처음 열 주에 든 날. 없으면 이번 주.
  final DiaryDate? initialDate;

  static String _label(DiaryDate start) {
    final end = start.addDays(6);
    final sameMonth = start.month == end.month;
    final sameYear = start.year == end.year;
    final to = sameMonth
        ? '${end.day}일'
        : sameYear
        ? '${end.month}월 ${end.day}일'
        : '${end.year}년 ${end.month}월 ${end.day}일';
    return '${start.year}년 ${start.month}월 ${start.day}일 ~ $to';
  }

  @override
  Widget build(BuildContext context) {
    final initial = initialDate;
    return SteppedPager(
      count: span.weekCount,
      unit: '주',
      initialIndex: initial == null ? null : span.weekIndexOf(initial),
      labelOf: (index) => _label(span.weekAt(index)),
      builder: (context, index) {
        final start = span.weekAt(index);
        return Column(
          children: [
            for (var offset = 0; offset < 7; offset++)
              _DayRow(
                date: start.addDays(offset),
                span: span,
                entry: entries[start.addDays(offset)],
                target: target,
                onTap: onDateTap,
              ),
          ],
        );
      },
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.date,
    required this.span,
    required this.entry,
    required this.target,
    required this.onTap,
  });

  final DiaryDate date;
  final CalendarSpan span;
  final DiaryEntry? entry;
  final SleepTarget target;
  final ValueChanged<DiaryDate>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isFuture = date.isAfter(span.today);
    final isToday = date == span.today;
    final entry = this.entry;
    final sleep = entry?.sleepDuration;
    final notes = [
      ?entry?.rested?.label,
      for (final tag in entry?.tags ?? const <MoodTag>{}) tag.label,
    ];

    final dayStyle = theme.textTheme.titleSmall?.copyWith(
      color: isFuture
          ? colors.onSurface.withValues(alpha: 0.32)
          : (isToday ? colors.primary : null),
      fontWeight: isToday ? FontWeight.w700 : null,
    );

    return InkWell(
      key: Key('week.day.${date.toIso()}'),
      onTap: isFuture || onTap == null ? null : () => onTap!(date),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              child: Text(
                '${date.day} (${weekdayName(date)})',
                style: dayStyle,
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                isFuture ? '' : (entry?.markWith(target)?.label ?? '–'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: isFuture
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sleep == null
                              ? (entry == null ? '기록 없음' : '수면 기록 없음')
                              : formatDuration(sleep),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: entry == null
                                ? colors.onSurfaceVariant
                                : null,
                          ),
                        ),
                        if (notes.isNotEmpty)
                          Text(
                            notes.join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
