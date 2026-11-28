// 광고 보고 무료 뽑기 기회 받기 (2026-11-05, 2026-11-22 기회 방식으로 변경): 하루 1번, 햇빛 광고 충전과 같은 아침 6시 초기화.
// 광고는 기회만 채우고, 뽑기는 [뽑기] 버튼으로 한다 (기회가 있으면 골드 대신 기회를 쓴다)
import 'dart:math' as math;

import 'package:bloom_wave/economy/gacha.dart';
import 'package:bloom_wave/economy/skins.dart';
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'shop_gacha_test.dart' show openGacha;

bool enabled(WidgetTester tester, String key) =>
    tester.widget<PillButton>(byKey(key)).enabled;

void main() {
  test('무료 뽑기: 골드를 내지 않고, 골드가 없어도 뽑으며, 중복이면 10 골드를 돌려받는다', () {
    final d = SaveData(gold: 0);
    expect(pullBlock(d), PullBlock.notEnoughGold);
    expect(pullBlock(d, free: true), isNull);
    final r = pull(d, math.Random(1), free: true);
    expect(r.cost, 0);
    expect(d.gold, 0);
    // 한 스킨만 남기고 그 조각 하나만 빼고 다 가진 상태에서 중복 만들기
    final skin = gachaSkins.first;
    final full = SaveData(
      gold: 0,
      skinPieces: {
        for (final s in gachaSkins)
          s.id: {for (var i = 0; i < s.pieces; i++) i},
      },
    );
    full.skinPieces[skin.id] = {0, 1, 2};
    var dup = false;
    for (var k = 0; k < 40 && !dup; k++) {
      final c = SaveData(
        gold: 0,
        skinPieces: {
          for (final e in full.skinPieces.entries) e.key: {...e.value},
        },
      );
      final rr = pull(c, math.Random(k), free: true);
      if (rr.outcome == PullOutcome.duplicate) {
        dup = true;
        expect(rr.refund, GachaConfig.refund);
        expect(c.gold, GachaConfig.refund);
      }
    }
    expect(dup, isTrue);
  });

  test('저장: 광고는 기회 +1, 하루 1번, 아침 6시에 다시. 기회는 뽑을 때 쓰고 남으면 저장된다', () async {
    final s = SaveStore(MemoryStore());
    final day = DateTime(2026, 11, 5, 12);
    expect(s.data.adPullAvailable(day), isTrue);
    expect(await s.grantAdPull(day), isTrue);
    expect(s.data.freePulls, 1);
    expect(s.data.skinPieces, isEmpty); // 바로 뽑지 않는다
    expect(s.data.adPullAvailable(day), isFalse);
    expect(await s.grantAdPull(DateTime(2026, 11, 6, 5, 59)), isFalse);
    expect(s.data.freePulls, 1);
    expect(s.data.adPullAvailable(DateTime(2026, 11, 6, 6)), isTrue);
    expect(migrate({'schema': 8}).freePulls, 0);
    final back = migrate(s.data.toJson());
    expect(back.adPullDay, '2026-11-05');
    expect(back.freePulls, 1);
    // 기회가 있으면 골드 없이 뽑고 기회가 준다
    s.data.gold = 0;
    final r = await s.pullSkin(math.Random(1));
    expect(r.cost, 0);
    expect(s.data.freePulls, 0);
    expect(s.data.skinPieces.values.single.length, 1);
    // 기회가 없으면 골드가 든다
    expect(() => s.pullSkin(math.Random(2)), throwsStateError);
    s.data.gold = GachaConfig.pullCost;
    expect((await s.pullSkin(math.Random(2))).cost, GachaConfig.pullCost);
    expect(s.data.gold, lessThan(GachaConfig.pullCost));
  });

  testWidgets('뽑기 화면: 광고를 보면 기회만 받고, [뽑기]가 무료 뽑기로 바뀐다. 오늘은 다시 못 받고 6시에 다시', (
    tester,
  ) async {
    await phone(tester);
    final h = Harness(data: SaveData(gold: 30), now: DateTime(2026, 11, 5, 23));
    await openGacha(tester, h);
    expect(find.text('광고 보고 뽑기 기회 받기 · 하루 1번'), findsOneWidget);
    expect(enabled(tester, 'btn-pull-ad'), isTrue);
    // 광고를 끝까지 안 보면 안내만
    h.ads.rewardOk = false;
    await tester.tap(byKey('btn-pull-ad'));
    await advance(tester, 300);
    expect(find.text('광고를 끝까지 봐야 받을 수 있어요'), findsOneWidget);
    expect(h.save.data.freePulls, 0);
    expect(enabled(tester, 'btn-pull-ad'), isTrue);
    // 끝까지 보면 기회 +1 — 뽑기 연출은 없다
    h.ads.rewardOk = true;
    await tester.tap(byKey('btn-pull-ad'));
    await advance(tester, 300);
    expect(h.ads.rewardedShown, 2);
    expect(h.save.data.freePulls, 1);
    expect(h.save.data.skinPieces, isEmpty);
    expect(find.text('무료 뽑기 기회 1번을 받았어요!'), findsOneWidget);
    expect(find.text('무료 뽑기 · 1번 남음'), findsOneWidget);
    expect(enabled(tester, 'btn-pull-ad'), isFalse);
    expect(find.text('뽑기 기회는 아침 6시에 다시'), findsOneWidget);
    // [뽑기]를 누르면 골드 그대로 뽑는다
    await tester.tap(byKey('btn-pull'));
    await tester.pump();
    expect(h.save.data.gold, 30);
    expect(h.save.data.freePulls, 0);
    expect(h.save.data.skinPieces.values.single.length, 1);
    await advance(tester, 3000);
    expect(byKey('overlay-gacha-newPiece'), findsOneWidget);
    await tester.tap(byKey('btn-gacha-ok'));
    await advance(tester, 300);
    expect(find.text('무료 뽑기 · 1번 남음'), findsNothing);
    // 6시 전에는 그대로, 6시가 지나면 다시 (화면을 다시 그리면)
    h.now = DateTime(2026, 11, 6, 5, 59);
    h.services.changed();
    await advance(tester, 100);
    expect(enabled(tester, 'btn-pull-ad'), isFalse);
    h.now = DateTime(2026, 11, 6, 6);
    h.services.changed();
    await advance(tester, 100);
    expect(enabled(tester, 'btn-pull-ad'), isTrue);
  });

  testWidgets('모든 스킨을 해금하면 무료 뽑기 버튼도 없다', (tester) async {
    await phone(tester);
    final h = Harness(
      data: SaveData(
        skinPieces: {
          for (final s in gachaSkins)
            s.id: {for (var i = 0; i < s.pieces; i++) i},
        },
      ),
    );
    await openGacha(tester, h);
    expect(byKey('btn-pull-ad'), findsNothing);
  });
}
