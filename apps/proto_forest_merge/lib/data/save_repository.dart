import 'dart:convert';

import 'package:core_storage/core_storage.dart';

import '../domain/forest_game.dart';

/// 한 판을 통째로 JSON 문자열 하나로 저장한다.
class SaveRepository {
  SaveRepository(this._store);

  static const String key = 'proto_forest_merge.save';

  final KeyValueStore _store;

  Future<ForestGame?> load() async {
    try {
      final raw = await _store.getString(key);
      if (raw == null) return null;
      return ForestGame.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      return null;
    }
  }

  Future<void> save(ForestGame game) async {
    try {
      await _store.setString(key, jsonEncode(game.toJson()));
    } on Object {
      // 프로토타입: 저장 실패는 무시한다.
    }
  }

  Future<void> clear() => _store.remove(key);
}
