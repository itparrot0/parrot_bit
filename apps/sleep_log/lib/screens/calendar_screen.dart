import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/router.dart';
import '../data/providers.dart';
import '../domain/domain.dart';
import '../widgets/calendar/calendar_month.dart';
import '../widgets/calendar/calendar_span.dart';
import '../widgets/calendar/calendar_view_drawer.dart';
import '../widgets/calendar/day_calendar.dart';
import '../widgets/calendar/month_calendar.dart';
import '../widgets/calendar/week_calendar.dart';
import '../widgets/calendar/year_calendar.dart';
import '../widgets/check_in_prompt.dart';
import '../widgets/safety_banner.dart';

/// 홈 — 월간 달력. 날짜 칸에 z 단계를 표시한다 (PRD §4).
///
/// 안전 배너(PRD §9-2)가 뜨는 유일한 곳이다 — 맨 위, 닫을 수 있게.
///
/// 생각 돌아보기가 꺼져 있으면 앱을 열 때 켤지 한 번 묻는다
/// ([checkInPromptProvider]).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  var _promptScheduled = false;

  /// 해 보기에서 누른 달 — 월간 달력을 그 달로 연다. 메뉴에서 보기를 바꾸면
  /// 지운다(월간 달력은 원래 이번 달로 열린다).
  CalendarMonth? _focusMonth;

  @override
  void initState() {
    super.initState();
    ref.listenManual(checkInPromptProvider, (_, next) {
      if (next.value != true || _promptScheduled) {
        return;
      }
      _promptScheduled = true;
      // 빌드 중에는 창을 띄울 수도, Provider를 바꿀 수도 없다.
      WidgetsBinding.instance.addPostFrameCallback((_) => _askCheckIn());
    }, fireImmediately: true);
  }

  Future<void> _askCheckIn() async {
    if (!mounted) {
      return;
    }
    final prompt = ref.read(checkInPromptProvider.notifier)..markShown();
    final choice = await showCheckInPrompt(context);
    if (choice == null) {
      return;
    }
    try {
      if (choice.dontAskAgain) {
        await prompt.hideForever();
      }
      if (!choice.enable) {
        return;
      }
      final settings = await ref.read(checkInSettingsProvider.future);
      final canNotify = await ref
          .read(checkInSettingsProvider.notifier)
          .set(settings.copyWith(enabled: true));
      if (!canNotify) {
        _showMessage(
          '알림이 허용되지 않았어요. 기기 설정에서 허용하면 받을 수 있어요. '
          '달력의 버튼으로는 언제든 할 수 있어요.',
        );
      }
    } on Object {
      _showMessage('저장하지 못했어요. 설정에서 다시 시도해 주세요.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final entries = ref.watch(diaryEntriesProvider);
    final target = ref.watch(sleepTargetProvider);
    final banner = ref.watch(safetyBannerProvider).value ?? SafetyAdvice.none;
    final view = CalendarView.from(
      entries: entries.value ?? const [],
      target: target,
      today: today,
    );

    final mode =
        ref.watch(calendarViewModeProvider).value ??
        CalendarViewMode.defaultMode;

    return Scaffold(
      drawer: CalendarViewDrawer(
        mode: mode,
        onSelected: (selected) {
          // 메뉴에서 고르면 그 단위의 "지금"으로 연다.
          setState(() => _focusMonth = null);
          ref.read(calendarViewModeProvider.notifier).set(selected);
        },
      ),
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            key: const Key('calendar.menu'),
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
            tooltip: '달력 보기',
          ),
        ),
        title: const Text('슬립로그'),
        actions: [
          IconButton(
            onPressed: () => context.pushNamed(Routes.report),
            icon: const Icon(Icons.insights_outlined),
            tooltip: '리포트',
          ),
          IconButton(
            onPressed: () => context.pushNamed(Routes.settings),
            icon: const Icon(Icons.settings_outlined),
            tooltip: '설정',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              if (banner != SafetyAdvice.none)
                SafetyBannerCard(
                  advice: banner,
                  onDismiss: () =>
                      ref.read(safetyBannerProvider.notifier).dismiss(),
                ),
              // 오늘 기록이 없을 때만 (screen-flow §5). 기록을 읽기 전에는
              // 띄우지 않는다 — 떴다가 사라지면 깜박인다.
              if (entries.hasValue && !view.hasTodayEntry)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _openEntry(context, today),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('오늘 기록'),
                    ),
                  ),
                ),
              if (ref.watch(checkInSettingsProvider).value?.enabled ?? false)
                _CheckInButton(today: today),
              _buildCalendar(
                context,
                mode: mode,
                view: view,
                entries: entries.value ?? const [],
                target: target,
                today: today,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 고른 단위의 달력. 넘길 수 있는 범위는 네 보기가 같다 — 가장 오래된 기록의
  /// 달(최소 [CalendarView.minimumMonthsBack]달 전)부터 오늘까지.
  ///
  /// 범위가 바뀌면(가장 오래된 기록이 바뀔 때만) 달력을 새로 만든다 — key.
  Widget _buildCalendar(
    BuildContext context, {
    required CalendarViewMode mode,
    required CalendarView view,
    required List<DiaryEntry> entries,
    required SleepTarget target,
    required DiaryDate today,
  }) {
    final span = CalendarSpan.monthsBack(
      today: today,
      monthsBack: view.monthsBack,
    );
    final byDate = {for (final entry in entries) entry.date: entry};
    void openEntry(DiaryDate date) => _openEntry(context, date);

    return switch (mode) {
      CalendarViewMode.year => YearCalendar(
        key: ValueKey(('year', view.monthsBack)),
        span: span,
        records: view.records,
        // 달을 누르면 그 달의 월간 달력으로 간다.
        onMonthTap: (month) {
          setState(() => _focusMonth = month);
          ref
              .read(calendarViewModeProvider.notifier)
              .set(CalendarViewMode.month);
        },
      ),
      CalendarViewMode.month => MonthCalendar(
        key: ValueKey(('month', view.monthsBack, _focusMonth)),
        today: today,
        records: view.records,
        monthsBack: view.monthsBack,
        initialMonth: _focusMonth,
        onDateTap: openEntry,
      ),
      CalendarViewMode.week => WeekCalendar(
        key: ValueKey(('week', view.monthsBack)),
        span: span,
        target: target,
        entries: byDate,
        onDateTap: openEntry,
      ),
      CalendarViewMode.day => DayCalendar(
        key: ValueKey(('day', view.monthsBack)),
        span: span,
        target: target,
        entries: byDate,
        onEdit: openEntry,
      ),
    };
  }

  void _openEntry(BuildContext context, DiaryDate date) {
    context.pushNamed(Routes.entry, pathParameters: {'date': date.toIso()});
  }
}

/// 지금 시간대의 생각 돌아보기로 가는 버튼. 기능을 켰을 때만 보인다.
class _CheckInButton extends ConsumerWidget {
  const _CheckInButton({required this.today});

  final DiaryDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slot = CheckInSlot.at(ref.watch(clockProvider)());
    final done =
        ref
            .watch(checkInsProvider)
            .value
            ?.any((c) => c.date == today && c.slot == slot) ??
        false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => context.pushNamed(
            Routes.checkIn,
            pathParameters: {'date': today.toIso(), 'slot': slot.name},
          ),
          icon: Icon(
            done ? Icons.check_circle_outline : Icons.self_improvement,
          ),
          label: Text('${slot.label}의 생각 돌아보기${done ? ' · 남겼어요' : ''}'),
        ),
      ),
    );
  }
}

