// Bloom Triple 게임 문구 (패키지 문구에 더한다). 키를 바꾸면 두 언어를 함께 바꾼다.
import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

const appName = 'Bloom Triple';

const List<ItemDef> tripleItems = [
  ItemDef(id: 'undo', icon: Icons.undo_rounded, price: 100),
  ItemDef(id: 'out', icon: Icons.unarchive_rounded, price: 150),
  ItemDef(id: 'shuffle', icon: Icons.shuffle_rounded, price: 120),
];

const Map<String, String> tripleKo = {
  'title': 'Bloom Triple',
  'subtitle': '같은 꽃 세 송이를 모아 꽃다발로',
  'status': '꽃다발 {n}/{total}',
  'failTitle': '바구니가 가득 찼어요',
  'failSub': '바구니 7칸이 모두 찼어요.\n되돌리기나 꺼내기로 이어 할 수 있어요',
  'item_undo': '되돌리기',
  'item_out': '꺼내기',
  'item_shuffle': '섞기',
  'itemInfo_undo': '마지막으로 집은 꽃을 화단으로 돌려놓아요',
  'itemInfo_out': '바구니 앞의 꽃 3송이를 위 줄로 꺼내 둬요.\n꺼낸 꽃은 언제든 다시 집을 수 있어요',
  'itemInfo_shuffle': '화단에 남은 꽃들의 자리를 섞어요',
};

const Map<String, String> tripleEn = {
  'title': 'Bloom Triple',
  'subtitle': 'Gather three of a kind into a bouquet',
  'status': 'Bouquets {n}/{total}',
  'failTitle': 'The basket is full',
  'failSub': 'All 7 basket slots are full.\nUndo or Take Out lets you keep going',
  'item_undo': 'Undo',
  'item_out': 'Take Out',
  'item_shuffle': 'Shuffle',
  'itemInfo_undo': 'Puts the last flower you picked back in the bed',
  'itemInfo_out':
      'Moves the first 3 flowers in the basket up to a holding row.\nYou can pick them again any time',
  'itemInfo_shuffle': 'Shuffles the flowers left in the bed',
};
