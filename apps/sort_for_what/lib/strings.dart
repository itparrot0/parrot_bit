// Sort for What? 게임 문구 (테마와 상관없이 '그릇'·'것'으로 쓴다) (패키지 문구에 더한다). 키를 바꾸면 두 언어를 함께 바꾼다.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

const appName = 'Sort for What?';

const List<ItemDef> sortItems = [
  ItemDef(id: 'undo', icon: Icons.undo_rounded, price: 100, pack: 5, startCount: 5),
  ItemDef(id: 'pot', icon: Icons.add_box_rounded, price: 200, pack: 2, startCount: 2),
];

const Map<String, String> sortKo = {
  'title': 'Sort for What?',
  'subtitle': '같은 것끼리 한 그릇에 모아요',
  'status': '완성 {n}/{total}',
  'failTitle': '더 옮길 수 없어요',
  'failSub': '옮길 수 있는 곳이 없어요.\n다시 해 볼까요?',
  'stuck': '막혔어요! 이대로는 풀 수 없어요\n되돌리기나 그릇 추가를 써 보세요',
  'giveUp': '포기',
  'guidePick': '이 그릇을 눌러 고르세요',
  'guideDrop': '여기로 옮겨요',
  'hardStage': '어려운 판',
  'item_undo': '되돌리기',
  'item_pot': '그릇 추가',
  'itemInfo_undo': '마지막으로 옮긴 것을 제자리로 돌려놓아요',
  'itemInfo_pot': '빈 그릇을 하나 더 놓아요 (한 판에 1번)',
};

const Map<String, String> sortEn = {
  'title': 'Sort for What?',
  'subtitle': 'Gather each kind into its own jar',
  'status': 'Done {n}/{total}',
  'failTitle': 'No moves left',
  'failSub': 'There is nowhere left to move.\nTry again?',
  'stuck': 'Stuck! This can no longer be solved\nTry Undo or Add Jar',
  'giveUp': 'Give up',
  'guidePick': 'Tap this jar to pick it',
  'guideDrop': 'Move it here',
  'hardStage': 'Hard stage',
  'item_undo': 'Undo',
  'item_pot': 'Add Jar',
  'itemInfo_undo': 'Takes back your last move',
  'itemInfo_pot': 'Adds one empty jar (once per stage)',
};
