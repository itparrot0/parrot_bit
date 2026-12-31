import 'dart:math';

import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proto_forest_merge/data/save_repository.dart';
import 'package:proto_forest_merge/domain/forest_game.dart';
import 'package:proto_forest_merge/ui/game_screen.dart';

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
    expect(find.text('📜 1-1 불씨를 살려줘'), findsOneWidget);

    final before = game.cells.values.whereType<ItemPiece>().length;
    await tester.tap(find.textContaining('탭 '));
    await tester.pump();
    expect(game.cells.values.whereType<ItemPiece>().length, before + 1);
    expect(await repo.load(), isNotNull);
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
    await tester.tap(find.textContaining('🔬Lv1'));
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
