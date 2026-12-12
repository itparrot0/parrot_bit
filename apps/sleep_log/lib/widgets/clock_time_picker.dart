import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/domain.dart';

/// 시각 선택 대화상자를 띄운다 (24시간제, 시 00~23 · 분 00~59). 고르지 않고
/// 닫으면 null.
///
/// 시계(다이얼)는 쓰지 않는다. 목록에서 고르거나 키보드로 적는 두 방식을
/// 왼쪽 아래 아이콘으로 오갈 수 있다. 자정이 "오전 12시"가 아니라 00시로 보이고,
/// 화면에 적히는 [ClockTime] 표기(`00:30`, `23:10`)와 같은 체계다.
Future<ClockTime?> pickClockTime(
  BuildContext context, {
  required ClockTime initial,
  required String helpText,
}) {
  return showDialog<ClockTime>(
    context: context,
    builder: (_) => _ClockTimeDialog(initial: initial, helpText: helpText),
  );
}

enum _InputMode { select, keyboard }

String _twoDigits(int value) => value.toString().padLeft(2, '0');

class _ClockTimeDialog extends StatefulWidget {
  const _ClockTimeDialog({required this.initial, required this.helpText});

  final ClockTime initial;
  final String helpText;

  @override
  State<_ClockTimeDialog> createState() => _ClockTimeDialogState();
}

class _ClockTimeDialogState extends State<_ClockTimeDialog> {
  static const _maxHour = 23;
  static const _maxMinute = 59;

  var _mode = _InputMode.select;

  /// 목록 방식의 값. 키보드 방식에서 올바른 값을 적으면 여기로 옮겨 온다.
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;

  late final _hourText = TextEditingController(text: _twoDigits(_hour));
  late final _minuteText = TextEditingController(text: _twoDigits(_minute));

  @override
  void dispose() {
    _hourText.dispose();
    _minuteText.dispose();
    super.dispose();
  }

  /// 0~[max] 범위의 숫자면 그 값, 비었거나 벗어나면 null.
  static int? _parse(String text, int max) {
    final value = int.tryParse(text);
    return value == null || value > max ? null : value;
  }

  int? get _typedHour => _parse(_hourText.text, _maxHour);
  int? get _typedMinute => _parse(_minuteText.text, _maxMinute);

  /// 지금 방식에서 고른 시각. 키보드로 적은 값이 올바르지 않으면 null.
  ClockTime? get _value {
    if (_mode == _InputMode.select) {
      return ClockTime(_hour, _minute);
    }
    final hour = _typedHour;
    final minute = _typedMinute;
    return hour == null || minute == null ? null : ClockTime(hour, minute);
  }

  void _switchMode(_InputMode mode) {
    setState(() {
      if (mode == _InputMode.keyboard) {
        _hourText.text = _twoDigits(_hour);
        _minuteText.text = _twoDigits(_minute);
      } else {
        // 잘못 적은 칸은 버리고 목록의 이전 값을 그대로 둔다.
        _hour = _typedHour ?? _hour;
        _minute = _typedMinute ?? _minute;
      }
      _mode = mode;
    });
  }

