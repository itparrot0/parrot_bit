import 'dart:ui' show PlatformDispatcher;

import 'package:core_storage/core_storage.dart';
import 'package:flutter/material.dart';

import 'data/save_repository.dart';
import 'web/page_bridge.dart';
import 'ui/game_screen.dart';

void main() {
  // 오류가 나면 게임 밖 HTML 층에 짧게 띄운다 (캡처만 보내도 원인을 알 수 있게).
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    showPageError(details.exceptionAsString());
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    showPageError('$error');
    return false;
  };
  runApp(
    ForestMergeApp(repository: SaveRepository(SharedPrefsKeyValueStore())),
  );
}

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
    );
  }
}
