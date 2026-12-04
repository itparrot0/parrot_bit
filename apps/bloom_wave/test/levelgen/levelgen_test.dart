// 레벨 생성기(tool/levelgen) 테스트. flutter test test/levelgen
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/generator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/levelgen/src/art_gen.dart';
import '../../tool/levelgen/src/art_source.dart';
import '../../tool/levelgen/src/build.dart';
import '../../tool/levelgen/src/config.dart';
import '../../tool/levelgen/src/generate_one.dart';
import '../../tool/levelgen/src/js_json.dart';
import '../../tool/levelgen/src/png.dart';
import '../../tool/levelgen/src/verify.dart';

const _dir = 'tool/levelgen';

void main() {
  final config = PackConfig.fromJson(
    jsonDecode(File('$_dir/levels.config.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final names =
      jsonDecode(File('$_dir/art/names.json').readAsStringSync())
          as Map<String, dynamic>;
  Job job(int i, {bool realNames = false}) {
    final art = config.levels[i].art;
    final n = names[art] as Map<String, dynamic>;
    return Job(
      index: i,
      spec: config.levels[i],
      defaults: config.defaults,
      artPath: '$_dir/art/$art.png',
      names: realNames
          ? LevelName(n['ko'] as String, n['en'] as String)
          : const LevelName('x', 'x'),
    );
  }

  final packText = File('$_dir/out/pack-01.json').readAsStringSync();

  test('PNG 왕복: 텍스트 아트 → PNG → 같은 칸 배열', () {
    const art = PixelArt(
      't',
      ['r=#E5484D', 'g=#46A758'],
      ['r.g', 'rrg', '.g.'],
    );
    final (art: back, :warnings) = decodePng(encodeArt(art), 't');
    expect(back.rows, ['a.b', 'aab', '.b.']);
    expect(back.palette, ['a=#E5484D', 'b=#46A758']);
    expect(warnings, isEmpty); // 두 색 모두 3칸 → 경고 없음
    final small = decodePng(
      encodeArt(PixelArt('t', art.palette, ['r.g', 'rgg', '.g.'])),
      't',
    ).warnings;
    expect(small.any((w) => w.contains('칸뿐')), isTrue); // r 2칸 → 경고
  });

  test('색이 maxColors 보다 많으면 가장 가까운 색끼리 병합', () {
    const art = PixelArt(
      'm',
      ['a=#FF0000', 'b=#FE0101', 'c=#0000FF'],
      ['aaab', 'cccc'],
    );
    final (art: back, :warnings) = decodePng(encodeArt(art), 'm', 2);
    expect(back.palette.length, 2);
    expect(back.rows, ['aaaa', 'bbbb']);
    expect(warnings.any((w) => w.contains('병합')), isTrue);
  });

  test('JS 와 같은 숫자 표기 (정수 값 double 은 소수점 없이)', () {
    expect(jsNum(1.0), '1');
    expect(jsNum(0.0), '0');
    expect(jsNum(1.43), '1.43');
    expect(jsNum(7), '7');
    expect(
      jsStringify({
        'a': 1.0,
        'b': [0.5, 2.0],
        'c': '이슬',
      }),
      '{"a":1,"b":[0.5,2],"c":"이슬"}',
    );
  });

  test('같은 설정·시드면 결과가 바이트 단위로 같다 (결정성)', () {
    for (final i in [0, 3, 6]) {
      final a = serializePack([runJob(job(i)).level]);
      final b = serializePack([runJob(job(i)).level]);
      expect(a, b);
    }
  });

  test('튜토리얼 1~5: 커밋된 팩의 줄과 바이트 단위로 같다 (TS 생성기와 같은 결과)', () {
    final lines = const LineSplitter().convert(packText);
    for (var i = 0; i < 5; i++) {
      final line = serializePack([
        runJob(job(i, realNames: true)).level,
      ]).split('\n')[1];
      final want = lines[i + 1];
      expect(
        line,
        want.endsWith(',') ? want.substring(0, want.length - 1) : want,
      );
    }
  });

  test('생성 레벨은 verify 를 통과한다', () {
    for (final i in [1, 4, 8]) {
      expect(checkLevel(runJob(job(i)).level), isEmpty);
    }
  });

  test('verify 는 총량 불일치·시작점 없는 덩어리를 잡는다', () {
    final lv = runJob(job(0)).level;
    expect(
      checkLevel(
        lv.copyWith(lanes: [lv.lanes[0].sublist(1), ...lv.lanes.sublist(1)]),
      ).any((e) => e.contains('drop total')),
      isTrue,
    );
    expect(
      checkLevel(lv.copyWith(starts: [])).any((e) => e.contains('no start')),
      isTrue,
    );
  });

  test('verify 는 대기열이 3줄 미만이면 잡는다', () {
    final lv = runJob(job(0)).level;
    expect(
      checkLevel(
        lv.copyWith(lanes: [lv.lanes.expand((l) => l).toList()]),
      ).any((e) => e.contains('lanes')),
      isTrue,
    );
  });

  test('arrange: 튜토리얼은 설정 순서, 역할 레벨은 제자리, 나머지는 score 오름차순', () {
    // 예전 120 스테이지 배치처럼: 튜토리얼 1 + 입문 25 (마지막은 보스)
    LevelSpec as(LevelSpec s, String band, [String? role]) =>
        LevelSpec.fromJson({...s.toJson(), 'band': band, 'role': ?role});
    final cfg = PackConfig(
      pack: 't',
      defaults: config.defaults,
      levels: [
        config.levels[0],
        for (var i = 0; i < 25; i++)
          as(config.levels[5 + i], 'intro', i == 24 ? 'boss' : null),
      ],
    );
    final base = runJob(job(0)).report;
    JobResult fake(int index, int score) => JobResult(
      index: index,
      level: base.level,
      report: GenReport(
        level: base.level,
        colors: 1,
        cells: 1,
        drops: 1,
        displacementsApplied: 0,
        peakSlots: 0,
        avgSlots: 0,
        randomWinRate: 1,
        solverNodes: 0,
        score: score,
        difficulty: Difficulty.normal,
      ),
      seed: 1,
      tried: const [],
      warnings: const [],
    );
    // 점수: index 가 클수록 낮게, 단 1·2 는 가장 낮은 같은 점수 (index 로 순서 고정)
    final results = [
      for (var i = cfg.levels.length - 1; i >= 0; i--)
        fake(i, i == 1 || i == 2 ? 50 : 100 - i),
    ];
    final out = arrange(cfg, results).map((r) => r.index).toList();
    expect(out.first, 0);
    expect(out.last, 25); // 입문 보스는 마지막 그대로
    final regular = out.sublist(1, 25);
    expect(regular.sublist(0, 3), [1, 2, 24]); // 같은 점수는 index 순, 그다음 낮은 점수

    // 1000 스테이지 팩의 stage 구간은 점수와 상관없이 설정 순서 그대로 (등급 배치가 설정에 있다)
    final stageCfg = PackConfig(
      pack: 't',
      defaults: config.defaults,
      levels: [
        for (var i = 0; i < 26; i++)
          as(config.levels[i], i == 0 ? 'tutorial' : 'stage'),
      ],
    );
    expect(arrange(stageCfg, results).map((r) => r.index).toList(), [
      for (var i = 0; i < 26; i++) i,
    ]);
  });

  test(
    '출시 팩: 2000 스테이지, 모두 3줄 이상, 모든 스테이지 웨이브 중 넣기 허용(2026-12-01 튜토리얼 1~2 포함), id 중복 없음',
    () {
      final pack = jsonDecode(packText) as List;
      Map<String, dynamic>? opt(int i) =>
          (pack[i] as Map<String, dynamic>)['options'] as Map<String, dynamic>?;
      expect(pack.length, 2000);
      expect([
        for (var i = 0; i < pack.length; i++)
          if (opt(i)?['realtime'] == false) i,
      ], isEmpty);
      expect(
        pack.every((l) => ((l as Map)['lanes'] as List).length >= 3),
        isTrue,
      );
      expect(pack.map((l) => (l as Map)['id']).toSet().length, 2000);
    },
  );

  test('출시 팩 난이도 배치: 6스테이지부터 2~4스테이지마다 어려움(Hard·Super·Mega), 사이는 노말', () {
    final pack = jsonDecode(packText) as List;
    final diff = [
      for (final l in pack) ((l as Map)['meta'] as Map)['difficulty'] as String,
    ];
    expect(diff.take(5).every((d) => d == 'normal'), isTrue); // 튜토리얼
    final hard = [
      for (var i = 5; i < diff.length; i++)
        if (diff[i] != 'normal') i + 1,
    ];
    expect(hard.first - 5, inInclusiveRange(2, 4));
    for (var k = 1; k < hard.length; k++) {
      // 1000 → 1001, 2000 → 2001 경계는 구간을 따로 만들어 조금 더 벌어질 수 있다
      final boundary =
          (hard[k - 1] <= 1000 && hard[k] > 1000) ||
          (hard[k - 1] <= 2000 && hard[k] > 2000);
      expect(
        hard[k] - hard[k - 1],
        inInclusiveRange(2, boundary ? 8 : 4),
        reason: '${hard[k - 1]} → ${hard[k]}',
      );
    }
    expect(2000 - hard.last, lessThanOrEqualTo(3));
    // 입문(~30)은 Hard 만, 그 뒤로 세 등급이 모두 나온다
    expect(
      hard.where((n) => n <= 30).every((n) => diff[n - 1] == 'hard'),
      isTrue,
    );
    final later = {for (final n in hard.where((n) => n > 30)) diff[n - 1]};
    expect(later, {'hard', 'superHard', 'megaHard'});
    // 설정과 같은 등급이 나왔다
    final cfg =
        jsonDecode(File('$_dir/levels.config.json').readAsStringSync()) as Map;
    final want = [
      for (final l in cfg['levels'] as List)
        ((l as Map)['difficulty'] as String?) ?? 'normal',
    ];
    expect(diff, want);
  });

  test('같은 그림의 n 번째 레벨은 로마 숫자', () {
    expect(
      [
        for (final n in [2, 3, 4, 9, 12, 14]) roman(n),
      ],
      ['II', 'III', 'IV', 'IX', 'XII', 'XIV'],
    );
  });

  test('그림 배정: 한 그림은 3번까지, 같은 그림은 100스테이지 이상 떨어져서', () {
    final pack = jsonDecode(packText) as List;
    final arts = [
      for (final l in pack) (((l as Map)['meta'] as Map)['art'] as String),
    ];
    final uses = <String, int>{}, last = <String, int>{};
    for (var i = 0; i < arts.length; i++) {
      final a = arts[i];
      uses[a] = (uses[a] ?? 0) + 1;
      if (last.containsKey(a)) {
        expect(
          i - last[a]!,
          greaterThanOrEqualTo(100),
          reason: '$a: ${last[a]! + 1} → ${i + 1}',
        );
      }
      last[a] = i;
    }
    expect(uses.values.every((n) => n <= 3), isTrue);
    // 같은 유형(산 풍경끼리, 친구 캐릭터끼리 …)은 8스테이지 안에 겹치지 않는다
    final lastFam = <String, int>{};
    for (var i = 5; i < arts.length; i++) {
      final f = familyOf(arts[i]);
      if (lastFam.containsKey(f)) {
        expect(i - lastFam[f]!, greaterThanOrEqualTo(8), reason: f);
      }
      lastFam[f] = i;
    }
  });

  test('코드로 그린 그림: 이름이 겹치지 않고, 크기 16칸·색 6개 이하, 언제 돌려도 같다', () {
    final gen = generatedArts();
    final all = [...artSources, ...gen];
    expect(all.map((a) => a.name).toSet().length, all.length);
    // 중간 해상도 그림(m_, 2026-11-22)은 같은 소재의 작은 그림과 이름이 같아도 된다 (바나나 ↔ 바나나). 그 안에서는 겹치지 않는다
    final mid = all.where((a) => a.name.startsWith('m_')).toList();
    final rest = all.where((a) => !a.name.startsWith('m_')).toList();
    expect(
      rest.map((a) => a.ko).toSet().length,
      rest.length,
      reason: '한국어 이름 중복',
    );
    expect(
      mid.map((a) => a.ko).toSet().length,
      mid.length,
      reason: '한국어 이름 중복 (m_)',
    );
    expect(mid.length, 84);
    // 입문 해상도 그림(s_, 2026-12-01): 20장, 한 변 11~17칸, 칠한 칸 50~200, 색 6개 이하
    final small = all.where((a) => a.name.startsWith('s_')).toList();
    expect(small.length, 20);
    for (final a in small) {
      final side = [
        a.rows.length,
        ...a.rows.map((r) => r.length),
      ].reduce(math.max);
      expect(side, inInclusiveRange(11, 17), reason: a.name);
      expect(
        a.rows.join().replaceAll('.', '').length,
        inInclusiveRange(50, 200),
        reason: a.name,
      );
      expect(a.palette.length, lessThanOrEqualTo(6), reason: a.name);
    }
    for (final a in mid) {
      expect(
        a.rows.join().replaceAll('.', '').length,
        inInclusiveRange(220, 420),
        reason: a.name,
      );
      expect(a.rows.length, inInclusiveRange(20, 24), reason: a.name);
    }
    expect(gen.length, greaterThanOrEqualTo(370));
    expect(gen.where((a) => a.name.startsWith('c_')).length, 100);
    expect(gen.where((a) => a.name.startsWith('h_')).length, 304);
    expect(gen.where((a) => a.name.startsWith('f_')).length, 102);
    expect(gen.where((a) => a.name.startsWith('t_')).length, 160);
    for (final a in gen) {
      // 보통 그림 16칸, 복잡한 그림(c_) 22칸, 고해상도(h_) 32칸·800칸까지
      final big =
          a.name.startsWith('h_') ||
          a.name.startsWith('f_') ||
          a.name.startsWith('t_');
      final max = big
          ? 32
          : a.name.startsWith('m_')
          ? 24
          : a.name.startsWith('c_')
          ? 22
          : a.name.startsWith('s_')
          ? 17
          : 16;
      if (big) {
        expect(
          a.rows.join().replaceAll('.', '').length,
          inInclusiveRange(200, 800), // 네팔 국기처럼 사각형이 아닌 그림도 있다
          reason: a.name,
        );
      }
      expect(a.rows.length, lessThanOrEqualTo(max), reason: a.name);
      expect(a.rows.every((r) => r.length <= max), isTrue, reason: a.name);
      expect(a.palette.length, inInclusiveRange(2, 6), reason: a.name);
      final keys = a.palette.map((p) => p[0]).toSet();
      expect(
        a.rows.join().split('').where((c) => c != '.').every(keys.contains),
        isTrue,
        reason: a.name,
      );
    }
    final again = generatedArts();
    for (var i = 0; i < gen.length; i++) {
      expect(again[i].rows, gen[i].rows);
    }
    // 풍경화 · 캐릭터 · 일러스트가 모두 있다
    bool has(String p) => gen.any((a) => a.name.startsWith(p));
    for (final p in [
      'g_mountain_',
      'g_city_',
      'g_friend_',
      'g_robot_',
      'g_pal_',
      'g_balloon_',
      'g_tile',
      'g_food_',
    ]) {
      expect(has(p), isTrue, reason: p);
    }
  });

  test(
    '큰 판 + 두 자리 수 물방울 (2026-11-05): 한 변 32칸·전체 800칸 이하, 본편 물방울 평균 10 이상, 탭 수 상한',
    () {
      final pack = jsonDecode(packText) as List;
      final taps = <int>[];
      final amounts = <int>[];
      for (var i = 0; i < pack.length; i++) {
        final l = pack[i] as Map;
        final w = l['width'] as int, h = l['height'] as int;
        expect(w <= 32 && h <= 32, isTrue, reason: '${l['id']} ${w}x$h');
        expect(
          (l['cells'] as List).where((c) => c != -1).length,
          lessThanOrEqualTo(800),
          reason: '${l['id']}',
        );
        if (i < 5) continue; // 튜토리얼은 그대로
        final drops = [
          for (final lane in l['lanes'] as List)
            for (final d in lane as List) (d as Map)['amount'] as int,
        ];
        taps.add(drops.length);
        amounts.addAll(drops);
      }
      expect(
        amounts.reduce((a, b) => a + b) / amounts.length,
        greaterThanOrEqualTo(10),
      );
      expect(
        amounts.where((a) => a >= 10).length / amounts.length,
        greaterThan(0.5),
      );
      taps.sort();
      expect(taps[taps.length ~/ 2], lessThanOrEqualTo(30)); // 탭 수 중앙값
      expect(taps.last, lessThanOrEqualTo(100));
    },
  );

  test(
    '"?" 물방울 스테이지: 100부터 18마다 하나, 노말이면 가장 가까운 어려움 스테이지, 물방울 3%(최소 1) 숨김',
    () {
      final pack = jsonDecode(packText) as List;
      final diff = [
        for (final l in pack)
          ((l as Map)['meta'] as Map)['difficulty'] as String,
      ];
      List<Map> drops(Map l) => [
        for (final lane in l['lanes'] as List)
          for (final d in lane as List) d as Map,
      ];
      final mystery = [
        for (var i = 0; i < pack.length; i++)
          if (drops(pack[i] as Map).any((d) => d['hidden'] == true)) i + 1,
      ];
      // 1~1000 과 1001~2000 을 따로 고른다 (목표 수열은 이어지고, 1000 은 두 구간 모두의 목표)
      final targets = [
        for (var t = 100; t <= 1000; t += 18) (t, 1, 1000),
        for (var t = 1000; t <= 2000; t += 18) (t, 1001, 2000),
      ];
      expect(mystery.length, targets.length);
      for (var k = 0; k < targets.length; k++) {
        final n = mystery[k];
        final (t, lo, hi) = targets[k];
        expect(n, inInclusiveRange(lo, hi));
        expect(diff[n - 1], isNot('normal'), reason: '$n');
        // 목표보다 더 가까운 노말 아닌 스테이지가 비어 있으면 안 된다 (같은 거리면 앞쪽)
        final dist = (n - t).abs();
        for (var m = t - dist; m <= t + dist; m++) {
          if ((m - t).abs() < dist || (m < n && (m - t).abs() == dist)) {
            if (m >= math.max(100, lo) && m <= hi && !mystery.contains(m)) {
              expect(
                diff[m - 1],
                'normal',
                reason: 'target $t → $n, but $m is closer',
              );
            }
          }
        }
        final ds = drops(pack[n - 1] as Map);
        final hidden = ds.where((d) => d['hidden'] == true).length;
        expect(
          hidden,
          math.max(1, (ds.length * 0.03 + 0.5).floor()),
          reason: '$n',
        );
        // 줄 맨 앞(처음부터 탭할 자리)은 숨기지 않는다
        for (final lane in (pack[n - 1] as Map)['lanes'] as List) {
          expect(((lane as List).first as Map)['hidden'], isNull, reason: '$n');
        }
      }
      expect(mystery.first, 100);
      // 숨김은 표시만 바꾸므로 규칙·검증과 무관하다 (verify 가 2000개 모두 통과)
    },
  );

  test('hideDrops 는 같은 레벨 id 에서 언제나 같은 물방울을 숨긴다', () {
    final lanes = [
      [for (var i = 0; i < 20; i++) Drop(i % 3, 5)],
      [for (var i = 0; i < 20; i++) Drop(i % 2, 7)],
      [for (var i = 0; i < 20; i++) Drop(1, 3)],
    ];
    String key(List<List<Drop>> ls) =>
        ls.map((l) => l.map((d) => d.hidden ? 1 : 0).join()).join('|');
    expect(key(hideDrops(lanes, 'x')), key(hideDrops(lanes, 'x')));
    expect(
      hideDrops(lanes, 'x').expand((l) => l).where((d) => d.hidden).length,
      2,
    ); // 60 × 3% ≈ 2
    expect(hideDrops(lanes, 'x').every((l) => !l.first.hidden), isTrue);
  });
}