  void _submit() {
    final value = _value;
    if (value != null) {
      Navigator.of(context).pop(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selecting = _mode == _InputMode.select;
    return AlertDialog(
      title: Text(widget.helpText),
      content: SingleChildScrollView(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: selecting ? _buildSelects(context) : _buildFields(),
        ),
      ),
      actions: [
        // 방식 전환은 왼쪽 아래 아이콘 하나로 — 누르면 바뀔 방식을 보여 준다.
        Row(
          children: [
            IconButton(
              key: const Key('clockPicker.modeToggle'),
              icon: Icon(selecting ? Icons.keyboard_outlined : Icons.list),
              tooltip: selecting ? '키보드로 입력' : '목록에서 고르기',
              onPressed: () => _switchMode(
                selecting ? _InputMode.keyboard : _InputMode.select,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소'),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _value == null ? null : _submit,
              child: const Text('확인'),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildSelects(BuildContext context) {
    return [
      _buildSelect(
        context,
        key: const Key('clockPicker.hourSelect'),
        value: _hour,
        max: _maxHour,
        unit: '시',
        onChanged: (value) => setState(() => _hour = value),
      ),
      const SizedBox(width: 16),
      _buildSelect(
        context,
        key: const Key('clockPicker.minuteSelect'),
        value: _minute,
        max: _maxMinute,
        unit: '분',
        onChanged: (value) => setState(() => _minute = value),
      ),
    ];
  }

  Widget _buildSelect(
    BuildContext context, {
    required Key key,
    required int value,
    required int max,
    required String unit,
    required ValueChanged<int> onChanged,
  }) {
    return _NumberSelect(
      key: key,
      value: value,
      max: max,
      unit: unit,
      onChanged: onChanged,
    );
  }

  List<Widget> _buildFields() {
    return [
      _buildField(
        key: const Key('clockPicker.hourField'),
        controller: _hourText,
        valid: _typedHour != null,
        unit: '시',
        range: '00~$_maxHour',
        autofocus: true,
        action: TextInputAction.next,
      ),
      const SizedBox(width: 16),
      _buildField(
        key: const Key('clockPicker.minuteField'),
        controller: _minuteText,
        valid: _typedMinute != null,
        unit: '분',
        range: '00~$_maxMinute',
        action: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
    ];
  }

  Widget _buildField({
    required Key key,
    required TextEditingController controller,
    required bool valid,
    required String unit,
    required String range,
    required TextInputAction action,
    bool autofocus = false,
    ValueChanged<String>? onSubmitted,
  }) {
    return SizedBox(
      width: _NumberSelect.width,
      child: TextField(
        key: key,
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.number,
        textInputAction: action,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          suffixText: unit,
          // 범위 안내는 늘 보이고, 벗어나면 같은 글이 오류 색으로 바뀐다.
          helperText: valid ? range : null,
          errorText: valid ? null : range,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: onSubmitted,
      ),
    );
  }
}

/// 0~[max]에서 하나를 고르는 드롭다운. 펼친 목록은 고른 값부터 네 칸만 보이고
/// 나머지는 스크롤한다.
class _NumberSelect extends StatefulWidget {
  const _NumberSelect({
    required this.value,
    required this.max,
    required this.unit,
    required this.onChanged,
    super.key,
  });

  static const width = 104.0;
  static const _itemHeight = 48.0;
  static const _visibleItems = 4;

  final int value;
  final int max;
  final String unit;
  final ValueChanged<int> onChanged;

  @override
  State<_NumberSelect> createState() => _NumberSelectState();
}

class _NumberSelectState extends State<_NumberSelect> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      controller: _menu,
      style: const MenuStyle(padding: WidgetStatePropertyAll(EdgeInsets.zero)),
      menuChildren: [_buildMenu(theme)],
      child: SizedBox(
        width: _NumberSelect.width,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
          child: InputDecorator(
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.fromLTRB(12, 12, 4, 12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _twoDigits(widget.value),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                Text(widget.unit, style: theme.textTheme.bodyLarge),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(ThemeData theme) {
    const itemHeight = _NumberSelect._itemHeight;
    const visible = _NumberSelect._visibleItems;
    // 고른 값이 맨 위에 오도록 연다. 끝 쪽 값이면 마지막 네 칸이 보인다.
    final lastTop = (widget.max + 1 - visible).clamp(0, widget.max);
    final firstShown = widget.value.clamp(0, lastTop);
    return SizedBox(
      key: const Key('clockPicker.menu'),
      width: _NumberSelect.width,
      height: itemHeight * visible,
      child: ListView.builder(
        controller: ScrollController(
          initialScrollOffset: firstShown * itemHeight,
        ),
        padding: EdgeInsets.zero,
        itemExtent: itemHeight,
        itemCount: widget.max + 1,
        itemBuilder: (context, index) {
          final selected = index == widget.value;
          return InkWell(
            onTap: () {
              widget.onChanged(index);
              _menu.close();
            },
            child: ColoredBox(
              color: selected
                  ? theme.colorScheme.secondaryContainer
                  : Colors.transparent,
              child: Center(
                child: Text(
                  _twoDigits(index),
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
