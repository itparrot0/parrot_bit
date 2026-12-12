import 'package:core_storage/core_storage.dart';

import '../domain/domain.dart';

/// 설정값 저장. 도메인 없는 단순 값이라 `core_storage`(key-value)를 쓴다
/// (docs/prd/sleep_log.md §9-3). 키 이름은 이 앱이 소유한다.
final class SettingsRepository {
  SettingsRepository(this._store);

  static const String targetMinutesKey = 'sleep_log.target_minutes';
  static const String safetyNoticeKey = 'sleep_log.safety_notice_enabled';
  static const String restShownKey = 'sleep_log.safety_rest_last_shown';
  static const String supportShownKey = 'sleep_log.safety_support_last_shown';
  static const String checkInEnabledKey = 'sleep_log.check_in_enabled';
  static const String checkInMorningKey = 'sleep_log.check_in_morning_minute';
  static const String checkInAfternoonKey =
      'sleep_log.check_in_afternoon_minute';
  static const String entryPaletteKey = 'sleep_log.entry_palette';
  static const String calendarViewModeKey = 'sleep_log.calendar_view_mode';
  static const String checkInPromptHiddenKey =
      'sleep_log.check_in_prompt_hidden';

  final KeyValueStore _store;

  /// 사용자가 정한 목표 수면시간. **설정한 적이 없으면 null** — 기본값을 채워
  /// 돌려주지 않는다. "아직 안 정했다"는 온보딩으로 보낼 근거라서
  /// (docs/screen-flow/sleep_log.md §2) 기본값과 구분돼야 한다.
  ///
  /// 저장값이 허용 범위를 벗어나면(손상·이전 버전) 설정하지 않은 것으로 본다.
  Future<SleepTarget?> loadTarget() async {
    final minutes = await _store.getInt(targetMinutesKey);
    if (minutes == null) {
      return null;
    }
    final duration = Duration(minutes: minutes);
    if (duration < SleepTarget.minDuration ||
        duration > SleepTarget.maxDuration) {
      return null;
    }
    return SleepTarget(duration);
  }

  Future<void> saveTarget(SleepTarget target) =>
      _store.setInt(targetMinutesKey, target.duration.inMinutes);

  /// 안전 안내 배너를 띄울지 (PRD §9-2). **기본 켜짐** — 정한 적이 없으면 true.
  Future<bool> loadSafetyNoticeEnabled() async =>
      await _store.getBool(safetyNoticeKey) ?? true;

  Future<void> saveSafetyNoticeEnabled(bool enabled) =>
      _store.setBool(safetyNoticeKey, enabled);

  /// [advice] 단계 안내를 마지막으로 띄운 날. 띄운 적이 없으면 null.
  /// 14일 재노출 금지에 쓴다 ([SafetyNoticePolicy]).
  Future<DiaryDate?> loadLastShown(SafetyAdvice advice) async {
    final key = _shownKey(advice);
    if (key == null) {
      return null;
    }
    final raw = await _store.getString(key);
    return raw == null ? null : DiaryDate.tryParseIso(raw);
  }

  Future<void> saveLastShown(SafetyAdvice advice, DiaryDate date) async {
    final key = _shownKey(advice);
    if (key != null) {
      await _store.setString(key, date.toIso());
    }
  }

  Future<CheckInSettings> loadCheckInSettings() async => CheckInSettings(
    enabled: await _store.getBool(checkInEnabledKey) ?? false,
    morningTime: _clock(await _store.getInt(checkInMorningKey)),
    afternoonTime: _clock(await _store.getInt(checkInAfternoonKey)),
  );

  Future<void> saveCheckInSettings(CheckInSettings settings) async {
    await _store.setBool(checkInEnabledKey, settings.enabled);
    await _store.setInt(checkInMorningKey, settings.morningTime.totalMinutes);
    await _store.setInt(
      checkInAfternoonKey,
      settings.afternoonTime.totalMinutes,
    );
  }

  /// 생각 돌아보기 권유 창에서 "다시 보지 않기"를 골랐는가. 기본 false.
  ///
  /// 이 기기에서 한 선택이라 백업에는 담지 않는다.
  Future<bool> loadCheckInPromptHidden() async =>
      await _store.getBool(checkInPromptHiddenKey) ?? false;

  Future<void> saveCheckInPromptHidden(bool hidden) =>
      _store.setBool(checkInPromptHiddenKey, hidden);

  /// 홈 달력의 보기 단위. 고른 적이 없거나 읽을 수 없으면 월 단위.
  Future<CalendarViewMode> loadCalendarViewMode() async =>
      CalendarViewMode.tryParse(await _store.getString(calendarViewModeKey)) ??
      CalendarViewMode.defaultMode;

  Future<void> saveCalendarViewMode(CalendarViewMode mode) =>
      _store.setString(calendarViewModeKey, mode.name);

  /// 입력 화면의 항목 구성(더한·뺀 항목, 순서). 정한 적이 없으면 기본 구성.
  Future<EntryPalette> loadEntryPalette() async =>
      EntryPalette.decode(await _store.getString(entryPaletteKey));

  Future<void> saveEntryPalette(EntryPalette palette) =>
      _store.setString(entryPaletteKey, palette.encode());

  static ClockTime? _clock(int? minutes) =>
      minutes == null || minutes < 0 || minutes >= 24 * 60
      ? null
      : ClockTime(minutes ~/ 60, minutes % 60);

  static String? _shownKey(SafetyAdvice advice) => switch (advice) {
    SafetyAdvice.restSuggestion => restShownKey,
    // 2단계 두 가지는 쉬는 기간을 함께 쓰므로 같은 키에 적는다.
    SafetyAdvice.supportContact || SafetyAdvice.senseSupport => supportShownKey,
    SafetyAdvice.none => null,
  };
}
