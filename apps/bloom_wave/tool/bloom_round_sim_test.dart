// temp (2026-12-02): compare "round" bloom orders on real stages with the same greedy player.
// OUT=<dir> STAGES=6,13,25 flutter test tool/bloom_round_sim_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/solver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// (name, order, blendMode)
const variants = [
  ('nearest', BloomOrder.nearest, 0),
  ('blend now', BloomOrder.blend, 0),
  ('pic center', BloomOrder.blend, 1),
  ('start ripple', BloomOrder.blend, 2),
];
final orders = [for (var k = 0; k < variants.length; k++) k];

class Run {
  Run(this.n);
  final int n;
  final bloomT = <int, int>{}; // cell -> tick
  final frames = <List<int>>[]; // per tick: cell states snapshot (0 empty,1 seed,2 sprout,3 bloom, +10 = bloomed this tick)
  bool cleared = false;
  final fills = <double>[];
  final jumps = <double>[];
  int maxSlots = 0;
}

img.ColorRgb8 hex(String h) {
  final v = int.parse(h.replaceAll('#', ''), radix: 16);
  return img.ColorRgb8((v >> 16) & 255, (v >> 8) & 255, v & 255);
}

Run simulate(Level l) {
  final g = _simulate(l, null);
  if (g.cleared) return g;
  final p = solve(l, l.options, 400000);
  return p.solvable == true ? _simulate(l, p.solution) : g;
}

Run _simulate(Level l, List<Action>? path) {
  final s = createState(l);
  final r = Run(s.cell.length);
  final w = l.width;
  final lastBySlot = <int, int>{};
  var t = 0;
  void snap(Set<int> now) {
    r.frames.add([
      for (var i = 0; i < s.cell.length; i++)
        (switch (s.cell[i]) {
              empty => 0,
              seed => 1,
              sprout => 2,
              _ => 3,
            }) +
            (now.contains(i) ? 10 : 0),
    ]);
  }

  void record(List<TickEvent> evs) {
    for (final ev in evs) {
      final now = <int>{};
      for (final b in ev.blooms) {
        for (final i in b.cells) {
          r.bloomT[i] = t;
          now.add(i);
          final p = lastBySlot[b.slot];
          if (p != null) {
            final dx = p % w - i % w, dy = p ~/ w - i ~/ w;
            r.jumps.add(math.sqrt((dx * dx + dy * dy).toDouble()));
          }
          lastBySlot[b.slot] = i;
        }
      }
      for (final e in ev.emptied) {
        lastBySlot.remove(e);
      }
      r.maxSlots = math.max(r.maxSlots, ev.blooms.length);
      // roundness: bloomed count / art cells inside the smallest centroid circle that holds them
      final bl = [for (var i = 0; i < s.cell.length; i++) if (s.cell[i] == bloom) i];
      if (bl.length >= 6) {
        var cx = 0.0, cy = 0.0;
        for (final i in bl) {
          cx += i % w;
          cy += i ~/ w;
        }
        cx /= bl.length;
        cy /= bl.length;
        var rr = 0.0;
        for (final i in bl) {
          rr = math.max(rr, math.pow(i % w - cx, 2) + math.pow(i ~/ w - cy, 2).toDouble());
        }
        var inside = 0;
        for (var i = 0; i < s.cell.length; i++) {
          if (l.cells[i] != empty &&
              math.pow(i % w - cx, 2) + math.pow(i ~/ w - cy, 2) <= rr + 1e-9) {
            inside++;
          }
        }
        r.fills.add(bl.length / inside);
      }
      snap(now);
      t++;
    }
  }

  snap({});
  if (path != null) {
    for (final a in path) {
      record(applyAction(l, s, a, l.options));
    }
    r.cleared = s.status == Status.cleared;
    return r;
  }
  var guard = 0;
  while (s.status == Status.playing && guard++ < 20000) {
    final opt = l.options;
    int? best;
    for (var k = 0; k < s.lanes.length; k++) {
      if (!canDeploy(s, k)) continue;
      final c = s.lanes[k].first.color;
      if (s.sproutCount[c] == 0) continue;
      if (best == null || s.sproutCount[c] > s.sproutCount[s.lanes[best].first.color]) best = k;
    }
    if (best != null && (opt.realtime || !isActive(s))) {
      record(applyAction(l, s, Deploy(best), opt));
    } else if (isActive(s)) {
      record(applyAction(l, s, const Tick(), opt));
    } else {
      final any = [for (var k = 0; k < s.lanes.length; k++) if (canDeploy(s, k)) k];
      if (any.isEmpty) break;
      record(applyAction(l, s, Deploy(any.first), opt));
    }
  }
  r.cleared = s.status == Status.cleared;
  return r;
}

