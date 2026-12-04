import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/flood.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final raw =
      jsonDecode(File('assets/levels/flood-01.json').readAsStringSync())
          as List;

  test(
    'every pack stage clears with its stored optimal path within the limit',
    () {
      expect(raw.length, greaterThan(1000));
      for (final j in raw.cast<Map<String, dynamic>>()) {
        final l = Level.fromJson(j);
        final st = FloodStage.fromLevel(l);
        final g = FloodGame(st);
        expect(g.won, isFalse, reason: l.id);
        expect(st.limit, greaterThanOrEqualTo(st.opt), reason: l.id);
        final path = ((j['water'] as Map)['path'] as List).cast<int>();
        expect(path.length, st.opt, reason: l.id);
        for (final c in path) {
          expect(g.water(c), isNotEmpty, reason: '${l.id} color $c');
        }
        expect(g.won, isTrue, reason: l.id);
      }
    },
  );

  test('pack starts with the tutorial stages', () {
    expect(
      [for (final j in raw.take(4)) (j as Map)['id']],
      ['tut_flower', 'tut_target', 'tut_checker', 'tut_ladybug'],
    );
  });

  test('water blooms whole 4-connected regions touching the bloomed area', () {
    // 0 0 1
    // 1 2 1   start = cell 0 (top-left region of color 0)
    // 2 2 1
    final g = FloodGame(
      FloodStage(
        name: 't',
        ko: 't',
        w: 3,
        h: 3,
        colors: 3,
        palette: const [
          Color(0xFFFF0000),
          Color(0xFF00FF00),
          Color(0xFF0000FF),
        ],
        seeds: [0, 0, 1, 1, 2, 1, 2, 2, 1],
        starts: [0],
        opt: 2,
        limit: 3,
      ),
    );
    // cell 4 (color 2) is 4-adjacent to cell 1 (bloomed) → whole region {4,6,7} blooms
    final out = g.water(2);
    expect(out.map((e) => e.$1).toSet(), {4, 6, 7});
    expect(out.firstWhere((e) => e.$1 == 4).$2, 0);
    expect(out.firstWhere((e) => e.$1 == 6).$2, 2);
    // both color-1 regions ({2,5,8} and {3}) now touch the bloomed area
    expect(g.water(1).map((e) => e.$1).toSet(), {2, 5, 8, 3});
    expect(g.won, isTrue);
  });

  test('diagonal-only contact does not bloom', () {
    // 0 1
    // 1 0   start = cell 0; cell 3 (color 0) touches cell 0 only diagonally
    final g = FloodGame(
      FloodStage(
        name: 't',
        ko: 't',
        w: 2,
        h: 2,
        colors: 2,
        palette: const [Color(0xFFFF0000), Color(0xFF00FF00)],
        seeds: [0, 1, 1, 0],
        starts: [0],
        opt: 2,
        limit: 2,
      ),
    );
    expect(g.absorbable(0), isEmpty);
    expect(g.water(1).length, 2);
    expect(g.water(0).single.$1, 3);
  });

  test('running out of water loses', () {
    final g = FloodGame(
      FloodStage(
        name: 't',
        ko: 't',
        w: 3,
        h: 1,
        colors: 2,
        palette: const [Color(0xFFFF0000), Color(0xFF00FF00)],
        seeds: [0, 1, 0],
        starts: [0],
        opt: 2,
        limit: 1,
      ),
    );
    g.water(1);
    expect(g.lost, isTrue);
    expect(g.water(0), isEmpty);
  });
}
