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

    final game = ForestGame(random: Random(1));
    final repo = SaveRepository(InMemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(repository: repo, initial: game),
      ),
    );
    await tester.pump();
    expect(find.text('📜 1-1 불씨를 살려줘'), findsOneWidget);

    final before = game.cells.values.whereType<ItemPiece>().length;
    await tester.tap(find.textContaining('탭 ×'));
    await tester.pump();
    expect(game.cells.values.whereType<ItemPiece>().length, before + 1);
    expect(await repo.load(), isNotNull);
  });

  testWidgets('융합 메뉴: 잠겨 있으면 안 열리고, 3막을 마치면 레시피가 뜬다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final game = ForestGame(random: Random(1));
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
}
