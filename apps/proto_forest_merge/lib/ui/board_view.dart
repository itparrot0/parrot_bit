import 'package:flutter/material.dart';

import '../domain/forest_game.dart';
import 'piece_view.dart';

/// 보드판 이미지(`assets/forest/board.webp`, 937×1679) 안에서 6×8 칸이 차지하는 범위 (픽셀).
/// 이미지를 바꾸면 여기만 고친다.
abstract final class BoardArt {
  /// 위쪽 장면 그림 (동굴 앞). 보드 뒤 배경으로 깐다.
  static const String caveImage = 'assets/forest/cave.webp';
  static const String soilPlain = 'assets/forest/soil_plain.png';
  static const String soilFlower = 'assets/forest/soil_flower.png';

  /// 나무 쟁반 보드 (시안 1, 12-31 소현 님 선택). 단위는 가상의 그림 px.
  static const double width = 937;
  static const double pad = 30;
  static const double cellW = (width - pad * 2) / 6;
  static const double cellH = cellW * 0.974;
  static const double height = pad * 2 + cellH * 8;
  static const Rect grid = Rect.fromLTWH(pad, pad, cellW * 6, cellH * 8);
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
    this.fairyPose = FairyPose.idle,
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

  /// 보드 위 요정의 자세·표정 (축복, 배달 때 잠깐 바뀐다).
  final FairyPose fairyPose;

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
              // 나무 쟁반.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(geo.scale * 60),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF8A5A2E), Color(0xFF6B4220)],
                    ),
                    border: Border.all(
                      color: const Color(0xFF3E2410),
                      width: geo.scale * 8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4A2C14),
                        offset: Offset(0, geo.scale * 26),
                      ),
                      BoxShadow(
                        color: const Color(0x73000000),
                        offset: Offset(0, geo.scale * 46),
                        blurRadius: geo.scale * 70,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: geo.grid.inflate(geo.scale * 4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A2C14),
                    borderRadius: BorderRadius.circular(geo.scale * 40),
                  ),
                ),
              ),
              for (final p in cells) _soil(geo, p, aura, inset),
              // 균사: 상하좌우로 붙은 정령 사이에 빛나는 실.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MyceliumPainter(geo, _myceliumLinks()),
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

  /// 균사로 이어진 정령 쌍 (오른쪽·아래쪽만 봐서 한 번씩).
  List<(Pos, Pos)> _myceliumLinks() {
    bool spirit(Pos p) {
      final q = game.at(p);
      return q is ItemPiece &&
          q.isSpirit &&
          !hidden.contains(p) &&
          dragFrom != p;
    }

    return [
      for (var row = 0; row < boardRows; row++)
        for (var col = 0; col < boardColumns; col++)
          if (spirit((col: col, row: row)))
            for (final n in [
              (col: col + 1, row: row),
              (col: col, row: row + 1),
            ])
              if (ForestGame.inBoard(n) && spirit(n)) ((col: col, row: row), n),
    ];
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
                  fairyPose: fairyPose,
                  reachable: piece is! LockedPiece || game.isReachable(p),
                  labLevel: game.labLevel,
                  linked: game.linkedSpirits(p),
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

class _MyceliumPainter extends CustomPainter {
  _MyceliumPainter(this.geo, this.links);
  final BoardGeometry geo;
  final List<(Pos, Pos)> links;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = const Color(0x668BE07A)
      ..strokeWidth = geo.cellW * 0.12
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final thread = Paint()
      ..color = const Color(0xFFD8FFC2)
      ..strokeWidth = geo.cellW * 0.03
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in links) {
      final pa = geo.cellRect(a).center, pb = geo.cellRect(b).center;
      canvas.drawLine(pa, pb, glow);
      canvas.drawLine(pa, pb, thread);
    }
  }

  @override
  bool shouldRepaint(_MyceliumPainter old) =>
      old.links.length != links.length ||
      !Iterable.generate(links.length).every((i) => old.links[i] == links[i]);
}
