import 'dart:math';

import 'package:flutter/material.dart';

import '../domain/forest_game.dart';

/// 체인 아이템 그림 (`assets/items/<체인>_<단계>.png`, 소현 제공).
Widget itemImage(Chain chain, int level, double size) => Image.asset(
  'assets/items/${chain.name}_$level.png',
  width: size,
  height: size,
  filterQuality: FilterQuality.medium,
);

/// 생성기 그림 (`assets/items/<체인>_gen.png`).
Widget generatorImage(Chain chain, double size) => Image.asset(
  'assets/items/${chain.name}_gen.png',
  width: size,
  height: size,
  filterQuality: FilterQuality.medium,
);

/// 글 사이에 넣는 아이템 그림.
InlineSpan itemSpan(Chain chain, int level, double size) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: itemImage(chain, level, size),
);

/// 보드 위 요정 그림 (`assets/fairy/fairy_<자세>.png`, 소현 제공 시트에서 추출).
enum FairyPose {
  idle,
  happy,
  love,
  sparkle,
  sideLeft,
  sideRight,
  back,
  front2;

  /// 이동 방향(가로)에 맞는 옆모습.
  static FairyPose facing(double dx) =>
      dx < -2 ? sideLeft : (dx > 2 ? sideRight : idle);

  String get asset =>
      'assets/fairy/fairy_${switch (this) {
        sideLeft => 'side_l',
        sideRight => 'side_r',
        _ => name,
      }}.png';
}

/// 칸 위의 조각 하나. 그림은 아직 이모지(임시)다.
class PieceView extends StatelessWidget {
  const PieceView({
    super.key,
    required this.piece,
    this.glow = false,
    this.reachable = true,
    this.fairyPose = FairyPose.idle,
    this.labLevel = 1,
    this.linked = 0,
  });

  final Piece piece;

  /// 요정에게 끌고 가는 아이템이 주문에 맞을 때 등.
  final bool glow;

  /// 묶인 칸이 지금 풀 수 있는 자리인가.
  final bool reachable;

  /// 보드 위 요정의 자세·표정.
  final FairyPose fairyPose;

  /// 연구소 칸에 보일 연구소 레벨.
  final int labLevel;

