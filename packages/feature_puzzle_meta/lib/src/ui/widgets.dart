// 버튼·패널·토글 같은 공통 UI. 모든 크기는 논리 좌표(1080×2340) 기준이다.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// 화면 전체에 배경을 깔고, 논리 해상도 캔버스를 비율 유지로 가운데 맞춘다.
/// builder 는 노치·내비게이션 바를 논리 좌표로 환산한 여백을 받는다.
class LogicalCanvas extends StatelessWidget {
  const LogicalCanvas({
    super.key,
    required this.builder,
    this.background = C.bg,
  });

  /// 바탕색 (뒤에 테마 그림을 깔 때는 투명)
  final Color background;
  final Widget Function(BuildContext context, double safeTop, double safeBottom)
  builder;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return ColoredBox(
      color: background,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = math.min(box.maxWidth / kW, box.maxHeight / kH);
          // 화면이 논리 해상도보다 길면 남는 여백이 이미 안전 영역 역할을 한다
          final spareY = (box.maxHeight - kH * s) / 2;
          final top = math.max(0.0, mq.padding.top - spareY) / s;
          final bottom = math.max(0.0, mq.padding.bottom - spareY) / s;
          return Center(
            child: SizedBox(
              width: kW * s,
              height: kH * s,
              child: FittedBox(
                child: SizedBox(
                  width: kW,
                  height: kH,
                  child: MediaQuery(
                    // 글자 크기는 논리 좌표로 정한다 (기기 글꼴 배율은 화면 배율에 이미 반영)
                    data: mq.copyWith(textScaler: TextScaler.noScaling),
                    child: builder(context, top, bottom),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

TextStyle textStyle(
  double size, {
  Color color = C.ink,
  FontWeight weight = FontWeight.w700,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
  letterSpacing: letterSpacing,
  decoration: TextDecoration.none,
);

/// 색을 밝게(+) / 어둡게(-)
Color shade(Color c, double amount) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + amount).clamp(0.0, 1.0)).toColor();
}

/// 테두리가 있는 글자 (그림 배경 위 제목·숫자)
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    this.size = 44,
    this.color = Colors.white,
    this.stroke = const Color(0xFF1F3B57),
    this.strokeWidth,
    this.weight = FontWeight.w900,
  });
  final String text;
  final double size;
  final Color color, stroke;
  final double? strokeWidth;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final sw = strokeWidth ?? size * .16;
    final base = textStyle(size, weight: weight);
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = sw
              ..strokeJoin = StrokeJoin.round
              ..color = stroke,
            shadows: [
              Shadow(color: const Color(0x55000000), offset: Offset(0, sw * .5)),
            ],
          ),
        ),
        Text(text, textAlign: TextAlign.center, style: base.copyWith(color: color)),
      ],
    );
  }
}

/// 가운데 정렬 글자
class Label extends StatelessWidget {
  const Label(
    this.text, {
    super.key,
    this.size = 44,
    this.color = C.ink,
    this.weight = FontWeight.w700,
    this.height,
    this.letterSpacing,
  });
  final String text;
  final double size;
  final Color color;
  final FontWeight weight;
  final double? height;
  final double? letterSpacing;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: textStyle(
      size,
      color: color,
      weight: weight,
      height: height,
      letterSpacing: letterSpacing,
    ),
  );
}

/// 논리 좌표 (x, y) 를 가운데로 하는 자식
class At extends StatelessWidget {
  const At({
    super.key,
    required this.x,
    required this.y,
    required this.child,
    this.w = 1000,
    this.h = 400,
  });
  final double x, y, w, h;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: x - w / 2,
    top: y - h / 2,
    width: w,
    height: h,
    child: Center(child: child),
  );
}

class PillButton extends StatefulWidget {
  const PillButton(
    this.text, {
    super.key,
    required this.onTap,
    this.w = 420,
    this.h = 130,
    this.color = C.accent,
    this.textColor = Colors.white,
    this.size = 46,
    this.radius = 40,
    this.enabled = true,
    this.leading,
    this.onClick,
  });
  final String text;
  final VoidCallback onTap;
  final double w, h, size, radius;
  final Color color, textColor;
  final bool enabled;
  final Widget? leading;

