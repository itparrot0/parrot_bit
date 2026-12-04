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

  /// 동굴 입구 (용광로 예고를 띄우는 자리).
  static const Offset caveMouth = Offset(468, 360);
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

  Offset get caveMouth => BoardArt.caveMouth * scale;
}

/// 보드 그림. 입력은 [GameScreen]이 받아서 넘겨준다.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.game,
    required this.auraCenter,
    this.dragFrom,
    this.hover,
    this.hoverOk = false,
    this.popPos,
    this.popTick = 0,
    this.selected,
  });

  final ForestGame game;

  /// 꽃 핀 흙을 깔 중심 (요정 위치, 요정을 끌고 있으면 손가락 아래 칸).
  final Pos auraCenter;
  final Pos? dragFrom;
  final Pos? hover;
  final bool hoverOk;
  final Pos? popPos;
  final int popTick;
  final Pos? selected;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: BoardArt.width / BoardArt.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final geo = BoardGeometry(c.biggest);
          final aura = {
            for (var dc = -1; dc <= 1; dc++)
              for (var dr = -1; dr <= 1; dr++)
                if (dc != 0 || dr != 0)
                  (col: auraCenter.col + dc, row: auraCenter.row + dr),
          };
          final inset = geo.cellW * 0.035;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Image.asset(
                  BoardArt.image,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              if (game.furnaceTeased) _FurnaceTeaser(geo: geo, won: game.won),
              for (var row = 0; row < boardRows; row++)
                for (var col = 0; col < boardColumns; col++)
                  _cell(geo, (col: col, row: row), aura, inset),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(BoardGeometry geo, Pos p, Set<Pos> aura, double inset) {
    final rect = geo.cellRect(p).deflate(inset);
    final piece = game.at(p);
    final flowered = aura.contains(p);
    final isHover = hover == p && dragFrom != p;
    return Positioned.fromRect(
      rect: rect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Image.asset(
              flowered ? BoardArt.soilFlower : BoardArt.soilPlain,
              key: ValueKey(flowered),
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
          ),
          if (piece != null)
            Opacity(
              opacity: dragFrom == p ? 0.3 : 1,
              child: _Pop(
                key: ValueKey('${p.col},${p.row},${popPos == p ? popTick : 0}'),
                active: popPos == p,
                child: PieceView(piece: piece),
              ),
            ),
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

/// 돌 생성기가 열리면 동굴 입구에 드워프가 나타나 용광로를 예고한다.
class _FurnaceTeaser extends StatelessWidget {
  const _FurnaceTeaser({required this.geo, required this.won});
  final BoardGeometry geo;
  final bool won;

  @override
  Widget build(BuildContext context) {
    final w = geo.size.width * 0.5;
    return Positioned(
      left: geo.caveMouth.dx - w / 2,
      top: geo.caveMouth.dy - geo.size.width * 0.08,
      width: w,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('🧔⛏️', style: TextStyle(fontSize: geo.size.width * 0.08)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              won ? '용광로가 열렸어요!' : '🔒 용광로\n축복받은 광석을 가져와',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: geo.size.width * 0.032,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
