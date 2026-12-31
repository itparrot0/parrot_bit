import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';

import 'data/save_repository.dart';
import 'ui/game_screen.dart';

void main() {
  runApp(
    ForestMergeApp(repository: SaveRepository(SharedPrefsKeyValueStore())),
  );
}

/// 빌드할 때 `--dart-define=BUILD_TAG=...`로 넣는 판 번호.
const String buildTag = String.fromEnvironment(
  'BUILD_TAG',
  defaultValue: 'dev',
);

class ForestMergeApp extends StatelessWidget {
  const ForestMergeApp({super.key, required this.repository});

  final SaveRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '숲 머지 (프로토타입)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'NotoSansKR',
        fontFamilyFallback: const ['NotoColorEmoji'],
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5B8C3A),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF243A2A),
      ),
      home: GameScreen(repository: repository),
      // 화면 구석의 작은 판 번호: 새 판을 보고 있는지 알 수 있게.
      builder: (context, child) => Stack(
        children: [
          ?child,
          const Positioned(
            left: 4,
            bottom: 2,
            child: IgnorePointer(
              child: Text(
                '판 $buildTag',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0x99FFFFFF),
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
