// 시험 (2026-12-03): 씨앗 색 = 그림 색 그대로 두고, 그림 색 경계를 점묘처럼 흩뜨리면 퍼즐 깊이가 생기나
//   dart run tool/flood/flood_dither.dart   → tool/flood/dither/*.png 미리보기
// 칸마다 확률 p 로 반경 r 안 무작위 칸의 색을 가져온다 (경계 근처만 바뀌고 넓은 면 안쪽은 그대로).
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../levelgen/src/art_gen.dart';
import '../levelgen/src/art_source.dart';
import 'flood_measure.dart';

Board dither(Board b, double p, int r, math.Random rng) {
  final cells = List.of(b.cells);
  for (var i = 0; i < cells.length; i++) {
    if (b.cells[i] < 0 || rng.nextDouble() >= p) continue;
    final x = i % b.w, y = i ~/ b.w;
    final nx = (x + rng.nextInt(2 * r + 1) - r).clamp(0, b.w - 1);
    final ny = (y + rng.nextInt(2 * r + 1) - r).clamp(0, b.h - 1);
    final c = b.cells[ny * b.w + nx];
    if (c >= 0) cells[i] = c;
  }
  return Board(b.name, b.w, b.h, cells, b.colors)..build();
}

void main() {
  final rng = math.Random(3);
  final arts = [...artSources, ...generatedArts()];
  final picks = <(ArtSource, Board)>[];
  for (final a in arts) {
    final b = boardOf(a, 16);
    if (b == null || b.colors < 3 || math.max(b.w, b.h) < 10) continue;
    picks.add((a, b));
  }
  picks.shuffle(rng);
  final sample = picks.take(40).toList();
  Directory('tool/flood/dither').createSync(recursive: true);
  for (final (p, r) in [(0.0, 1), (0.3, 1), (0.5, 1), (0.4, 2), (0.6, 2)]) {
    final opts = <int>[], regs = <int>[];
    final r0 = <double>[], r1 = <double>[];
    var gave = 0;
    for (final (k, (a, b0)) in sample.indexed) {
      final b = p == 0 ? b0 : dither(b0, p, r, rng);
      final path = optimal(b, 200000);
      if (path == null) {
        gave++;
        continue;
      }
      opts.add(path.length);
      regs.add(b.regions);
      r0.add(randomClear(b, rng, 150, path.length, null));
      r1.add(randomClear(b, rng, 150, path.length + 1, null));
      if (k < 6)
        _png(a, b, 'tool/flood/dither/${a.name}_p${(p * 10).round()}r$r.png');
    }
    double avg(List<num> v) =>
        v.isEmpty ? 0 : v.fold<num>(0, (s, x) => s + x) / v.length;
    stdout.writeln(
      'p $p r $r: regions ${avg(regs).round()} opt ${avg(opts).toStringAsFixed(1)} '
      'random @opt ${(avg(r0) * 100).round()}%  @opt+1 ${(avg(r1) * 100).round()}%  (gave up $gave)',
    );
  }
}

void _png(ArtSource a, Board b, String path) {
  final hex = [
    for (final p in a.palette)
      if (a.rows.join().contains(p.split('=').first)) p.split('=').last,
  ];
  const s = 16;
  final im = img.Image(width: b.w * s, height: b.h * s);
  img.fill(im, color: img.ColorRgb8(51, 36, 27));
  for (var i = 0; i < b.cells.length; i++) {
    if (b.cells[i] < 0) continue;
    final v = int.parse(hex[b.cells[i]].substring(1), radix: 16);
    img.fillRect(
      im,
      x1: (i % b.w) * s,
      y1: (i ~/ b.w) * s,
      x2: (i % b.w) * s + s - 2,
      y2: (i ~/ b.w) * s + s - 2,
      color: img.ColorRgb8(v >> 16, (v >> 8) & 255, v & 255),
    );
  }
  File(path).writeAsBytesSync(img.encodePng(im));
}
