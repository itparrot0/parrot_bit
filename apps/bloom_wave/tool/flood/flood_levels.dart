// 새 규칙 본 게임 팩 (2026-12-03): 튜토리얼(새로 그림) + 기존 팩 그림 모양 → assets/levels/flood-01.json
// 모든 그림은 색마다 밝기 그라데이션으로 나눠 색 수를 늘린다 (flood_gradient.dart).
//   dart run tool/flood/flood_levels.dart [A* 노드 한도=150000]
// 칸마다 그림 색 = 씨앗 색. 판마다 최소 물주기(A*, 한도를 넘으면 욕심내기 횟수)와 물 한도를 정한다.
// 한도 = 최소 + 여유. 여유는 무작위 플레이어가 목표 비율(targetRate) 이상 깰 때까지 늘린다.
// 난이도 표시는 그 한도에서 무작위 플레이어가 깨는 비율로 정한다.
// 파일 형식은 Level JSON 과 같고 lanes 는 비어 있다. 'water': {opt, limit} 가 더 붙는다.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'flood_gradient.dart';
import 'flood_measure.dart';

/// 튜토리얼 판: (id, 한국어, 영어, 팔레트, 그림)
const tutorials = [
  (
    'tut_flower',
    '꽃 한 송이',
    'A Flower',
    ['r=#E5484D', 'y=#F5B301'],
    [
      '..rrr..',
      '.rrrrr.',
      'rrryrrr',
      'rryyyrr',
      'rrryrrr',
      '.rrrrr.',
      '..rrr..',
    ],
  ),
  (
    'tut_target',
    '무지개 과녁',
    'Rainbow Target',
    ['y=#F5B301', 'r=#E5484D', 'b=#3E9BDB', 'g=#46A758'],
    [
      '..ggggg..',
      '.gbbbbbg.',
      'gbrrrrrbg',
      'gbryyyrbg',
      'gbryyyrbg',
      'gbryyyrbg',
      'gbrrrrrbg',
      '.gbbbbbg.',
      '..ggggg..',
    ],
  ),
  (
    'tut_checker',
    '체크무늬 손수건',
    'Checkered Hanky',
    ['w=#F2EEE6', 'b=#3E9BDB'],
    [
      'wbwbwbw',
      'bwbwbwb',
      'wbwbwbw',
      'bwbwbwb',
      'wbwbwbw',
      'bwbwbwb',
      'wbwbwbw',
    ],
  ),
  (
    'tut_ladybug',
    '무당벌레',
    'Ladybug',
    ['k=#2D2A26', 'r=#E5484D', 'w=#F2EEE6'],
    [
      '...kkk...',
      '..kwkwk..',
      '..kkkkk..',
      '.rrrkrrr.',
      'rrkrkrkrr',
      'rrrrkrrrr',
      'rkrrkrrkr',
      'rrrrkrrrr',
      '.rkrkrkr.',
      '..rrkrr..',
    ],
  ),
];

/// 튜토리얼 판의 물 여유
const tutorialSlack = [1, 1, 1, 0];

/// 튜토리얼 판의 그라데이션 후 목표 색 수
/// (체크무늬는 대각선 규칙만 보여 주려고 두 색 그대로)
const tutorialColors = [3, 5, 2, 5];

/// 기존 그림 판의 목표 무작위 클리어율: 한도는 이 비율 이상 깨지는 가장 적은 횟수.
/// 앞 판은 넉넉히, 그 뒤로는 보통 판 사이사이에 어려운 판(5판마다)과 아주 어려운 판(10판마다)
double targetRate(int n) => n < 10
    ? 0.6
    : n < 40
    ? 0.4
    : n % 10 == 9
    ? 0.06
    : n % 5 == 4
    ? 0.15
    : 0.3;

/// 최소 여유: 한도는 최소 + 이 값부터 시작해 목표 클리어율을 넘을 때까지 늘린다
int slackFor(int n) => n < 10 ? 2 : (n < 40 ? 1 : 0);

/// 기존 그림 판의 그라데이션 후 목표 색 수: 원래보다 적어도 하나 많게, 판이 갈수록 최대 10색
int colorsFor(int n, int orig) => math.max(orig + 1, math.min(10, 4 + n ~/ 8));

/// 판마다 빛 방향 (id 로 고정)
Light lightFor(String id) =>
    Light.values[id.codeUnits.fold(0, (a, c) => (a * 31 + c) & 0xFFFF) %
        Light.values.length];

String difficultyOf(double rate) => rate < 0.03
    ? 'megaHard'
    : rate < 0.10
    ? 'superHard'
    : rate < 0.25
    ? 'hard'
    : 'normal';

