import 'package:flutter/material.dart';

/// 해·주·날 단위로 넘기는 달력의 틀 — 머리줄(이전 · 제목 · 다음 · 오늘)과 본문.
///
/// 페이지는 0(가장 옛날)부터 [count] - 1(지금)까지다. **지금 페이지로 열리고**,
/// 미래로는 넘어가지 않는다 — 기록할 수 없는 날들이다. 본문을 좌우로 쓸어도
/// 넘어간다.
///
/// 월간 달력([MonthCalendar])과 달리 페이저를 쓰지 않는다. 본문 높이가 페이지마다
/// 다르기 때문이다(하루 보기는 기록에 따라 길이가 다르다).
class SteppedPager extends StatefulWidget {
  const SteppedPager({
    required this.count,
    required this.labelOf,
    required this.builder,
    required this.unit,
    this.initialIndex,
    super.key,
  });

  /// 페이지 수. 1 이상.
  final int count;

  /// 머리줄 제목.
  final String Function(int index) labelOf;

  final Widget Function(BuildContext context, int index) builder;

  /// 단위 이름 — 버튼 설명에 쓴다 (`이전 주`, `다음 주`).
  final String unit;

  /// 처음 열 페이지. 없으면 지금(마지막) 페이지.
  final int? initialIndex;

  @override
  State<SteppedPager> createState() => _SteppedPagerState();
}

class _SteppedPagerState extends State<SteppedPager> {
  /// 이 속도보다 빠르게 쓸면 넘긴다 (논리 픽셀/초).
  static const double _flingVelocity = 250;

  late int _index = (widget.initialIndex ?? widget.count - 1).clamp(
    0,
    widget.count - 1,
  );

  int get _last => widget.count - 1;

  void _goTo(int index) {
    if (index < 0 || index > _last || index == _index) {
      return;
    }
    setState(() => _index = index);
  }

  @override
  void didUpdateWidget(SteppedPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index > _last) {
      _index = _last;
    }
  }

  @override
  Widget build(BuildContext context) {
    final atNow = _index == _last;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
              icon: const Icon(Icons.chevron_left),
              tooltip: '이전 ${widget.unit}',
            ),
            Expanded(
              child: Text(
                widget.labelOf(_index),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            // 지금이 마지막이다 — 미래로는 넘어가지 않는다.
            if (atNow)
              const SizedBox(width: 48)
            else
              IconButton(
                onPressed: () => _goTo(_index + 1),
                icon: const Icon(Icons.chevron_right),
                tooltip: '다음 ${widget.unit}',
              ),
            // 다른 때를 보고 있을 때만 돌아오는 길을 준다.
            if (atNow)
              const SizedBox(width: 48)
            else
              IconButton(
                onPressed: () => _goTo(_last),
                icon: const Icon(Icons.today),
                tooltip: '오늘',
              ),
          ],
        ),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity < -_flingVelocity) {
              _goTo(_index + 1);
            } else if (velocity > _flingVelocity) {
              _goTo(_index - 1);
            }
          },
          child: KeyedSubtree(
            key: ValueKey(_index),
            child: widget.builder(context, _index),
          ),
        ),
      ],
    );
  }
}