  /// 정령이 균사로 이어진 이웃 정령 수 (0~4).
  final int linked;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.biggest.shortestSide;
        return switch (piece) {
          ItemPiece(:final chain, :final level) =>
            isSpiritLevel(level)
                ? _Bob(
                    seed: chain.index * 7 + level,
                    child: _item(s, chain, level, face: true),
                  )
                : _item(s, chain, level),
          final GeneratorPiece g => _generator(s, g),
          LockedPiece(:final chain, :final level) => _locked(s, chain, level),
          FairyPiece() => _fairy(s),
          ReagentPiece(:final kind) => _reagent(s, kind),
          LabPiece() => _lab(s),
        };
      },
    );
  }

  Widget _item(double s, Chain chain, int level, {bool face = false}) {
    final color = switch (chain) {
      Chain.wood => const Color(0xFF8D5A2B),
      Chain.flower => const Color(0xFFD45C9A),
      Chain.stone => const Color(0xFF5E7A8C),
    };
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: s * 0.78,
          height: s * 0.78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFF4DC).withValues(alpha: 0.35),
            border: Border.all(
              color: color.withValues(alpha: 0.7),
              width: s * 0.025,
            ),
            boxShadow: [
              if (level == maxLevel)
                const BoxShadow(color: Color(0xFFFFE27A), blurRadius: 12),
              // 균사로 이어진 정령: 이웃이 많을수록 초록빛이 짙다.
              if (isSpiritLevel(level) && linked > 0)
                BoxShadow(
                  color: const Color(
                    0xFF8BE07A,
                  ).withValues(alpha: 0.25 + 0.15 * linked),
                  blurRadius: 6.0 + 3 * linked,
                ),
            ],
          ),
        ),
        itemImage(chain, level, s * 0.7),
        // 정령 임시 그림: 아이템 그림에 얼굴(눈·볼)을 얹어 재료와 구분한다.
        if (face)
          SizedBox(
            width: s * 0.7,
            height: s * 0.7,
            child: CustomPaint(painter: _FacePainter(chain)),
          ),
        if (isSpiritLevel(level))
          Positioned(
            left: s * 0.02,
            top: s * 0.0,
            child: Text(
              linked > 0 ? '✨' : '✦',
              style: TextStyle(
                fontSize: s * 0.2,
                color: const Color(0xFFFFF4A0),
                shadows: const [
                  Shadow(color: Color(0xFF6FD06A), blurRadius: 6),
                ],
              ),
            ),
          ),
        Positioned(
          right: s * 0.04,
          bottom: s * 0.04,
          child: Container(
            width: s * 0.3,
            height: s * 0.3,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(
              '$level',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: s * 0.18,
                height: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _generator(double s, GeneratorPiece g) {
    final left = g.cooldownLeft(DateTime.now());
    final resting = g.charges <= 0 && left != null;
    final status = resting
        ? '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'
        : '탭 ${g.charges}';
    return Opacity(
      opacity: resting ? 0.6 : 1,
      child: _generatorBody(s, g.spec, g.level, status),
    );
  }

  Widget _generatorBody(
    double s,
    GeneratorSpec spec,
    int level,
    String status,
  ) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: s * 0.9,
        height: s * 0.9,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              const Color(0xFFFFE9A8).withValues(alpha: 0.55),
              const Color(0x00FFE9A8),
            ],
          ),
        ),
      ),
      generatorImage(spec.chain, s * 0.92),
      Positioned(
        bottom: s * 0.03,
        child: Text(
          status,
          style: TextStyle(
            color: const Color(0xFFFFE9A8),
            fontSize: s * 0.14,
            fontWeight: FontWeight.bold,
            shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
          ),
        ),
      ),
      Positioned(
        left: s * 0.02,
        top: s * 0.02,
        child: _badge(s, 'Lv$level', const Color(0xFF6B4A2B)),
      ),
    ],
  );

  static Widget _badge(double s, String text, Color color) => Container(
    padding: EdgeInsets.symmetric(horizontal: s * 0.04, vertical: s * 0.01),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(s * 0.08),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: s * 0.13,
        fontWeight: FontWeight.bold,
        height: 1.1,
      ),
    ),
  );

  /// 묶인 칸: 아이템이 덩굴에 묶여 어둡게 보인다. [reachable]이 아니면 더 어둡다.
  Widget _locked(double s, Chain chain, int level) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(s * 0.12),
          color: const Color(
            0xFF1E2A14,
          ).withValues(alpha: reachable ? 0.45 : 0.7),
        ),
      ),
      Opacity(opacity: reachable ? 0.8 : 0.45, child: _item(s, chain, level)),
    ],
  );

  /// 과학자의 시약 (보라·무지개·흑색). 흑색은 빛이 없어서 후광도 없다.
  Widget _reagent(double s, ReagentKind kind) => Stack(
    alignment: Alignment.center,
    children: [
      if (kind != ReagentKind.black)
        Container(
          width: s * 0.9,
          height: s * 0.9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                (kind == ReagentKind.rainbow
                        ? const Color(0xFFFFF2B0)
                        : const Color(0xFFE4C8FF))
                    .withValues(alpha: 0.9),
                const Color(0x00E4C8FF),
              ],
            ),
          ),
        ),
      Image.asset(
        'assets/items/reagent_${kind.name}.png',
        width: s * 0.78,
        height: s * 0.78,
        filterQuality: FilterQuality.medium,
      ),
    ],
  );

  /// 연구소 칸 (임시 그림: 나무집을 보랏빛으로 물들이고 시약 병을 얹은 것).
  Widget _lab(double s) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: s * 0.95,
        height: s * 0.95,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              const Color(0xFFB58CE0).withValues(alpha: 0.8),
              const Color(0x00B58CE0),
            ],
          ),
        ),
      ),
      Image.asset(
        'assets/items/lab.png',
        width: s * 0.86,
        height: s * 0.86,
        filterQuality: FilterQuality.medium,
      ),
      Positioned(
        right: s * 0.02,
        bottom: s * 0.02,
        child: _badge(s, 'Lv$labLevel', const Color(0xFF6A3FA0)),
      ),
    ],
  );

  Widget _fairy(double s) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: s * 0.9,
        height: s * 0.9,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              (glow ? const Color(0xFFB8F27C) : const Color(0xFFFFF7B0))
                  .withValues(alpha: 0.95),
              const Color(0x00FFF7B0),
            ],
          ),
        ),
      ),
      Image.asset(
        fairyPose.asset,
        width: s * 1.0,
        height: s * 1.0,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      ),
    ],
  );
}

/// 정령의 얼굴 (임시): 동그란 눈 두 개와 볼터치.
class _FacePainter extends CustomPainter {
  const _FacePainter(this.chain);
  final Chain chain;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final eyeY = size.height * 0.52;
    final white = Paint()..color = const Color(0xFFFFFFFF);
    final pupil = Paint()..color = const Color(0xFF2B1D12);
    final cheek = Paint()
      ..color = const Color(0xFFFF8FA3).withValues(alpha: 0.55);
    for (final x in [0.38, 0.62]) {
      final c = Offset(w * x, eyeY);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w * 0.14, height: w * 0.17),
        white,
      );
      canvas.drawCircle(c.translate(0, w * 0.015), w * 0.045, pupil);
      canvas.drawCircle(c.translate(-w * 0.015, -w * 0.01), w * 0.015, white);
    }
    for (final x in [0.27, 0.73]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * x, eyeY + w * 0.1),
          width: w * 0.1,
          height: w * 0.05,
        ),
        cheek,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => false;
}

/// 정령이 살아 있다는 느낌: 위아래로 천천히 떠오른다. 정령마다 박자가 조금 다르다.
class _Bob extends StatefulWidget {
  const _Bob({required this.seed, required this.child});
  final int seed;
  final Widget child;

  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1600 + (widget.seed % 5) * 120),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => LayoutBuilder(
      builder: (context, box) {
        final s = box.biggest.shortestSide;
        // 빛 알갱이: 정령 머리 위로 떠올라 사라진다 (에너지를 만든다는 표시).
        final t = (_c.value + widget.seed * 0.13) % 1;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: Offset(
                0,
                sin(_c.value * 2 * pi + widget.seed) * s * 0.03,
              ),
              child: child,
            ),
            Positioned(
              top: s * (0.1 - 0.35 * t),
              child: Opacity(
                opacity: (1 - t) * 0.9,
                child: Container(
                  width: s * 0.09,
                  height: s * 0.09,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFFFF4A0),
                    boxShadow: [
                      BoxShadow(color: Color(0xFFFFE27A), blurRadius: 6),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
