/// 홈 달력을 어느 단위로 보는가. 왼쪽 메뉴에서 고르고, 다음에 열어도 그대로다.
enum CalendarViewMode {
  /// 한 해의 열두 달을 한 화면에. 몇 달에 걸친 흐름을 본다.
  year('년'),

  /// 한 달 (기본).
  month('월'),

  /// 한 주의 이레를 줄마다 — 수면시간과 그날 남긴 것을 함께.
  week('주'),

  /// 하루의 기록 전부.
  day('일');

  const CalendarViewMode(this.label);

  final String label;

  static const CalendarViewMode defaultMode = month;

  static CalendarViewMode? tryParse(String? name) {
    for (final mode in values) {
      if (mode.name == name) {
        return mode;
      }
    }
    return null;
  }
}
