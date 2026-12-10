import 'package:flutter/material.dart';

/// 상단 HUD 아트 (`assets/ui/`, 소현 제공). 숫자는 원본을 반으로 줄인 이미지 기준 비율.
abstract final class HudArt {
  static const frame = 'assets/ui/hud_frame.png'; // 1056×184
  /// 에너지 바 (왼쪽 배지를 지운 것, 346×134). 배지는 테마별 링+불꽃을 얹고,
  /// 차 있는 게이지 색도 테마를 따른다 ([WorldTheme.gauge]).
  static const energyEmpty = 'assets/energy/bar_energy_empty_plain.png';
  static const leaf = 'assets/ui/bar_leaf.png'; // 244×136
  static const gold = 'assets/ui/bar_gold.png'; // 261×104
  static const book = 'assets/ui/menu_book.png'; // 124×130

  static const iconLeaf = 'assets/ui/icon_leaf.png';
  static const iconCoin = 'assets/ui/icon_coin.png';

  static const double frameAspect = 1056 / 184;

  /// 프레임 안쪽 빈 곳 (비율).
  static const Rect frameInner = Rect.fromLTRB(0.035, 0.26, 0.962, 0.755);

  /// 에너지 바에서 게이지가 차는 곳 (비율).
  static const Rect energyFill = Rect.fromLTRB(0.375, 0.31, 0.899, 0.679);
}

/// 테마. 테마마다 에너지 배지(링 + 불꽃)가 다르다 (`assets/energy/`, 소현 제공).
/// 순서와 이름은 가안: 숲 → 용광로 → 드래곤 → 실험실(타임머신).
enum WorldTheme {
  forest('숲'),
  furnace('용광로'),
  dragon('드래곤'),
  lab('실험실');

  const WorldTheme(this.label);
  final String label;

  String get ring => 'assets/energy/ring_$name.png';
  String get flame => 'assets/energy/flame_$name.png';

  /// 차 있는 에너지 게이지 (원본 보라·파랑 게이지의 색상만 테마 불꽃 색으로 바꾼 것).
  String get gauge => 'assets/energy/bar_energy_$name.png';
}

/// 테마 에너지 배지: 어두운 바탕 위에 불꽃, 그 위에 링.
Widget energyBadge(WorldTheme t, double size) => SizedBox(
  width: size,
  height: size,
  child: Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: size * 0.62,
        height: size * 0.62,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [Color(0xFF3A3150), Color(0xFF1C1828)],
          ),
        ),
      ),
      Image.asset(
        t.flame,
        width: size * 0.5,
        height: size * 0.5,
        filterQuality: FilterQuality.medium,
      ),
      Image.asset(
        t.ring,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    ],
  ),
);

/// 자원 아이콘 (보상·비용 글 사이에 넣는다).
enum Res { energy, leaf, coin }

Widget resIcon(Res r, double size) => Image.asset(
  switch (r) {
    Res.energy => WorldTheme.forest.flame,
    Res.leaf => HudArt.iconLeaf,
    Res.coin => HudArt.iconCoin,
  },
  height: size,
  filterQuality: FilterQuality.medium,
);

/// 아이콘 + 숫자를 글 안에 넣는 조각.
InlineSpan resSpan(Res r, int n, double size, {TextStyle? style}) => TextSpan(
  children: [
    WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.only(right: 1),
        child: resIcon(r, size),
      ),
    ),
    TextSpan(text: '$n ', style: style),
  ],
);

/// 금빛 프레임 안에 에너지·잎사귀·골드 바와 메뉴(책)를 놓은 상단 HUD.
class Hud extends StatelessWidget {
  const Hud({
    super.key,
    required this.energy,
    required this.maxEnergy,
    required this.nextEnergy,
    required this.leaves,
    required this.coins,
    required this.onMenu,
    this.theme = WorldTheme.forest,
  });

  final WorldTheme theme;

  final int energy;
  final int maxEnergy;