  /// 누를 때 효과음 (화면이 넘겨준다)
  final VoidCallback? onClick;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Semantics(
      button: true,
      enabled: w.enabled,
      label: w.text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: w.enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: w.enabled
            ? () {
                w.onClick?.call();
                w.onTap();
              }
            : null,
        child: Opacity(
          opacity: w.enabled ? 1 : 0.4,
          child: _raised(w),
        ),
      ),
    );
  }

  /// 입체 버튼: 아래에 짙은 턱, 위에 밝은 면 + 윗부분 광택. 누르면 면이 턱 쪽으로 내려간다
  Widget _raised(PillButton w) {
    final lip = math.min(14.0, w.h * .1);
    final light = w.color.computeLuminance() > .6;
    final r = BorderRadius.circular(w.radius);
    return SizedBox(
      width: w.w,
      height: w.h + lip,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: lip,
            height: w.h,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: shade(w.color, light ? -.16 : -.2),
                borderRadius: r,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    offset: Offset(0, 8),
                    blurRadius: 14,
                  ),
                ],
              ),
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 70),
            left: 0,
            right: 0,
            top: _down ? lip * .7 : 0,
            height: w.h,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [shade(w.color, light ? 0 : .09), w.color],
                ),
                borderRadius: r,
              ),
              child: Stack(
                children: [
                  // 윗부분 광택
                  Positioned(
                    left: w.h * .12,
                    right: w.h * .12,
                    top: w.h * .07,
                    height: w.h * .34,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(light ? 0x00FFFFFF : 0x2EFFFFFF),
                        borderRadius: BorderRadius.circular(w.radius),
                      ),
                    ),
                  ),
                  // 긴 문구(영어 등)는 버튼 안에 맞게 줄인다
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: math.min(30, w.radius),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (w.leading != null) ...[
                              w.leading!,
                              if (w.text.isNotEmpty) SizedBox(width: w.size * 0.3),
                            ],
                            Text(
                              w.text,
                              style: textStyle(
                                w.size,
                                color: w.textColor,
                                weight: FontWeight.w800,
                              ).copyWith(
                                shadows: light
                                    ? null
                                    : const [
                                        Shadow(
                                          color: Color(0x40000000),
                                          offset: Offset(0, 3),
                                        ),
                                      ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 커졌다 작아지기를 되풀이한다 (시작 버튼, 눈길을 끌 아이템). [enabled] 가 false 면 가만히 있다
class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 1.04,
    this.ms = 900,
  });
  final Widget child;
  final bool enabled;
  final double scale;
  final int ms;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.ms),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (old.enabled != widget.enabled) _sync();
  }

  void _sync() {
    if (widget.enabled) {
      _a.repeat(reverse: true);
    } else {
      _a
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(begin: 1.0, end: widget.scale)
        .animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

/// 동그란 아이콘 버튼 (뒤로, 일시정지)
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 120,
    this.tooltip,
    this.onClick,
  });
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? tooltip;
  final VoidCallback? onClick;

  @override
  Widget build(BuildContext context) => PillButton(
    '',
    onTap: onTap,
    onClick: onClick,
    w: size,
    h: size,
    radius: size / 2,
    color: C.panel,
    leading: Icon(icon, size: size * 0.5, color: C.ink, semanticLabel: tooltip),
  );
}

/// 화면 전체를 덮는 반투명 막 + 가운데 패널. 막을 탭해도 아래로 입력이 가지 않는다
class OverlayPanel extends StatefulWidget {
  const OverlayPanel({
    super.key,
    required this.w,
    required this.h,
    required this.child,
  });
  final double w, h;
  final Widget child;

  @override
  State<OverlayPanel> createState() => _OverlayPanelState();
}

