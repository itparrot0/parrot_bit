import 'dart:convert';
import 'dart:io';

import 'package:bloom_wave/economy/items.dart';
import 'package:bloom_wave/economy/skins.dart';
import 'package:bloom_wave/ui/cell_sprites.dart';
import 'package:bloom_wave/ui/cell_sprites_gen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 파일이 하나도 없는 번들 (코드 그림으로 대체되는지 확인)
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => throw Exception('없음 $key');
}

void main() {
  test('프레임 고르기: 시작 전 0, 진행 중 경과/프레임 길이, 끝나면 마지막에 머문다', () {
    expect(spriteFrameAt(-5, 8, 32), 0);
    expect(spriteFrameAt(0, 8, 32), 0);
    expect(spriteFrameAt(65, 8, 32), 2);
    expect(spriteFrameAt(1e9, 8, 32), 7);
    expect(spriteFrameAt(100, 1, 32), 0);
    expect(spriteFrameAt(10, 8, 0), 7);
  });

  test('anim.json: 시트 값 → 스킨 개화는 "bloom" 값 → 기본값', () {
    final m = {
      'sprout': {'frameMs': 40},
      'bloom': {'frameMs': 30},
      'bloom_tulip': {'frameMs': 50},
    };
    expect(frameMsFor(m, 'sprout'), 40);
    expect(frameMsFor(m, 'bloom_tulip'), 50);
    expect(frameMsFor(m, 'bloom_daisy'), 30);
    expect(frameMsFor(const {}, 'sprout'), defaultFrameMs);
  });

  test('모든 스킨에 씨앗·발아·개화·만개 시트(tint + under)가 있고, 프레임이 정사각형으로 이어져 있다', () {
    for (final s in skins) {
      for (final base in ['seed', 'sprout', 'bloom', 'full']) {
        for (final name in ['${base}_${s.id}', '${base}_${s.id}_under']) {
          final f = File('assets/anim/$name.png');
          expect(f.existsSync(), isTrue, reason: name);
          final b = f.readAsBytesSync();
          // PNG IHDR: 가로·세로 (빅엔디언)
          final w = ByteData.sublistView(b, 16, 20).getUint32(0);
          final h = ByteData.sublistView(b, 20, 24).getUint32(0);
          expect(w % h, 0, reason: '$name: 가로가 세로의 배수가 아니다');
          expect(w, lessThanOrEqualTo(4096), reason: '$name: 텍스처 가로 4096 초과');
        }
      }
    }
  });

  test('anim.json: 스킨 전용 씨앗·발아는 공용 값으로 물러난다', () {
    final m = {
      'sprout': {'frameMs': 40},
      'sprout_rose': {'frameMs': 60},
    };
    expect(frameMsFor(m, 'sprout_rose'), 60);
    expect(frameMsFor(m, 'sprout_tulip'), 40);
  });

  test('애니메이션 길이가 기본 속도의 틱 예산(기본 틱의 80%) 안에 든다', () {
    final m = {
      'sprout': {'frameMs': defaultFrameMs},
      'bloom': {'frameMs': defaultFrameMs},
    };
    expect(
      sproutFrames * frameMsFor(m, 'sprout'),
      lessThanOrEqualTo(baseTickMs * 0.8),
    );
    expect(
      bloomFrames * frameMsFor(m, 'bloom'),
      lessThanOrEqualTo(baseTickMs * 0.8),
    );
  });

  test('에셋의 발아·개화 시트도 실제 anim.json 값으로 기본 틱의 80% 안에 든다', () {
    final m =
        jsonDecode(File('assets/anim/anim.json').readAsStringSync())
            as Map<String, dynamic>;
    int frames(String name) {
      final b = File('assets/anim/$name.png').readAsBytesSync();
      final w = ByteData.sublistView(b, 16, 20).getUint32(0);
      final h = ByteData.sublistView(b, 20, 24).getUint32(0);
      return w ~/ h;
    }

    for (final s in skins) {
      for (final base in ['sprout', 'bloom']) {
        final name = '${base}_${s.id}';
        expect(
          frames(name) * frameMsFor(m, name),
          lessThanOrEqualTo(baseTickMs * 0.8),
          reason: name,
        );
      }
    }
  });

  testWidgets('파일이 없으면 코드 그림으로 시트를 만든다', (tester) async {
    final sp = CellSprites(bundle: _EmptyBundle());
    expect(sp.ready('tulip'), isFalse);
    await tester.runAsync(() => sp.ensure('tulip'));
    expect(sp.ready('tulip'), isTrue);
    expect(sp.ready('lily'), isFalse);
    expect(sp.sprout!.frames, sproutFrames);
    expect(sp.bloomOf('tulip')!.frames, bloomFrames);
    expect(sp.bloomOf('tulip')!.light, isNotNull);
    expect(sp.bloomOf('tulip')!.under, isNull);
    expect(sp.seed!.frames, 1);
    // 전용 파일이 없으니 공용 시트를 쓴다
    expect(sp.seedOf('tulip'), same(sp.seed));
    expect(sp.sproutOf('tulip'), same(sp.sprout));
  });

  testWidgets('세 스킨의 에셋 PNG 를 읽는다: tint + under, 160px 프레임', (tester) async {
    final sp = CellSprites();
    // 발아 프레임 수: 튤립 1~15번, 나머지 1~10번 (design/skins/README.md)
    const sproutN = {
      'tulip': 15,
      'lily': 10,
      'forgetmenot': 10,
      'camellia': 10,
    };
    for (final s in skins) {
      await tester.runAsync(() => sp.ensure(s.id));
      expect(sp.ready(s.id), isTrue, reason: s.id);
      expect(sp.seedOf(s.id)!.frames, 1);
      expect(sp.sproutOf(s.id)!.frames, sproutN[s.id], reason: s.id);
      expect(sp.bloomOf(s.id)!.frames, 18, reason: s.id);
      expect(sp.fullOf(s.id)!.frames, 6, reason: s.id);
      for (final sh in [
        sp.seedOf(s.id)!,
        sp.sproutOf(s.id)!,
        sp.bloomOf(s.id)!,
        sp.fullOf(s.id)!,
      ]) {
        expect(sh.size, 160);
        expect(sh.under, isNotNull, reason: s.id);
        expect(sh.light, isNull);
      }
    }
  });
}
