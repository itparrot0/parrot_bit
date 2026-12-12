import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../domain/domain.dart';
import 'calendar_span.dart';
import 'stepped_pager.dart';

/// 하루의 기록 전부 — 수면, 일어났을 때, 지금 상태, 어제 하루. 날 단위로 넘긴다.
///
/// 아래 버튼으로 그날의 기록을 쓰거나 고친다([onEdit]).
class DayCalendar extends StatelessWidget {
  const DayCalendar({
    required this.span,
    required this.target,
    this.entries = const {},
    this.onEdit,
    this.initialDate,
    super.key,
  });

  final CalendarSpan span;
  final SleepTarget target;
  final Map<DiaryDate, DiaryEntry> entries;
  final ValueChanged<DiaryDate>? onEdit;

  /// 처음 열 날. 없으면 오늘.
  final DiaryDate? initialDate;

  @override
  Widget build(BuildContext context) {
    final initial = initialDate;
    return SteppedPager(
      count: span.dayCount,
      unit: '날',
      initialIndex: initial == null ? null : span.dayIndexOf(initial),
      labelOf: (index) {
        final date = span.dayAt(index);
        return '${date.year}년 ${date.month}월 ${date.day}일 '
            '(${weekdayName(date)})';
      },
      builder: (context, index) {
        final date = span.dayAt(index);
        return _DayBody(
          date: date,
          entry: entries[date],
          target: target,
          onEdit: onEdit,
        );
      },
    );
  }
}

class _DayBody extends StatelessWidget {
  const _DayBody({
    required this.date,
    required this.entry,
    required this.target,
    required this.onEdit,
  });

  final DiaryDate date;
  final DiaryEntry? entry;
  final SleepTarget target;
  final ValueChanged<DiaryDate>? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = this.entry;
    final onEdit = this.onEdit;

    final button = onEdit == null
        ? null
        : SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const Key('day.edit'),
              onPressed: () => onEdit(date),
              icon: Icon(entry == null ? Icons.edit_outlined : Icons.edit_note),
              label: Text(entry == null ? '기록하기' : '기록 고치기'),
            ),
          );

    if (entry == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          children: [
            Text(
              '아직 기록이 없어요.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            ?button,
          ],
        ),
      );
    }

    final sleep = entry.sleep;
    final moods = [
      for (final tag in entry.tags)
        if (tag.group.isMood) tag,
    ];
    final lifestyle = [
      for (final tag in entry.tags)
        if (!tag.group.isMood) tag,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Section(
            title: '수면',
            child: sleep == null
                ? const Text('수면 기록 없음')
                : Text.rich(
                    key: const Key('day.sleep'),
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatDuration(sleep.duration),
                          style: theme.textTheme.titleLarge,
                        ),
                        const TextSpan(text: '  '),
                        TextSpan(
                          text: target.markFor(sleep.duration).label,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        TextSpan(
                          text: '\n${sleep.bedTime} → ${sleep.wakeTime}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
          ),
          if (entry.rested case final rested?)
            _Section(title: '일어났을 때', child: Text(rested.label)),
          if (moods.isNotEmpty) _Section(title: '지금 상태', child: _Tags(moods)),
          if (lifestyle.isNotEmpty)
            _Section(title: '어제 하루', child: _Tags(lifestyle)),
          const SizedBox(height: 8),
          ?button,
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

/// 읽기 전용 태그 목록.
class _Tags extends StatelessWidget {
  const _Tags(this.tags);

  final List<MoodTag> tags;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in tags)
          Chip(
            label: Text(tag.label),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
      ],
    );
  }
}