class _OverlayPanelState extends State<OverlayPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, child) {
          final v = Curves.easeOutBack.transform(_a.value);
          return Opacity(
            opacity: _a.value,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 화면 비율이 달라 생기는 위아래(좌우) 여백까지 덮는다
                const Positioned(
                  left: -kW,
                  right: -kW,
                  top: -kH,
                  bottom: -kH,
                  child: ModalBarrier(color: C.dim, dismissible: false),
                ),
                Center(
                  child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
                ),
              ],
            ),
          );
        },
        child: Container(
          width: widget.w,
          height: widget.h,
          decoration: BoxDecoration(
            color: C.panel,
            borderRadius: BorderRadius.circular(64),
            border: Border.all(color: C.bgDeep, width: 10),
            boxShadow: const [
              BoxShadow(color: Color(0x40000000), offset: Offset(0, 18), blurRadius: 40),
              BoxShadow(color: Color(0xFFCFC6B4), offset: Offset(0, 14)),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class ToggleSwitch extends StatelessWidget {
  const ToggleSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 140,
        height: 88,
        decoration: BoxDecoration(
          color: value ? C.accent : C.locked,
          borderRadius: BorderRadius.circular(44),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Container(
          width: 68,
          height: 68,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}

/// 선택지 두 개짜리 세그먼트 버튼 (틱 속도, 언어)
class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.w = 200,
  });
  final List<(String key, String text)> options;
  final String value;
  final ValueChanged<String> onChanged;
  final double w;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, o) in options.indexed) ...[
        if (i > 0) const SizedBox(width: 12),
        GestureDetector(
          key: ValueKey('seg-${o.$1}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(o.$1),
          child: Container(
            width: w,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: o.$1 == value ? C.accent : C.bgDeep,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              o.$2,
              style: textStyle(38, color: o.$1 == value ? Colors.white : C.ink),
            ),
          ),
        ),
      ],
    ],
  );
}

/// 골드 동전 아이콘
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: C.gold,
      border: Border.all(color: C.goldDark, width: size * 0.09),
    ),
    alignment: Alignment.center,
    child: Container(
      width: size * 0.42,
      height: size * 0.42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFE08A), width: size * 0.07),
      ),
    ),
  );
}

/// 재화 캡슐: 짙은 반투명 알약 위에 왼쪽 아이콘이 살짝 튀어나오고, [onPlus] 가 있으면 오른쪽에 초록 + 버튼
class CurrencyPill extends StatelessWidget {
  const CurrencyPill({
    super.key,
    required this.icon,
    required this.child,
    this.size = 46,
    this.onPlus,
    this.onTap,
  });
  final Widget icon, child;
  final double size;
  final VoidCallback? onPlus, onTap;

  @override
  Widget build(BuildContext context) {
    final h = size * 1.5;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? onPlus,
      child: SizedBox(
        height: size * 1.9,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: h,
              margin: EdgeInsets.only(left: size * .55),
              padding: EdgeInsets.only(
                left: size * 1.25,
                right: onPlus == null ? size * .6 : size * .2,
              ),
              decoration: BoxDecoration(
                color: const Color(0xB3162433),
                borderRadius: BorderRadius.circular(h),
                border: Border.all(color: const Color(0x55FFFFFF), width: 3),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  child,
                  if (onPlus != null) ...[
                    SizedBox(width: size * .35),
                    Container(
                      width: size * 1.1,
                      height: size * 1.1,
                      decoration: BoxDecoration(
                        color: C.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: Icon(Icons.add_rounded, size: size * .9, color: Colors.white),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(left: 0, child: icon),
          ],
        ),
      ),
    );
  }
}

/// 골드 잔액 표시 (동전 + 숫자)
class GoldBadge extends StatelessWidget {
  const GoldBadge({super.key, required this.gold, this.size = 46, this.onPlus});
  final int gold;
  final double size;

  /// 누르면 골드를 더 얻는 곳으로 (있으면 + 버튼이 보인다)
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => CurrencyPill(
    size: size,
    onPlus: onPlus,
    icon: CoinIcon(size: size * 1.75),
    child: Text(
      '$gold',
      key: const ValueKey('gold-amount'),
      style: textStyle(size, color: Colors.white, weight: FontWeight.w800),
    ),
  );
}
