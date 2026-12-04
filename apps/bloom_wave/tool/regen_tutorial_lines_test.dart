// temp: regenerate pack lines for tutorial stages 1-2 from the current config, write into both pack files
import 'dart:convert';
import 'dart:io';

import 'package:bloom_wave/domain/engine.dart' show LevelName;
import 'package:flutter_test/flutter_test.dart';

import 'levelgen/src/build.dart';
import 'levelgen/src/config.dart';
import 'levelgen/src/generate_one.dart';

const _dir = 'tool/levelgen';

void main() {
  test('regen', () {
    final config = PackConfig.fromJson(
      jsonDecode(File('$_dir/levels.config.json').readAsStringSync()) as Map<String, dynamic>,
    );
    final names = jsonDecode(File('$_dir/art/names.json').readAsStringSync()) as Map<String, dynamic>;
    for (final path in ['$_dir/out/pack-01.json', 'assets/levels/pack-01.json']) {
      final lines = File(path).readAsStringSync().split('\n');
      for (final i in [0, 1]) {
        final art = config.levels[i].art;
        final n = names[art] as Map<String, dynamic>;
        final line = serializePack([
          runJob(Job(
            index: i,
            spec: config.levels[i],
            defaults: config.defaults,
            artPath: '$_dir/art/$art.png',
            names: LevelName(n['ko'] as String, n['en'] as String),
          )).level,
        ]).split('\n')[1];
        final old = lines[i + 1];
        expect(old.startsWith('  {"id":"$art"'), isTrue, reason: old.substring(0, 30));
        lines[i + 1] = old.endsWith(',') ? '$line,' : line;
      }
      File(path).writeAsStringSync(lines.join('\n'));
    }
  });
}
