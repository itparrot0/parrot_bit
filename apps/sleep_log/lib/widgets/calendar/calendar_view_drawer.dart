import 'package:flutter/material.dart';

import '../../domain/domain.dart';

/// 홈의 왼쪽 메뉴 — 달력을 년·월·주·일 중 어느 단위로 볼지 고른다.
class CalendarViewDrawer extends StatelessWidget {
  const CalendarViewDrawer({
    required this.mode,
    required this.onSelected,
    super.key,
  });

  final CalendarViewMode mode;

  /// 고른 보기. 메뉴는 고르면 닫힌다.
  final ValueChanged<CalendarViewMode> onSelected;

  static IconData _icon(CalendarViewMode mode) => switch (mode) {
    CalendarViewMode.year => Icons.date_range,
    CalendarViewMode.month => Icons.calendar_month,
    CalendarViewMode.week => Icons.view_week,
    CalendarViewMode.day => Icons.view_day,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 16, 8),
              child: Text('달력 보기', style: theme.textTheme.titleSmall),
            ),
            for (final option in CalendarViewMode.values)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ListTile(
                  key: Key('drawer.view.${option.name}'),
                  leading: Icon(_icon(option)),
                  title: Text('${option.label} 단위'),
                  trailing: option == mode ? const Icon(Icons.check) : null,
                  selected: option == mode,
                  shape: const StadiumBorder(),
                  onTap: () {
                    Navigator.of(context).pop();
                    if (option != mode) {
                      onSelected(option);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