void main() {
  test('round bloom sim', () {
    final pack = [
      for (final j in jsonDecode(File('assets/levels/pack-01.json').readAsStringSync()) as List)
        Level.fromJson(j as Map<String, dynamic>),
    ];
    final out = Platform.environment['OUT'] ?? 'build/round_sim';
    Directory(out).createSync(recursive: true);
    final stages = (Platform.environment['STAGES'] ?? '6,13,21,25,40,90')
        .split(',')
        .map(int.parse)
        .toList();
    final font = img.arial14;
    final summary = <int, List<(double, double, bool)>>{for (final o in orders) o: []};
    final heat = <List<img.Image>>[];

    for (final st in stages) {
      final l = pack[st - 1];
      final runs = <int, Run>{};
      for (final o in orders) {
        bloomOrder = variants[o].$2;
        blendMode = variants[o].$3;
        runs[o] = simulate(l);
      }
      blendMode = 0;
      bloomOrder = BloomOrder.sprouted;
      final cs = l.width > 18 || l.height > 18 ? 9 : 13;
      final tw = l.width * cs, th = l.height * cs;
      const pad = 8, lab = 20;
      final pal = [for (final p in l.palette) hex(p)];
      // GIF: one tile per order side by side
      final frames = runs.values.map((r) => r.frames.length).reduce(math.max);
      final enc = img.GifEncoder(delay: 7, repeat: 0);
      for (var f = 0; f < frames + 12; f++) {
        final im = img.Image(width: orders.length * (tw + pad) + pad, height: th + lab + pad);
        img.fill(im, color: img.ColorRgb8(30, 26, 22));
        for (var k = 0; k < orders.length; k++) {
          final r = runs[orders[k]]!;
          final fr = r.frames[math.min(f, r.frames.length - 1)];
          final ox = pad + k * (tw + pad), oy = lab;
          img.drawString(im, variants[orders[k]].$1, font: font, x: ox, y: 2, color: img.ColorRgb8(240, 230, 200));
          for (var i = 0; i < fr.length; i++) {
            final v = fr[i] % 10, now = fr[i] >= 10;
            if (v == 0) continue;
            final x = ox + (i % l.width) * cs, y = oy + (i ~/ l.width) * cs;
            final c = pal[l.cells[i]];
            if (v == 3) {
              img.fillRect(im, x1: x, y1: y, x2: x + cs - 2, y2: y + cs - 2, color: c);
              if (now) {
                img.drawRect(im, x1: x, y1: y, x2: x + cs - 2, y2: y + cs - 2, color: img.ColorRgb8(255, 255, 255), thickness: 2);
              }
            } else {
              img.fillRect(im, x1: x, y1: y, x2: x + cs - 2, y2: y + cs - 2, color: img.ColorRgb8(70, 55, 42));
              if (v == 2) {
                final m = cs ~/ 2 - 1;
                img.fillRect(im, x1: x + m - 2, y1: y + m - 2, x2: x + m + 1, y2: y + m + 1, color: c);
              }
            }
          }
        }
        enc.addFrame(im);
      }
      File('$out/stage_$st.gif').writeAsBytesSync(enc.finish()!);

      // heat map tiles: bloom tick as banded colour (bands = wave fronts every 4 ticks)
      final row = <img.Image>[];
      for (final o in orders) {
        final r = runs[o]!;
        final maxT = r.bloomT.values.fold(1, math.max);
        final im = img.Image(width: tw, height: th);
        img.fill(im, color: img.ColorRgb8(30, 26, 22));
        for (var i = 0; i < l.cells.length; i++) {
          if (l.cells[i] == empty) continue;
          final tt = r.bloomT[i];
          final x = (i % l.width) * cs, y = (i ~/ l.width) * cs;
          img.ColorRgb8 c;
          if (tt == null) {
            c = img.ColorRgb8(80, 80, 80);
          } else {
            final u = tt / maxT; // 0 ??1: deep blue ??yellow
            final band = (tt ~/ 4).isEven ? 1.0 : 0.8;
            c = img.ColorRgb8(
              ((40 + 215 * u) * band).round(),
              ((40 + 180 * math.sin(u * math.pi * 0.9)) * band).round(),
              ((200 * (1 - u) + 30) * band).round(),
            );
          }
          img.fillRect(im, x1: x, y1: y, x2: x + cs - 2, y2: y + cs - 2, color: c);
        }
        row.add(im);
        final mf = r.fills.isEmpty ? 1.0 : r.fills.reduce((a, b) => a + b) / r.fills.length;
        final mj = r.jumps.isEmpty ? 1.0 : r.jumps.reduce((a, b) => a + b) / r.jumps.length;
        summary[o]!.add((mf, mj, r.cleared));
        // ignore: avoid_print
        print('stage $st ${l.width}x${l.height} ${variants[o].$1.padRight(12)} fill ${mf.toStringAsFixed(2)}  jump ${mj.toStringAsFixed(2)}  ticks ${r.frames.length - 1}  slots<=${r.maxSlots}  ${r.cleared ? 'clear' : 'FAIL'}');
      }
      heat.add(row);
    }
    // sheet
    final tw = heat.map((r) => r.first.width).reduce(math.max);
    final th = heat.map((r) => r.first.height).reduce(math.max);
    const pad = 10, lab = 20;
    final sheet = img.Image(width: 70 + orders.length * (tw + pad), height: lab + heat.length * (th + pad));
    img.fill(sheet, color: img.ColorRgb8(20, 18, 16));
    for (var k = 0; k < orders.length; k++) {
      img.drawString(sheet, variants[orders[k]].$1, font: font, x: 70 + k * (tw + pad), y: 2, color: img.ColorRgb8(240, 230, 200));
    }
    for (var r = 0; r < heat.length; r++) {
      img.drawString(sheet, 'st ${stages[r]}', font: font, x: 6, y: lab + r * (th + pad) + 4, color: img.ColorRgb8(240, 230, 200));
      for (var k = 0; k < orders.length; k++) {
        img.compositeImage(sheet, heat[r][k], dstX: 70 + k * (tw + pad), dstY: lab + r * (th + pad));
      }
    }
    File('$out/heat.png').writeAsBytesSync(img.encodePng(sheet));
    for (final o in orders) {
      final v = summary[o]!;
      final f = v.map((e) => e.$1).reduce((a, b) => a + b) / v.length;
      final j = v.map((e) => e.$2).reduce((a, b) => a + b) / v.length;
      // ignore: avoid_print
      print('ALL ${variants[o].$1.padRight(12)} fill ${f.toStringAsFixed(2)}  jump ${j.toStringAsFixed(2)}  cleared ${v.where((e) => e.$3).length}/${v.length}');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