  /// 다음 에너지까지 남은 시간 글 ("1:58"), 가득이면 null.
  final String? nextEnergy;
  final int leaves;
  final int coins;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: HudArt.frameAspect,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          final inner = Rect.fromLTRB(
            HudArt.frameInner.left * w,
            HudArt.frameInner.top * h,
            HudArt.frameInner.right * w,
            HudArt.frameInner.bottom * h,
          );
          // 바는 프레임 안쪽보다 살짝 크게 (장식 보석이 테두리에 걸치도록)
          final barH = inner.height * 1.12;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Image.asset(
                  HudArt.frame,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              Positioned(
                left: inner.left + inner.width * 0.02,
                right: inner.left + inner.width * 0.02,
                top: inner.center.dy - barH / 2,
                height: barH,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _EnergyBar(
                      theme: theme,
                      height: barH,
                      value: energy,
                      max: maxEnergy,
                      sub: nextEnergy,
                    ),
                    _NumberBar(
                      image: HudArt.leaf,
                      aspect: 244 / 136,
                      textLeft: 0.4,
                      height: barH,
                      value: leaves,
                    ),
                    _NumberBar(
                      image: HudArt.gold,
                      aspect: 261 / 104,
                      textLeft: 0.33,
                      height: barH * 0.82,
                      value: coins,
                    ),
                    GestureDetector(
                      onTap: onMenu,
                      child: Image.asset(
                        HudArt.book,
                        height: barH * 0.95,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

TextStyle _num(double size) => TextStyle(
  color: Colors.white,
  fontSize: size,
  fontWeight: FontWeight.w800,
  height: 1,
  shadows: const [Shadow(color: Colors.black87, blurRadius: 2)],
);

class _EnergyBar extends StatelessWidget {
  const _EnergyBar({
    required this.theme,
    required this.height,
    required this.value,
    required this.max,
    required this.sub,
  });

  final WorldTheme theme;
  final double height;
  final int value;
  final int max;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final w = height * 346 / 134;
    final f = HudArt.energyFill;
    final fillL = f.left * w, fillR = f.right * w;
    final frac = (value / max).clamp(0.0, 1.0);
    return SizedBox(
      width: w,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Image.asset(HudArt.energyEmpty, fit: BoxFit.fill),
          ),
          Positioned.fill(
            child: ClipRect(
              clipper: _LeftClip(fillL + (fillR - fillL) * frac, fillR, w),
              child: Image.asset(theme.gauge, fit: BoxFit.fill),
            ),
          ),
          Positioned(
            left: fillL,
            width: fillR - fillL,
            top: f.top * height,
            height: (f.bottom - f.top) * height,
            child: Center(
              child: FittedBox(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$value', style: _num(height * 0.3)),
                      if (sub != null)
                        TextSpan(
                          text: ' $sub',
                          style: _num(height * 0.19).copyWith(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: -height * 0.06,
            top: -height * 0.06,
            child: energyBadge(theme, height * 1.12),
          ),
        ],
      ),
    );
  }
}

/// 게이지 칸만 오른쪽부터 잘라 낸다 (게이지 바깥 테두리·아이콘은 그대로).
class _LeftClip extends CustomClipper<Rect> {
  _LeftClip(this.cut, this.fillRight, this.width);
  final double cut, fillRight, width;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, cut, size.height);

  @override
  bool shouldReclip(_LeftClip old) => old.cut != cut || old.width != width;
}

class _NumberBar extends StatelessWidget {
  const _NumberBar({
    required this.image,
    required this.aspect,
    required this.textLeft,
    required this.height,
    required this.value,
  });

  final String image;
  final double aspect;

  /// 숫자 칸이 시작하는 곳 (아이콘 오른쪽, 비율).
  final double textLeft;
  final double height;
  final int value;

  @override
  Widget build(BuildContext context) {
    final w = height * aspect;
    return SizedBox(
      width: w,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: Image.asset(image, fit: BoxFit.fill)),
          Positioned(
            left: w * textLeft,
            right: w * 0.12,
            top: 0,
            bottom: 0,
            child: Center(
              child: FittedBox(
                child: Text('$value', style: _num(height * 0.32)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
