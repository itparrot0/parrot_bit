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
    required this.auraCenter,
    this.dragFrom,
    this.hidden = const {},
    this.hover,
    this.hoverOk = false,
    this.popPos,
    this.popTick = 0,
    this.selected,
    this.cave,
  });

  final ForestGame game;

  /// 꽃 핀 흙을 깔 중심 (요정 위치, 요정을 끌고 있으면 손가락 아래 칸).
  /// 요정의 힘이 돌아오기 전(꽃밭 해금 전)에는 null.
  final Pos? auraCenter;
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

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: BoardArt.width / BoardArt.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final geo = BoardGeometry(c.biggest);
          final center = auraCenter;
          final aura = center == null
              ? const <Pos>{}
              : {
                  for (var dc = -1; dc <= 1; dc++)
                    for (var dr = -1; dr <= 1; dr++)
                      if (dc != 0 || dr != 0)
                        (col: center.col + dc, row: center.row + dr),
                };
          final inset = geo.cellW * 0.035;
          final cells = [
            for (var row = 0; row < boardRows; row++)
              for (var col = 0; col < boardColumns; col++) (col: col, row: row),
          ];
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
              if (cave != null)
                Positioned.fromRect(rect: geo.cave, child: cave!),
              for (final p in cells) _soil(geo, p, aura, inset),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _LightLines(
                      geo: geo,
                      freed: game.freed,
                      revealed: game.furnaceTeased,
                      lit: game.won,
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

  Widget _soil(BoardGeometry geo, Pos p, Set<Pos> aura, double inset) {
    final flowered = aura.contains(p);
    return Positioned.fromRect(
      rect: geo.cellRect(p).deflate(inset),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Image.asset(
          flowered ? BoardArt.soilFlower : BoardArt.soilPlain,
          key: ValueKey(flowered),
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }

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

/// 풀린 칸(다시 이어진 연결)의 빛.
/// - 풀린 칸마다 테두리가 은은하게 빛난다.
/// - 상하좌우로 맞닿은 풀린 칸끼리만 짧은 빛줄기로 이어진다 (보드를 가로지르지 않는다).
/// - 이음돌이 드러난 뒤(2막 끝)에는 맨 윗줄의 풀린 칸에서 이음돌로 빛줄기가 올라간다.
class _LightLines extends CustomPainter {
  _LightLines({
    required this.geo,
    required this.freed,
    required this.revealed,
    required this.lit,
  });

  final BoardGeometry geo;
  final Set<Pos> freed;
  final bool revealed;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    if (freed.isEmpty) return;
    final glow = Paint()
      ..color = const Color(0xFFFFF1A8).withValues(alpha: lit ? 0.6 : 0.35)
      ..strokeWidth = geo.cellW * 0.12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, geo.cellW * 0.06);
    final core = Paint()
      ..color = const Color(0xFFFFF8D0).withValues(alpha: lit ? 0.95 : 0.65)
      ..strokeWidth = geo.cellW * 0.03
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void link(Offset a, Offset b) {
      canvas.drawLine(a, b, glow);
      canvas.drawLine(a, b, core);
    }

    for (final p in freed) {
      final r = geo.cellRect(p).deflate(geo.cellW * 0.05);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.14)),
        glow,
      );
      final c = r.center;
      for (final n in [
        (col: p.col + 1, row: p.row),
        (col: p.col, row: p.row + 1),
      ]) {
        if (freed.contains(n)) link(c, geo.cellRect(n).center);
      }
      if (revealed && p.row == 0) link(c, BoardArt.ieumdol * geo.scale);
    }
  }

  @override
  bool shouldRepaint(_LightLines old) =>
      old.freed.length != freed.length ||
      old.revealed != revealed ||
      old.lit != lit ||
      old.geo.size != geo.size;
}
