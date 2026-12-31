import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../domain/forest_game.dart';
import '../web/page_bridge.dart';

/// 월드 지도 (기획 "세계관 전제: 연구소째 소환").
///
/// 첫 장면: 해설 몇 줄 뒤 연구소가 숲 옆 지역에 쿵 하고 떨어진다 ([mapIntroScene]).
/// 그 뒤로는 숲을 누르면 숲 보드로, 연구소를 누르면 연구소 정보, 용광로는 연구소 Lv6에서 열린다.
/// 그림은 임시: 양피지 바탕에 지역을 그리고, 기존 아이템·연구소 그림을 얹는다.
class WorldMapView extends StatefulWidget {
  const WorldMapView({
    super.key,
    required this.game,
    required this.onEnterForest,
    required this.onOpenLab,
    required this.onArrived,
    required this.onSay,
  });

  final ForestGame game;
  final VoidCallback onEnterForest;
  final VoidCallback onOpenLab;

  /// 연구소가 떨어지는 장면을 다 봤다 (저장).
  final VoidCallback onArrived;
  final void Function(String) onSay;

  @override
  State<WorldMapView> createState() => WorldMapViewState();
}

class WorldMapViewState extends State<WorldMapView>
    with TickerProviderStateMixin {
  /// 연구소가 떨어지는 움직임 (0 하늘 → 1 땅).
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// 떨어진 뒤 지도가 흔들리는 움직임.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  /// 숲 표시가 숨 쉬듯 커졌다 작아진다 (들어가 보라는 손짓).
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  int _line = 0;

  /// 이미 본 사람이 "인트로 다시 보기"로 다시 트는 중.
  bool _replaying = false;

  bool get _intro => !widget.game.labArrived || _replaying;

  @override
  void initState() {
    super.initState();
    if (!_intro) _drop.value = 1;
    _armAuto();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _drop.dispose();
    _shake.dispose();
    _pulse.dispose();
    super.dispose();
  }

  /// 한 줄을 이만큼 두면 저절로 다음 줄로 (어떤 기기에서도 인트로에 갇히지 않게).
  static const Duration autoAdvance = Duration(seconds: 5);
  Timer? _auto;

  void _armAuto() {
    _auto?.cancel();
    if (_intro) _auto = Timer(autoAdvance, _next);
  }

  final _fingers = OneLinePerTouch();

  /// 게임 밖 HTML 층의 버튼·타이머가 부르는 조작.
  bool get inIntro => _intro;
  int get line => _line;
  void nextLine() => _next();
  void skipAll() => _finish();

  void _next() {
    if (!mounted || !_intro) return;
    if (_line < mapIntroScene.length - 1) {
      setState(() => _line++);
      if (_line == mapIntroScene.length - 1) {
        // 애니메이션이 끝나기를 기다리지 않는다: 다음 탭은 언제든 숲으로 간다.
        _drop.forward().then((_) {
          if (mounted) _shake.forward(from: 0);
        });
      }
      _armAuto();
      return;
    }
    _finish();
  }

  /// 마지막 줄을 넘기거나 건너뛰기: 연구소를 땅에 두고 숲으로.
  void _finish() {
    if (!mounted || !_intro) return;
    _auto?.cancel();
    _drop.value = 1;
    _shake.value = 1;
    _replaying = false;
    widget.onArrived();
  }

  void _replay() {
    setState(() {
      _replaying = true;
      _line = 0;
      _drop.value = 0;
      _shake.value = 0;
    });
    _armAuto();
  }

  @override
  Widget build(BuildContext context) {
    reportIntro(active: _intro, line: 'map$_line');
    final g = widget.game;
    final landed = !_intro || _line >= mapIntroScene.length - 1;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        Offset at(double x, double y) => Offset(w * x, h * y);
        final forest = at(0.32, 0.56);
        final lab = at(0.70, 0.46);
        final furnace = at(0.72, 0.17);
        final s = min(w, h);

        Widget region({
          required Offset center,
          required double size,
          required Widget child,
          required String label,
          String? sub,
          VoidCallback? onTap,
          bool dim = false,
        }) => Positioned(
          left: center.dx - size / 2,
          top: center.dy - size / 2,
          width: size,
          child: GestureDetector(
            onTap: onTap,
            child: Opacity(
              opacity: dim ? 0.55 : 1,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: size, height: size * 0.8, child: child),
                  _label(label, sub, s),
                ],
              ),
            ),
          ),
        );

        return AnimatedBuilder(
          animation: Listenable.merge([_drop, _shake, _pulse]),
          builder: (context, _) {
            final shake = sin(_shake.value * pi * 6) * (1 - _shake.value) * 8;
            final fall = Curves.bounceOut.transform(_drop.value);
            final labTop = lab.translate(0, -h * 0.6 * (1 - fall));
            return Listener(
              behavior: HitTestBehavior.opaque,
              // 인트로 중에는 화면 어디든 손가락이 닿는 순간 다음 장면으로.
              // (탭이 끝나기를 기다리면 앱 화면이 터치를 가져갈 때 빠진다.)
              onPointerDown: (e) {
                if (_intro && _fingers.down(e.pointer)) _next();
              },
              onPointerUp: (e) => _fingers.up(e.pointer),
              onPointerCancel: (e) => _fingers.up(e.pointer),
              child: Transform.translate(
                offset: Offset(shake, 0),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _MapPainter(
                          forest: forest,
                          lab: lab,
                          furnace: furnace,
                          landed: landed && _drop.value >= 1,
                          furnaceOpen: g.nextRegionOpen,
                        ),
                      ),
                    ),
                    Positioned(
                      top: s * 0.03,
                      left: 0,
                      right: 0,
                      child: Text(
                        '월드 지도',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: s * 0.07,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF4A3520),
                        ),
                      ),
                    ),
                    region(
                      center: furnace,
                      size: s * 0.26,
                      dim: !g.nextRegionOpen,
                      label: '용광로',
                      sub: g.nextRegionOpen ? '길이 열렸어요' : '연구소 Lv6에서 열려요',
                      onTap: _intro
                          ? null
                          : () => widget.onSay(
                              g.nextRegionOpen
                                  ? '용광로로 가는 길이 열렸어요 · 다음 이야기는 준비 중이에요'
                                  : '연구소가 Lv6이 되면 용광로로 가는 길이 열려요',
                            ),
                      child: Image.asset(
                        'assets/energy/ring_furnace.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    region(
                      center: forest,
                      size: s * (0.34 + (landed ? 0.02 * _pulse.value : 0)),
                      label: '숲',
                      sub: _intro ? null : '눌러서 들어가기',
                      onTap: _intro ? null : widget.onEnterForest,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 0,
                            bottom: 0,
                            width: s * 0.2,
                            child: Image.asset('assets/items/wood_7.png'),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            width: s * 0.16,
                            child: Image.asset('assets/items/flower_6.png'),
                          ),
                          Positioned(
                            right: s * 0.02,
                            bottom: 0,
                            width: s * 0.13,
                            child: Image.asset('assets/items/stone_5.png'),
                          ),
                        ],
                      ),
                    ),
                    if (_drop.value > 0 || !_intro)
                      region(
                        center: labTop,
                        size: s * 0.28,
                        label: '연구소 Lv${g.labLevel}',
                        sub: g.fusionOn ? '융합 장치 켜짐' : '전력이 꺼져 있어요',
                        onTap: _intro ? null : widget.onOpenLab,
                        child: Image.asset(
                          'assets/items/lab.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    if (_intro && _line < mapIntroScene.length - 1)
                      Positioned(
                        left: lab.dx - s * 0.3,
                        top: lab.dy - s * 0.42,
                        width: s * 0.6,
                        height: s * 0.6,
                        child: IgnorePointer(child: _vignette(s)),
                      ),
                    if (_intro)
                      Positioned(
                        left: s * 0.04,
                        right: s * 0.04,
                        bottom: s * 0.04,
                        child: _introBubble(s),
                      )
                    else
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: s * 0.05,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              onPressed: widget.onEnterForest,
                              child: const Text('숲으로 들어가기'),
                            ),
                            TextButton(
                              onPressed: _replay,
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFF4A3520),
                              ),
                              child: const Text('인트로 다시 보기'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _label(String label, String? sub, double s) => Container(
    padding: EdgeInsets.symmetric(horizontal: s * 0.02, vertical: s * 0.005),
    decoration: BoxDecoration(
      color: const Color(0xEEFFF4DC),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFF8D6A3F)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: s * 0.04,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF3B2A17),
          ),
        ),
        if (sub != null)
          Text(
            sub,
            style: TextStyle(
              fontSize: s * 0.03,
              color: const Color(0xFF7A6148),
            ),
          ),
      ],
    ),
  );

  /// 인트로 그림: 첫 줄은 과학자가 보라 시약 두 병을 섞고, 둘째 줄은 소환의 빛.
  /// 셋째 줄(연구소가 떨어짐)은 지도 위 연구소 그림이 맡는다.
  Widget _vignette(double s) {
    final t = _pulse.value;
    if (_line == 0) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 0,
            height: s * 0.42,
            child: Image.asset('assets/cast/scientist_bust.png'),
          ),
          for (final side in [-1.0, 1.0])
            Positioned(
              left: s * 0.3 + side * s * (0.13 - 0.05 * t) - s * 0.06,
              top: s * 0.04,
              width: s * 0.12,
              child: Transform.rotate(
                angle: -side * (0.2 + 0.25 * t),
                child: Image.asset('assets/items/reagent_purple.png'),
              ),
            ),
        ],
      );
    }
    return Center(
      child: Container(
        width: s * (0.3 + 0.25 * t),
        height: s * (0.3 + 0.25 * t),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              Colors.white,
              const Color(0xFFE6C8FF).withValues(alpha: 0.8),
              const Color(0x00B98AFF),
            ],
          ),
        ),
        alignment: Alignment.center,
        child: Text('✨', style: TextStyle(fontSize: s * 0.1)),
      ),
    );
  }

  Widget _introBubble(double s) {
    final line = mapIntroScene[_line];
    final who = speakerName[line.speaker]!;
    return KeyedSubtree(
      key: ValueKey('intro-line-$_line'),
      child: Container(
        padding: EdgeInsets.all(s * 0.035),
        decoration: BoxDecoration(
          color: const Color(0xF2FFF8E6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF8D6A3F), width: 2),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (who.isNotEmpty)
              Text(
                who,
                style: TextStyle(
                  fontSize: s * 0.034,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9B3F86),
                ),
              ),
            Text(
              line.text,
              style: TextStyle(
                fontSize: s * 0.042,
                height: 1.35,
                color: const Color(0xFF3B2A17),
                fontStyle: line.speaker == Speaker.narrator
                    ? FontStyle.italic
                    : FontStyle.normal,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _line == mapIntroScene.length - 1 ? '탭해서 숲으로 ▶' : '탭해서 계속 ▶',
                style: TextStyle(
                  fontSize: s * 0.03,
                  color: const Color(0xFF7A6148),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 양피지 바탕, 강, 산, 지역 사이 길.
class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.forest,
    required this.lab,
    required this.furnace,
    required this.landed,
    required this.furnaceOpen,
  });

  final Offset forest, lab, furnace;
  final bool landed, furnaceOpen;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFF1E3BE), Color(0xFFD9BF86)],
          radius: 0.9,
        ).createShader(rect),
    );
    final w = size.width, h = size.height;

    // 강: 지도를 가로지르는 푸른 곡선.
    final river = Path()
      ..moveTo(0, h * 0.78)
      ..cubicTo(w * 0.3, h * 0.70, w * 0.45, h * 0.92, w, h * 0.80);
    canvas.drawPath(
      river,
      Paint()
        ..color = const Color(0xFF7FB3C9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round,
    );

    // 산: 용광로 둘레의 바위산.
    final mountain = Paint()..color = const Color(0xFFA98B66);
    for (final (x, y, r) in [
      (0.52, 0.22, 0.10),
      (0.88, 0.25, 0.09),
      (0.62, 0.12, 0.07),
    ]) {
      final p = Path()
        ..moveTo(w * (x - r), h * y + w * r * 0.6)
        ..lineTo(w * x, h * y - w * r * 0.6)
        ..lineTo(w * (x + r), h * y + w * r * 0.6)
        ..close();
      canvas.drawPath(p, mountain);
    }

    // 숲 지역: 초록 덩어리.
    final green = Paint()..color = const Color(0xFF6E9D52);
    for (final (dx, dy, r) in [
      (-0.08, 0.02, 0.13),
      (0.06, -0.03, 0.12),
      (0.02, 0.06, 0.12),
      (-0.02, -0.05, 0.10),
    ]) {
      canvas.drawCircle(forest.translate(w * dx, w * dy), w * r, green);
    }

    // 길: 연구소에서 숲, 연구소에서 용광로 (닫힌 길은 흐리게).
    void dotted(Offset a, Offset b, Color color) {
      final paint = Paint()..color = color;
      const n = 14;
      for (var i = 1; i < n; i++) {
        canvas.drawCircle(Offset.lerp(a, b, i / n)!, w * 0.008, paint);
      }
    }

    if (landed) {
      dotted(lab, forest, const Color(0xFF6B4A2B));
      dotted(
        lab,
        furnace,
        furnaceOpen ? const Color(0xFF6B4A2B) : const Color(0x556B4A2B),
      );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.landed != landed ||
      old.furnaceOpen != furnaceOpen ||
      old.forest != forest;
}

/// 손가락이 닿을 때마다 한 번만 넘기도록 센다. 두 손가락이 함께 닿아도 한 줄만 넘긴다.
/// 떼는 신호가 오지 않은 손가락은 1초가 지나면 잊는다 (그 때문에 멈추지 않게).
class OneLinePerTouch {
  final Map<int, Stopwatch> _down = {};

  /// 이 손가락으로 넘겨도 되면 true.
  bool down(int pointer) {
    _down.removeWhere((_, w) => w.elapsed > const Duration(seconds: 1));
    final first = _down.isEmpty;
    _down[pointer] = Stopwatch()..start();
    return first;
  }

  void up(int pointer) => _down.remove(pointer);
}
