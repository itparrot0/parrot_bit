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

/// 칸 위의 조각 하나. 그림은 아직 이모지(임시)다.
class PieceView extends StatelessWidget {
  const PieceView({
    super.key,
    required this.piece,
    this.glow = false,
    this.reachable = true,
  });

  final Piece piece;

  /// 요정에게 끌고 가는 아이템이 주문에 맞을 때 등.
  final bool glow;

  /// 묶인 칸이 지금 풀 수 있는 자리인가.
  final bool reachable;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.biggest.shortestSide;
        return switch (piece) {
          ItemPiece(:final chain, :final level) => _item(s, chain, level),
          GeneratorPiece(:final spec) => _generator(s, spec),
          LockedPiece(:final chain, :final level) => _locked(s, chain, level),
          FairyPiece() => _fairy(s),
        };
      },
    );
  }

  Widget _emoji(String e, double size) => Text(
    e,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: size, height: 1),
  );

  Widget _item(double s, Chain chain, int level) {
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
            ],
          ),
        ),
        itemImage(chain, level, s * 0.7),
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

  Widget _generator(double s, GeneratorSpec spec) => Stack(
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
          '탭',
          style: TextStyle(
            color: const Color(0xFFFFE9A8),
            fontSize: s * 0.14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ],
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
      Positioned(left: s * 0.04, top: s * 0.02, child: _emoji('🌿', s * 0.26)),
      Positioned(
        right: s * 0.04,
        top: s * 0.02,
        child: _emoji(reachable ? '🔓' : '🔒', s * 0.2),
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
      _emoji('🧚', s * 0.58),
    ],
  );
}