void main(List<String> args) {
  final limitNodes = args.isNotEmpty ? int.parse(args[0]) : 150000;
  final rng = math.Random(20261203);
  final out = <Map<String, Object?>>[];
  var gaveUp = 0;
  final sw = Stopwatch()..start();

  Map<String, Object?> level(
    String id,
    String ko,
    String en,
    int w,
    int h,
    List<String> palette,
    List<int> cells,
    int slack,
    double target,
  ) {
    final b = Board(id, w, h, cells, palette.length)..build();
    final exact = optimal(b, limitNodes);
    // A* 가 한도 안에 못 찾으면 욕심내기 풀이 (최소보다 길 수 있다)
    final path = exact ?? <int>[];
    if (exact == null) greedy(b, path);
    final opt = path.length;
    if (exact == null) gaveUp++;
    var limit = opt + slack;
    var rate = randomClear(b, rng, 100, limit, null);
    // 무작위로 눌러도 목표 비율쯤은 깨지도록 물을 늘린다 (최소의 1.5배까지)
    while (rate < target && limit < opt * 1.5) {
      limit++;
      rate = randomClear(b, rng, 100, limit, null);
    }
    return {
      'id': id,
      'width': w,
      'height': h,
      'palette': palette,
      'cells': cells,
      'starts': [for (final r in b.starts) b.region.indexOf(r)],
      'lanes': <Object>[],
      'slotCount': 0,
      'meta': {
        'score': opt,
        'difficulty': difficultyOf(rate),
        'peakSlots': 0,
        'avgSlots': 0,
        'randomWinRate': (rate * 100).round() / 100,
        'solverNodes': exact == null ? -1 : 0,
        'art': id,
        'name': {'ko': ko, 'en': en},
      },
      'water': {
        'opt': opt,
        'limit': limit,
        'exact': exact != null,
        'path': path,
      },
    };
  }

  for (final (k, (id, ko, en, pal, rows)) in tutorials.indexed) {
    final w = rows.map((r) => r.length).reduce(math.max);
    final keys = [for (final p in pal) p.split('=').first];
    final cells = [
      for (final r in rows)
        for (var x = 0; x < w; x++)
          x < r.length && r[x] != '.' ? keys.indexOf(r[x]) : -1,
    ];
    final g = gradient(
      w,
      rows.length,
      cells,
      [for (final p in pal) p.split('=').last],
      tutorialColors[k],
      // 꽃·과녁은 가운데에서 바깥으로, 나머지는 위에서 아래로
      k < 2 ? Light.radial : Light.top,
    );
    out.add(
      level(
        id,
        ko,
        en,
        w,
        rows.length,
        g.palette,
        g.cells,
        tutorialSlack[k],
        0.5,
      ),
    );
  }

  final pack =
      jsonDecode(File('assets/levels/pack-01.json').readAsStringSync()) as List;
  var n = 0;
  for (final j in pack.cast<Map<String, dynamic>>()) {
    final cells = (j['cells'] as List).cast<int>();
    final palette = (j['palette'] as List).cast<String>();
    final used = cells.where((c) => c >= 0).toSet();
    if (used.length < 2) continue; // 한 색 그림은 물 줄 일이 없다
    final name = (j['meta'] as Map?)?['name'] as Map?;
    final id = j['id'] as String;
    final g = gradient(
      j['width'] as int,
      j['height'] as int,
      cells,
      palette,
      colorsFor(n, used.length),
      lightFor(id),
    );
    final l = level(
      id,
      (name?['ko'] as String?) ?? id,
      (name?['en'] as String?) ?? id,
      j['width'] as int,
      j['height'] as int,
      g.palette,
      g.cells,
      slackFor(n),
      targetRate(n),
    );
    if ((l['water'] as Map)['opt'] == 0) continue;
    out.add(l);
    n++;
    if (n % 100 == 0) {
      stdout.writeln(
        '$n levels  (${sw.elapsed.inSeconds}s, A* gave up $gaveUp)',
      );
    }
  }
  File('assets/levels/flood-01.json').writeAsStringSync(jsonEncode(out));
  final diffs = <String, int>{};
  for (final l in out) {
    final d = (l['meta'] as Map)['difficulty'] as String;
    diffs[d] = (diffs[d] ?? 0) + 1;
  }
  stdout.writeln(
    'wrote ${out.length} levels, A* gave up $gaveUp, difficulty $diffs, ${sw.elapsed.inSeconds}s',
  );
  for (final l in out.take(12)) {
    stdout.writeln(
      '${l['id']} ${l['width']}x${l['height']} water ${l['water']} '
      '${(l['meta'] as Map)['difficulty']} ${(l['meta'] as Map)['randomWinRate']}',
    );
  }
}
