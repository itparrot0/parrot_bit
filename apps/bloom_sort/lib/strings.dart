// Bloom Sort 게임 문구 (패키지 문구에 더한다). 키를 바꾸면 두 언어를 함께 바꾼다.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

const appName = 'Bloom Sort';

const List<ItemDef> sortItems = [
  ItemDef(id: 'undo', icon: Icons.undo_rounded, price: 100, pack: 5, startCount: 5),
  ItemDef(id: 'pot', icon: Icons.add_box_rounded, price: 200, pack: 2, startCount: 2),
];

const Map<String, String> sortKo = {
  'title': 'Bloom Sort',
  'subtitle': '같은 꽃끼리 한 화분에 모아요',
  'status': '완성 {n}/{total}',
  'failTitle': '더 옮길 수 없어요',
  'failSub': '옮길 수 있는 화분이 없어요.\n되돌리기나 화분 추가로 이어 할 수 있어요',
  'item_undo': '되돌리기',
  'item_pot': '화분 추가',
  'itemInfo_undo': '마지막으로 옮긴 꽃을 제자리로 돌려놓아요',
  'itemInfo_pot': '빈 화분을 하나 더 놓아요 (한 판에 1번)',
};

const Map<String, String> sortEn = {
  'title': 'Bloom Sort',
  'subtitle': 'Gather each flower into its own pot',
  'status': 'Done {n}/{total}',
  'failTitle': 'No moves left',
  'failSub': 'There is nowhere to move a flower.\nUndo or Add Pot lets you keep going',
  'item_undo': 'Undo',
  'item_pot': 'Add Pot',
  'itemInfo_undo': 'Takes back your last move',
  'itemInfo_pot': 'Adds one empty pot (once per stage)',
};
