import 'dart:convert';

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  ItemDef(id: 'undo', icon: Icons.undo, price: 100, pack: 3, startCount: 3),
  ItemDef(id: 'pot', icon: Icons.add, price: 200, pack: 2, startCount: 2),
];

void main() {
  test('처음이면 아이템 기본 개수, 스테이지 1, 하트 가득', () async {
    final s = MetaStore(MemoryStore(), key: 'k', itemDefs: _items);
    final d = await s.load(lang: 'en');
    expect(d.stage, 1);
    expect(d.itemCount('undo'), 3);
    expect(d.itemCount('pot'), 2);
    expect(d.lives.count, maxLives);
    expect(d.settings.lang, 'en');
  });

  test('저장 → 다시 불러오기, 깨진 값은 기본값', () async {
    final kv = MemoryStore();
    final s = MetaStore(kv, key: 'k', itemDefs: _items);
    await s.load();
    s.data
      ..gold = 77
      ..extra['best'] = 9;
    await s.recordClear(1, gold: 20);
    final again = MetaStore(kv, key: 'k', itemDefs: _items);
    final d = await again.load();
    expect(d.stage, 2);
    expect(d.gold, 97);
    expect(d.extra['best'], 9);

    kv.map['k'] = jsonEncode({'stage': -3, 'gold': 'x', 'items': {'undo': -1}});
    final broken = await MetaStore(kv, key: 'k', itemDefs: _items).load();
    expect(broken.stage, 1);
    expect(broken.gold, 0);
    expect(broken.itemCount('undo'), 3);
  });

  test('지난 스테이지를 다시 깨도 골드·진행은 그대로', () async {
    final s = MetaStore(MemoryStore(), key: 'k');
    await s.load();
    expect(await s.recordClear(1, gold: 10), 10);
    expect(await s.recordClear(1, gold: 10), 0);
    expect(s.data.stage, 2);
  });

  test('아이템 사기·쓰기, 같은 주문은 한 번만 지급', () async {
    final s = MetaStore(MemoryStore(), key: 'k', itemDefs: _items);
    await s.load();
    expect(await s.buyItem(_items[0]), isFalse);
    s.data.gold = 250;
    expect(await s.buyItem(_items[0]), isTrue);
    expect(s.data.itemCount('undo'), 6);
    expect(s.data.gold, 150);
    expect(await s.useItem('undo'), isTrue);
    expect(s.data.itemCount('undo'), 5);
    expect(await s.grantPurchasedGold('o1', 500), 500);
    expect(await s.grantPurchasedGold('o1', 500), 0);
    expect(s.data.gold, 650);
  });

  test('문구: 앱 문구가 패키지 문구를 덮고, {app} 은 앱 이름', () {
    const st = Strings('ko', appName: 'Bloom X', ko: {'home': '처음으로'});
    expect(st.t('home'), '처음으로');
    expect(st.t('shop'), '상점');
    expect(st.t('privacyText'), startsWith('Bloom X'));
    expect(st.t('stage', {'n': 3}), '스테이지 3');
  });

  test('패키지 문구는 한국어·영어 키가 같다', () {
    expect(metaKo.keys.toSet(), metaEn.keys.toSet());
  });
}
