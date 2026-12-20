import 'package:flutter/material.dart';

import '../domain/forest_game.dart';
import 'piece_view.dart';

/// 보드판 이미지(`assets/forest/board.webp`, 937×1679) 안에서 6×8 칸이 차지하는 범위 (픽셀).
/// 이미지를 바꾸면 여기만 고친다.
abstract final class BoardArt {
  static const String image = 'assets/forest/board.webp';
  static const String soilPlain = 'assets/forest/soil_plain.png';
  static const String soilFlower = 'assets/forest/soil_flower.png';

  static const double width = 937;
  static const double height = 1679;
  static const Rect grid = Rect.fromLTRB(72, 580, 863, 1607);

  /// 보드 위 동굴 그림 영역 (요정의 요청·용광로 예고를 띄우는 자리).
  static const Rect cave = Rect.fromLTRB(0, 0, 937, 548);

  /// 이음돌 자리 (동굴 입구 아래쪽 가운데). 풀린 칸의 빛줄기가 여기로 모인다.
  static const Offset ieumdol = Offset(468, 414);
}

/// 화면 크기에 맞춘 보드 좌표 계산.
class BoardGeometry {
  BoardGeometry(this.size) : scale = size.width / BoardArt.width;

  final Size size;
  final double scale;

  Rect get grid => Rect.fromLTRB(
    BoardArt.grid.left * scale,
    BoardArt.grid.top * scale,
    BoardArt.grid.right * scale,
    BoardArt.grid.bottom * scale,
  );

  double get cellW => grid.width / boardColumns;
  double get cellH => grid.height / boardRows;

  Rect cellRect(Pos p) => Rect.fromLTWH(
    grid.left + p.col * cellW,
    grid.top + p.row * cellH,
    cellW,
    cellH,
  );

  Pos? posAt(Offset local) {
    if (!grid.contains(local)) return null;
    final col = ((local.dx - grid.left) / cellW).floor();
    final row = ((local.dy - grid.top) / cellH).floor();
    final p = (col: col, row: row);
    return ForestGame.inBoard(p) ? p : null;
  }

  Rect get cave => Rect.fromLTRB(
    BoardArt.cave.left * scale,
    BoardArt.cave.top * scale,
    BoardArt.cave.right * scale,
    BoardArt.cave.bottom * scale,
  );
}

/// 보드 그림. 입력은 [GameScreen]이 받아서 넘겨준다.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.game,
    this.dragFrom,
    this.hidden = const {},
    this.hover,
    this.hoverOk = false,
    this.popPos,
    this.popTick = 0,
    this.selected,
    this.cave,
    this.fairyPose = FairyPose.idle,
  });

  final ForestGame game;
  final Pos? dragFrom;

  /// 조각이 날아오는 중이라 비워 둘 칸.
  final Set<Pos> hidden;
  final Pos? hover;
  final bool hoverOk;
  final Pos? popPos;
  final int popTick;
  final Pos? selected;

  /// 동굴 그림 위에 겹칠 것 (요정의 요청 말풍선 등). 동굴 영역 크기로 놓인다.
  final Widget? cave;

  /// 보드 위 요정의 자세·표정 (축복, 배달 때 잠깐 바뀐다).
  final FairyPose fairyPose;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: BoardArt.width / BoardArt.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final geo = BoardGeometry(c.biggest);
          final inset = geo.cellW * 0.035;
          final cells = [
            for (var row = 0; row < boardRows; row++)
              for (var col = 0; col < boardColumns; col++) (col: col, row: row),
          ];
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 위 가장자리를 배경 쪽으로 부드럽게 녹인다.
              Positioned.fill(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
                    stops: [0, 0.06],
                  ).createShader(r),
                  child: Image.asset(
                    BoardArt.image,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              if (cave != null)
                Positioned.fromRect(rect: geo.cave, child: cave!),
              for (final p in cells) _soil(geo, p, inset),
              // 균사: 상하좌우로 붙은 정령 사이를 잇는 빛나는 실.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MyceliumPainter(
                      links: [
                        for (final (a, b) in game.myceliumLinks)
                          if (a != dragFrom && b != dragFrom)
                            (geo.cellRect(a).center, geo.cellRect(b).center),
                      ],
                      width: geo.cellW,
                    ),
                  ),
                ),
              ),
              for (final p in cells) _cell(geo, p, inset),
            ],
          );
        },
      ),
    );
  }

  Widget _soil(BoardGeometry geo, Pos p, double inset) => Positioned.fromRect(
    rect: geo.cellRect(p).deflate(inset),
    child: Image.asset(
      BoardArt.soilPlain,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    ),
  );

  Widget _cell(BoardGeometry geo, Pos p, double inset) {
    final rect = geo.cellRect(p).deflate(inset);
    final piece = game.at(p);
    final isHover = hover == p && dragFrom != p;
    return Positioned.fromRect(
      rect: rect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (piece != null)
            Opacity(
              opacity: hidden.contains(p)
                  ? 0
                  : dragFrom == p
                  ? 0.3
                  : 1,
              child: _Pop(
                key: ValueKey('${p.col},${p.row},${popPos == p ? popTick : 0}'),
                active: popPos == p,
                child: PieceView(
                  piece: piece,
                  fairyPose: fairyPose,
                  labLevel: game.labLevel,
                  fusionOn: game.fusionOn,
                  reachable: piece is! LockedPiece || game.isReachable(p),
                ),
              ),
            ),
          if (popPos == p)
            _Sparkle(key: ValueKey('spark$popTick'), size: rect.width),
          if (isHover || selected == p)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(rect.width * 0.12),
                border: Border.all(
                  color: isHover
                      ? (hoverOk ? const Color(0xFFB8F27C) : Colors.white70)
                      : const Color(0xFFFFE27A),
                  width: 3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 머지·생성 직후 칸이 톡 튀는 효과.
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.elasticOut,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: child,
    );
  }
}

/// 여행자 곁의 빛 정령이 머지한 자리를 감싸는 연출 (연결의 힘).
class _Sparkle extends StatelessWidget {
  const _Sparkle({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        builder: (context, t, _) => Opacity(
          opacity: (1 - t).clamp(0, 1),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFF1A8).withValues(alpha: 0.8),
                  blurRadius: size * (0.2 + 0.5 * t),
                  spreadRadius: size * 0.15 * t,
                ),
              ],
            ),
            alignment: Alignment.topRight,
            child: Transform.translate(
              offset: Offset(0, -size * 0.25 * t),
              child: Text('✨', style: TextStyle(fontSize: size * 0.3)),
            ),
          ),
        ),
      ),
    );
  }
}

/// 균사 실: 정령 사이를 굵은 빛과 가는 심으로 잇는다.
class _MyceliumPainter extends CustomPainter {
  _MyceliumPainter({required this.links, required this.width});

  final List<(Offset, Offset)> links;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = const Color(0xFFB8F27C).withValues(alpha: 0.45)
      ..strokeWidth = width * 0.16
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.06);
    final core = Paint()
      ..color = const Color(0xFFF2FFD8)
      ..strokeWidth = width * 0.035
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in links) {
      canvas
        ..drawLine(a, b, glow)
        ..drawLine(a, b, core);
    }
  }

  @override
  bool shouldRepaint(_MyceliumPainter old) => true;
}
