import 'dart:math';

import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proto_forest_merge/data/save_repository.dart';
import 'package:proto_forest_merge/domain/forest_game.dart';
import 'package:proto_forest_merge/ui/game_screen.dart';
import 'package:proto_forest_merge/web/page_bridge.dart';

void main() {
  testWidgets('보드가 뜨고, 생성기를 탭하면 아이템이 하나 늘어난다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1))..labArrived = true;
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    // 주문은 요정 머리 위 작은 말풍선 (그림과 개수만). 누르면 제목을 알려 준다.
    expect(find.text('0/2'), findsOneWidget);
    await tester.tap(find.text('0/2'));
    await tester.pump();
    expect(find.textContaining('1-1 불씨를 살려줘'), findsOneWidget);

    final before = game.cells.values.whereType<ItemPiece>().length;
    await tester.tap(find.textContaining('탭 '));
    await tester.pump();
    expect(game.cells.values.whereType<ItemPiece>().length, before + 1);
    expect(await repo.load(), isNotNull);
    await tester.pump(const Duration(seconds: 5)); // 안내 문구 타이머
  });

  testWidgets('흔들린 탭과 취소된 터치도 빠지지 않는다', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1), intro: true);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: game,
        ),
      ),
    );
    await tester.pump();
    const at = Offset(206, 560);
    // 1) 앱 화면이 터치를 가져가 취소돼도 지도 인트로는 넘어간다.
    var touch = await tester.startGesture(at);
    await touch.cancel();
    await tester.pump();
    expect(find.text(mapIntroScene[1].text), findsOneWidget);
    // 2) 손가락이 20px 흔들려도 넘어간다.
    touch = await tester.startGesture(at);
    await touch.moveBy(const Offset(20, 10));
    await touch.up();
    await tester.pump();
    expect(find.text(mapIntroScene[2].text), findsOneWidget);
    // 3) 두 손가락이 함께 닿아도 한 줄만 넘긴다 (마지막 줄에서 숲으로).
    final a = await tester.startGesture(at);
    final b = await tester.startGesture(at + const Offset(60, 40), pointer: 9);
    await a.up();
    await b.up();
    await tester.pump();
    expect(game.labArrived, isTrue);
    expect(game.scene.length, introScene.length);
    // 4) 숲 대사도 취소된 터치로 넘어간다.
    touch = await tester.startGesture(const Offset(206, 600));
    await touch.cancel();
    await tester.pump();
    expect(game.scene.length, introScene.length - 1);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('보드에서 손가락이 조금 흔들린 탭도 생성기 탭으로 받는다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1))..labArrived = true;
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: game,
        ),
      ),
    );
    await tester.pump();
    final before = game.cells.values.whereType<ItemPiece>().length;
    final gen = tester.getCenter(find.textContaining('탭 '));
    final touch = await tester.startGesture(gen);
    await touch.moveBy(const Offset(12, 14));
    await touch.up();
    await tester.pump();
    expect(game.cells.values.whereType<ItemPiece>().length, before + 1);
    // 앱 화면이 취소한 짧은 탭도 생성기 탭으로.
    final t2 = await tester.startGesture(gen);
    await t2.cancel();
    await tester.pump();
    expect(game.cells.values.whereType<ItemPiece>().length, before + 2);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('아래 버튼은 터치가 취소돼도 눌린다', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1))..labArrived = true;
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: game,
        ),
      ),
    );
    await tester.pump();
    final touch = await tester.startGesture(
      tester.getCenter(find.text('연구소')) - const Offset(0, 30),
    );
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(find.text('🔬 연구소 Lv1'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('융합 메뉴: 잠겨 있으면 안 열리고, 3막을 마치면 레시피가 뜬다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1))..labArrived = true;
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('융합'));
    await tester.pump();
    expect(find.text('융합 실험'), findsNothing);

    game.fusionOn = true;
    await tester.tap(find.text('융합'));
    await tester.pumpAndSettle();
    expect(find.text('융합 실험'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // 안내 문구 타이머
  });

  testWidgets('연구소 칩을 누르면 연구소 정보, 생성기 버튼을 누르면 사기 창이 뜬다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1))
      ..leaves = 20
      ..labArrived = true;
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('연구소'));
    await tester.pumpAndSettle();
    expect(find.text('🔬 연구소 Lv1'), findsOneWidget);
    expect(find.textContaining('숲 변환율 50%'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('생성기'));
    await tester.pumpAndSettle();
    expect(find.text('생성기 사기'), findsOneWidget);
    final gens = game.cells.values.whereType<GeneratorPiece>().length;
    await tester.tap(find.text('사기').first);
    await tester.pump();
    expect(game.cells.values.whereType<GeneratorPiece>().length, gens + 1);
    expect(game.leaves, 20 - generatorPrice[Chain.wood]!);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5)); // 안내 문구 타이머
  });

  testWidgets('새 게임은 월드 지도에서 연구소가 떨어지는 장면으로 시작해 숲으로 들어간다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1), intro: true);
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    expect(find.text('월드 지도'), findsOneWidget);
    for (var i = 0; i < mapIntroScene.length - 1; i++) {
      expect(find.text(mapIntroScene[i].text), findsOneWidget);
      await tester.tap(find.text(mapIntroScene[i].text));
      await tester.pump();
    }
    // 마지막 줄에서 연구소가 떨어진다.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('연구소 Lv1'), findsOneWidget);
    await tester.tap(find.text(mapIntroScene.last.text));
    await tester.pump();
    expect(game.labArrived, isTrue);
    expect(find.text('월드 지도'), findsNothing);
    expect(find.text('지도'), findsOneWidget);

    // 숲에서 지도로 갔다가 다시 숲으로.
    await tester.tap(find.text('지도'));
    await tester.pump();
    expect(find.text('월드 지도'), findsOneWidget);
    await tester.tap(find.text('숲으로 들어가기'));
    await tester.pump();
    expect(find.text('월드 지도'), findsNothing);
    expect((await repo.load())!.labArrived, isTrue);
    await tester.pump(const Duration(seconds: 5)); // 안내 문구 타이머
  });

  testWidgets('인트로는 말풍선이 아닌 곳을 눌러도 넘어가고, 다시 볼 수 있다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1), intro: true);
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    // 지도 가운데 빈 곳 (말풍선 밖)을 누른다.
    const empty = Offset(195, 560);
    for (var i = 0; i < mapIntroScene.length - 1; i++) {
      expect(find.text(mapIntroScene[i].text), findsOneWidget);
      await tester.tapAt(empty);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(mapIntroScene.last.text), findsOneWidget);
    await tester.tapAt(empty);
    await tester.pump();
    expect(game.labArrived, isTrue);

    // 숲의 첫 대사도 보드를 누르면 넘어가고, 그동안 보드는 움직이지 않는다.
    final cells = Map.of(game.cells);
    for (final l in introScene) {
      expect(find.text(l.text), findsOneWidget);
      await tester.tapAt(const Offset(195, 600));
      await tester.pump();
    }
    expect(game.scene, isEmpty);
    expect(game.cells, cells);

    // 지도에서 인트로 다시 보기.
    await tester.tap(find.text('지도'));
    await tester.pump();
    await tester.tap(find.text('인트로 다시 보기'));
    await tester.pump();
    expect(find.text(mapIntroScene.first.text), findsOneWidget);
    for (var i = 0; i < mapIntroScene.length; i++) {
      await tester.tapAt(empty);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
    }
    expect(find.text('월드 지도'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('인트로는 누르지 않아도 저절로 넘어가고, 건너뛰기로 바로 끝난다', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // 1) 아무것도 누르지 않아도 지도 인트로가 끝나고 숲으로 간다.
    final game = ForestGame(random: Random(1), intro: true);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: game,
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < mapIntroScene.length + 1; i++) {
      await tester.pump(const Duration(seconds: 6));
    }
    expect(game.labArrived, isTrue);
    expect(find.text('월드 지도'), findsNothing);
    // 숲의 첫 대사도 저절로 넘어간다.
    for (var i = 0; i < (introScene.length + 1) * 7; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(game.scene, isEmpty);

    // 2) 연구소가 떨어지는 도중에 눌러도 바로 숲으로 간다.
    final g2 = ForestGame(random: Random(2), intro: true);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: g2,
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < mapIntroScene.length - 1; i++) {
      await tester.tapAt(const Offset(206, 600));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 100)); // 떨어지는 중
    await tester.tapAt(const Offset(206, 600));
    await tester.pump();
    expect(g2.labArrived, isTrue);

    // 3) 건너뛰기 (게임 밖 HTML 버튼이 부르는 조작): 지도 인트로와 숲 대사를 한 번에 끝낸다.
    final g3 = ForestGame(random: Random(3), intro: true);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: g3,
        ),
      ),
    );
    await tester.pump();
    IntroControls.current!.skip();
    await tester.pump();
    expect(g3.labArrived, isTrue);
    expect(g3.scene, isEmpty); // 지도에서 건너뛰면 숲 첫 대사까지 건너뛴다
    g3.scene.addAll(introScene);
    IntroControls.current!.next();
    await tester.pump();
    expect(g3.scene.length, introScene.length - 1);
    IntroControls.current!.skip();
    await tester.pump();
    expect(g3.scene, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('정령은 얼굴이 있고, 붙은 정령 사이에 균사 실이 그려진다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final json = (ForestGame(random: Random(1))..labArrived = true).toJson();
    (json['cells']! as List)
      ..add([1, 4, 'i:wood:3'])
      ..add([2, 4, 'i:flower:3']);
    final game = ForestGame.fromJson(json, random: Random(1))!;
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          repository: SaveRepository(InMemoryKeyValueStore()),
          initial: game,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(game.linkedSpirits((col: 1, row: 4)), 1);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });
}