/// 기록 목록을 달력이 그릴 값으로 바꾼 것. 위젯 없이 테스트할 수 있게 분리했다.
@immutable
final class CalendarView {
  const CalendarView({
    required this.records,
    required this.hasTodayEntry,
    required this.monthsBack,
  });

  factory CalendarView.from({
    required List<DiaryEntry> entries,
    required SleepTarget target,
    required DiaryDate today,
  }) {
    final records = {
      for (final entry in entries) entry.date: entry.markWith(target),
    };
    final earliest = entries.isEmpty ? null : entries.first.date;
    return CalendarView(
      records: records,
      hasTodayEntry: records.containsKey(today),
      monthsBack: monthsBackFor(earliest: earliest, today: today),
    );
  }

  /// 기록이 없어도 1년 전 달까지는 넘길 수 있다. 앱을 막 시작한 사람이 지난
  /// 1년의 수면을 거슬러 적을 수 있어야 한다. (넘길 수 있는 달에 기록이 있어야
  /// 그 달로 갈 수 있다면, 과거 기록은 영영 넣을 수 없다.)
  static const int minimumMonthsBack = 12;

  /// [MonthCalendar.records]에 그대로 넣는다.
  final Map<DiaryDate, SleepMark?> records;

  final bool hasTodayEntry;

  /// 뒤로 넘길 수 있는 개월 수. 가장 오래된 기록의 달까지, 최소
  /// [minimumMonthsBack].
  final int monthsBack;

  /// [earliest]가 속한 달부터 [today]의 달까지 몇 달인가. 최소
  /// [minimumMonthsBack]. 기기 시계가 되돌아가 기록이 오늘보다 미래여도
  /// 최소값으로 둔다.
  static int monthsBackFor({
    required DiaryDate? earliest,
    required DiaryDate today,
  }) {
    if (earliest == null) {
      return minimumMonthsBack;
    }
    final months =
        (today.year - earliest.year) * 12 + (today.month - earliest.month);
    return months < minimumMonthsBack ? minimumMonthsBack : months;
  }
}
