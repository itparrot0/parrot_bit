// 플레이 아이템 (2026-12-12). 아이템 종류는 앱이 정한다 — 여기는 "개수가 있고, 골드로 사는 것"까지만.
//
// - 처음 설치하면 [ItemDef.startCount]개씩 준다.
// - 다 쓰면 게임 화면에서 그 아이템을 눌러 골드 [ItemDef.price]로 [ItemDef.pack]개를 산다 (상점에서도 산다).
import 'package:flutter/widgets.dart';

class ItemDef {
  const ItemDef({
    required this.id,
    required this.icon,
    this.price = 120,
    this.pack = 3,
    this.startCount = 3,
  });

  /// 저장·문구 키 (`item_<id>`, `itemInfo_<id>`)
  final String id;
  final IconData icon;

  /// [pack]개 묶음 가격 (골드)
  final int price;
  final int pack;

  /// 처음 주는 개수
  final int startCount;
}
