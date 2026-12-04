// temp measurement: solvability of pack stages under each bloom order
import 'dart:convert';
import 'dart:io';

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('solvable under surrounded', () {
    final pack = [
      for (final j in jsonDecode(File('assets/levels/pack-01.json').readAsStringSync()) as List)
        Level.fromJson(j as Map<String, dynamic>),
    ];
    const n = 300;
    final bad = <int>[], unknown = <int>[];
    bloomOrder = BloomOrder.values.byName(Platform.environment['ORDER'] ?? 'topDown');
    // ignore: avoid_print
    print('order ${bloomOrder.name}');
    for (var k = 0; k < n; k++) {
      final l = pack[k];
      final r = solve(l, l.options, 200000);
      if (r.solvable == false) bad.add(k + 1);
      if (r.solvable == null) unknown.add(k + 1);
    }
    bloomOrder = BloomOrder.sprouted;
    // ignore: avoid_print
    print('stages 1..$n  unsolvable ${bad.length}: $bad\n  undecided ${unknown.length}: $unknown');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
