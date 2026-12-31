import 'package:flutter/material.dart';

import '../domain/forest_game.dart';
import 'piece_view.dart';

/// 글 없는 그림 안내: 손가락이 조각을 [from]에서 [to]로 끌어가는 모습을 되풀이한다.
///
/// - 연구소로 보내기: 정령 위에 ⚡(두면 에너지), 도착하면 연구소 위에 🔬(연구 데이터).
/// - 정령끼리 붙이기: 도착하면 +20%.
/// - 시약 섞기: 도착하면 ✨. 흑색 시약 붓기: 도착하면 🧪.
/// 누르는 것을 막지 않는다. 직접 한 번 해 보면 사라진다 ([ForestGame.noteHints]).
class DragHint extends StatefulWidget {
  const DragHint({
    super.key,
    required this.from,
    required this.to,
    required this.cell,
    required this.piece,
    required this.kind,
  });

  /// 화면 쌓기(Stack) 안 좌표: 칸 가운데.
  final Offset from, to;
  final double cell;
  final Piece piece;
  final HintKind kind;

  @override
  State<DragHint> createState() => _DragHintState();
}

class _DragHintState extends State<DragHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final s = widget.cell;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final appear = _seg(t, 0, 0.12);
          final move = Curves.easeInOut.transform(_seg(t, 0.15, 0.65));
          final arrive = _seg(t, 0.65, 0.8);
          final fade = 1 - _seg(t, 0.88, 1);
          final p = Offset.lerp(widget.from, widget.to, move)!;
          final ghost = (appear * fade).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 출발 칸 위: 두면 만드는 것 (⚡).
              if (widget.kind == HintKind.lab)
                _icon(widget.from.translate(0, -s * 0.62), '⚡', s, 1 - move),
              // 도착하면 무엇이 되는지.
              if (arrive > 0)
                _icon(
                  widget.to.translate(0, -s * 0.62),
                  switch (widget.kind) {
                    HintKind.lab => '🔬',
                    HintKind.mycelium => '+20%',
                    HintKind.mix => '✨',
                    HintKind.fusion => '🧪',
                  },
                  s,
                  arrive * fade,
                  scale: 0.7 + 0.5 * arrive,
                  color: widget.kind == HintKind.mycelium
                      ? const Color(0xFFB8F27C)
                      : const Color(0xFFFFF4A0),
                ),
              // 끌려가는 조각 (반투명).
              Positioned(
                left: p.dx - s * 0.45,
                top: p.dy - s * 0.45,
                width: s * 0.9,
                height: s * 0.9,
                child: Opacity(
                  opacity: ghost * 0.65,
                  child: PieceView(piece: widget.piece),
                ),
              ),
              // 손가락.
              Positioned(
                left: p.dx - s * 0.05,
                top: p.dy + s * 0.05,
                child: Opacity(
                  opacity: ghost,
                  child: Transform.scale(
                    scale: t < 0.15 ? 1 - 0.15 * _seg(t, 0.1, 0.15) : 0.85,
                    child: Icon(
                      Icons.touch_app,
                      size: s * 0.6,
                      color: Colors.white,
                      shadows: const [
                        Shadow(color: Colors.black87, blurRadius: 6),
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

  Widget _icon(
    Offset c,
    String text,
    double s,
    double opacity, {
    double scale = 1,
    Color color = const Color(0xFFFFF4A0),
  }) => Positioned(
    left: c.dx - s * 0.5,
    top: c.dy - s * 0.25,
    width: s,
    height: s * 0.5,
    child: Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: Center(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: s * 0.08),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(s * 0.2),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: s * 0.28,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
