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
    this.fusionOn = false,
  });

  final Piece piece;

  /// 연구소 칸에 보일 연구소 레벨과 융합 장치 상태.
  final int labLevel;
  final bool fusionOn;

  /// 요정에게 끌고 가는 아이템이 주문에 맞을 때 등.
  final bool glow;

  /// 묶인 칸이 지금 풀 수 있는 자리인가.
  final bool reachable;

  /// 보드 위 요정의 자세·표정.
  final FairyPose fairyPose;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.biggest.shortestSide;
        return switch (piece) {
          ItemPiece(:final chain, :final level) => _item(s, chain, level),
          final GeneratorPiece g => _generator(s, g),
          LockedPiece(:final chain, :final level) => _locked(s, chain, level),
          FairyPiece() => _fairy(s),
          ReagentPiece(:final kind) => _reagent(s, kind),
          LabPiece() => _lab(s),
        };
      },
    );
  }

  Widget _item(double s, Chain chain, int level) {
    final color = switch (chain) {
      Chain.wood => const Color(0xFF8D5A2B),
      Chain.flower => const Color(0xFFD45C9A),
      Chain.stone => const Color(0xFF5E7A8C),
    };
    final spirit = isSpiritLevel(level);
    return Stack(
      alignment: Alignment.center,
      children: [
        // 정령: 균사 빛(연두) 테두리와 후광으로 재료와 구분한다 (정령 그림은 아직 없음).
        if (spirit)
          Container(
            width: s * 0.92,
            height: s * 0.92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _Spirit.glow.withValues(alpha: 0.55),
                  _Spirit.glow.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        Container(
          width: s * 0.78,
          height: s * 0.78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFF4DC).withValues(alpha: 0.35),
            border: Border.all(
              color: spirit ? _Spirit.ring : color.withValues(alpha: 0.7),
              width: s * (spirit ? 0.045 : 0.025),
            ),
            boxShadow: [
              if (level == maxLevel)
                const BoxShadow(color: Color(0xFFFFE27A), blurRadius: 12),
            ],
          ),
        ),
        itemImage(chain, level, s * 0.7),
        if (spirit) _face(s),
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

  /// 정령 얼굴: 눈 두 개와 작은 입 (임시, 정령 그림이 오면 바꾼다).
  Widget _face(double s) => Positioned(
    top: s * 0.08,
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: s * 0.05, vertical: s * 0.015),
      decoration: BoxDecoration(
        color: const Color(0xEEFFF8E0),
        borderRadius: BorderRadius.circular(s * 0.1),
      ),
      child: Text(
        '•ᴗ•',
        style: TextStyle(
          fontSize: s * 0.15,
          height: 1,
          color: const Color(0xFF2E2418),
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );

  Widget _generator(double s, GeneratorPiece g) {
    final spec = g.spec;
    final resting = g.uses <= 0;
    final left = g.cooldownUntil?.difference(DateTime.now());
    String fmt(Duration d) {
      final sec = d.inSeconds.clamp(0, 1 << 30);
      return '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: resting ? 0.55 : 1, child: _generatorBody(s, spec)),
        Positioned(
          left: s * 0.02,
          top: s * 0.02,
          child: _tag(s, 'Lv${g.level}', const Color(0xFF5A3E1B)),
        ),
        Positioned(
          bottom: s * 0.0,
          child: resting
              ? _tag(
                  s,
                  '쉬는 중 ${left == null ? '' : fmt(left)}',
                  const Color(0xCC2A2A2A),
                )
              : _tag(s, '탭 ×${g.uses}', const Color(0xCC3C6E2E)),
        ),
      ],
    );
  }

  Widget _tag(double s, String text, Color bg) => Container(
    padding: EdgeInsets.symmetric(horizontal: s * 0.05, vertical: s * 0.01),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(s * 0.08),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: const Color(0xFFFFF4D0),
        fontSize: s * 0.13,
        fontWeight: FontWeight.bold,
        height: 1.1,
      ),
    ),
  );

  Widget _generatorBody(double s, GeneratorSpec spec) => Stack(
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

  /// 연구소 칸 (임시 그림). 왼쪽 위에 연구소 레벨, 융합 장치가 켜졌으면 플라스크.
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
        left: s * 0.02,
        top: s * 0.02,
        child: _tag(s, '연구소 Lv$labLevel', const Color(0xE64A3466)),
      ),
      if (fusionOn)
        Positioned(
          right: s * 0.02,
          bottom: s * 0.02,
          child: Image.asset(
            'assets/ui/menu_fusion.png',
            width: s * 0.3,
            height: s * 0.3,
          ),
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

/// 정령 표시 색 (균사의 빛).
abstract final class _Spirit {
  static const glow = Color(0xFFB8F27C);
  static const ring = Color(0xFF7CE0A0);
}
