import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter_test/flutter_test.dart';

const _skins = [
  SkinDef(id: 'base', ko: '기본', en: 'Base', color: 0x888888, isDefault: true),
  SkinDef(id: 'a', ko: 'A', en: 'A', color: 0xFF0000),
  SkinDef(id: 'b', ko: 'B', en: 'B', color: 0x0000FF),
];

void main() {
  test('처음엔 기본 테마, 뽑기 후보는 기본을 뺀 조각 전부, 확률 합 1', () async {
    final s = MetaStore(MemoryStore(), key: 'k', skins: _skins);
    final d = await s.load();
    expect(d.skinOf(_skins)!.id, 'base');
    expect(gachaPool(_skins, d).length, 8);
    final sum = gachaOdds(_skins, d).fold<double>(0, (a, o) => a + o.chance);
    expect(sum, closeTo(1, 1e-9));
    expect(pullBlock(_skins, d), PullBlock.notEnoughGold);
  });

  test('다 모을 때까지 뽑으면 해금되고, 장착·저장·다시 불러오기', () async {
    final kv = MemoryStore();
    final s = MetaStore(kv, key: 'k', skins: _skins);
    await s.load();
    s.data.gold = 100000;
    final rng = math.Random(1);
    var unlocked = 0;
    while (pullBlock(_skins, s.data) == null) {
      final r = await s.pullSkin(rng);
      if (r.outcome == PullOutcome.unlocked) unlocked++;
      if (r.outcome == PullOutcome.duplicate) {
        expect(r.refund, GachaConfig.refund);
      }
    }
    expect(unlocked, 2);
    expect(pullBlock(_skins, s.data), PullBlock.allUnlocked);
    expect(await s.equipSkin('b'), isTrue);
    expect(await s.equipSkin('nope'), isFalse);
    final again = MetaStore(kv, key: 'k', skins: _skins);
    final d = await again.load();
    expect(d.skinOf(_skins)!.id, 'b');
    expect(d.skinPieces['a'], {0, 1, 2, 3});
  });

  test('잠긴 테마는 장착 못 하고, 장착 값이 잠겨 있으면 기본으로 그린다', () async {
    final s = MetaStore(MemoryStore(), key: 'k', skins: _skins);
    await s.load();
    s.data.skinPieces['a'] = {0, 1};
    expect(await s.equipSkin('a'), isFalse);
    s.data.equippedSkin = 'a';
    expect(s.data.skinOf(_skins)!.id, 'base');
  });

  test('개발 도구: unlock 을 주면 잠긴 테마도 조각을 채워 바로 쓴다', () async {
    final s = MetaStore(MemoryStore(), key: 'k', skins: _skins);
    await s.load();
    expect(await s.equipSkin('a', unlock: true), isTrue);
    expect(s.data.skinOf(_skins)!.id, 'a');
    expect(await s.equipSkin('nope', unlock: true), isFalse);
  });

  test('광고 무료 뽑기: 하루 1번, 기회를 쓰면 골드 없이 뽑는다', () async {
    final s = MetaStore(MemoryStore(), key: 'k', skins: _skins);
    await s.load();
    final now = DateTime(2026, 12, 12, 12);
    expect(await s.grantAdPull(now), isTrue);
    expect(await s.grantAdPull(now), isFalse);
    expect(s.data.freePulls, 1);
    final r = await s.pullSkin(math.Random(2));
    expect(r.cost, 0);
    expect(s.data.freePulls, 0);
    expect(s.data.gold, 0);
  });

  test('schema 1 저장(스킨 없음)도 읽는다', () async {
    final kv = MemoryStore({'k': '{"schema":1,"stage":5,"gold":30}'});
    final d = await MetaStore(kv, key: 'k', skins: _skins).load();
    expect(d.stage, 5);
    expect(d.skinPieces, isEmpty);
    expect(d.skinOf(_skins)!.id, 'base');
  });
}
