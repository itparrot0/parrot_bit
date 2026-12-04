import 'package:flutter/material.dart';

import '../domain/forest_game.dart';

/// 칸 위의 조각 하나. 그림은 아직 이모지(임시)다.
class PieceView extends StatelessWidget {
  const PieceView({super.key, required this.piece, this.glow = false});

  final Piece piece;

  /// 요정에게 끌고 가는 아이템이 주문에 맞을 때 등.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.biggest.shortestSide;
        return switch (piece) {
          ItemPiece(:final chain, :final level) => _item(s, chain, level),
          GeneratorPiece(:final spec) => _generator(s, spec),
          ObstaclePiece(:final kind, :final hp) => _obstacle(s, kind, hp),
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
            color: const Color(0xFFFFF4DC).withValues(alpha: 0.82),
            border: Border.all(color: color, width: s * 0.035),
            boxShadow: [
              if (level == maxLevel)
                const BoxShadow(color: Color(0xFFFFE27A), blurRadius: 12),
            ],
          ),
        ),
        _emoji(itemIcon(chain, level), s * 0.42),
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
        width: s * 0.86,
        height: s * 0.86,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(s * 0.2),
          color: const Color(0xFF3E6B2F).withValues(alpha: 0.85),
          border: Border.all(color: const Color(0xFFFFD45C), width: s * 0.04),
        ),
      ),
      _emoji(spec.icon, s * 0.5),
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

  /// 장애물: 남은 내구도를 아래 점으로 보여 준다. 깎일수록 밝아진다.
  Widget _obstacle(double s, Obstacle kind, int hp) {
    final max = obstacleHp[kind]!;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s * 0.12),
        color: Colors.black.withValues(alpha: 0.2 + 0.35 * hp / max),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.55 + 0.45 * hp / max,
            child: _emoji(obstacleIcon[kind]!, s * 0.5),
          ),
          Positioned(
            bottom: s * 0.06,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < max; i++)
                  Container(
                    width: s * 0.09,
                    height: s * 0.09,
                    margin: EdgeInsets.symmetric(horizontal: s * 0.012),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < hp ? const Color(0xFFFFE9A8) : Colors.white24,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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
