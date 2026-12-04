// 꽃 스킨 목록 (2026-11-04). 스킨은 게임 보드에서 "개화한 칸"의 꽃 모양만 바꾼다 — 색은 그림 색 그대로라
// 퍼즐에는 영향이 없다. 모양(경로)은 lib/ui/skin_art.dart 가 스킨 id 로 그린다.
//
// 기본 스킨 말고는 뽑기로 퍼즐 조각을 모아 해금한다. 조각을 모두 모으면 해금.
// 스킨을 늘리려면 여기에 한 줄 + skin_art.dart 에 카드용 모양 하나 + 보드용 시트(design/skins/README.md)를 더한다.

class SkinDef {
  const SkinDef({
    required this.id,
    required this.ko,
    required this.en,
    required this.color,
    this.pieces = 4,
    this.isDefault = false,
  });
  final String id;
  final String ko;
  final String en;

  /// 카드·캡슐에 쓰는 대표색 (0xRRGGBB)
  final int color;

  /// 퍼즐 조각 수 (2×2 = 4)
  final int pieces;

  /// 처음부터 가진 스킨 (뽑기에 나오지 않는다)
  final bool isDefault;

  String name(String lang) => lang == 'ko' ? ko : en;
}

/// 2026-11-29: 예전 일곱 스킨(기본·데이지·튤립·벚꽃·해바라기·네잎클로버·장미)을 옆에서 본 꽃 세 종으로 바꿨다. 같은 날 동백을 더해 네 종.
/// 그림은 design/skins/ → tool/sprite_import/to_anim.py → assets/anim/.
/// 예전 스킨을 장착했거나 조각을 모은 저장은 읽을 때 버려지고 기본 스킨(튤립)으로 그린다
const defaultSkinId = 'tulip';

const List<SkinDef> skins = [
  SkinDef(
    id: 'tulip',
    ko: '튤립',
    en: 'Tulip',
    color: 0xE5484D,
    isDefault: true,
  ),
  SkinDef(id: 'lily', ko: '은방울꽃', en: 'Lily of the Valley', color: 0x46A758),
  SkinDef(id: 'forgetmenot', ko: '물망초', en: 'Forget-me-not', color: 0x3E63DD),
  SkinDef(id: 'camellia', ko: '동백', en: 'Camellia', color: 0xD6409F), // 2026-11-29
];

SkinDef? skinById(String id) {
  for (final s in skins) {
    if (s.id == id) return s;
  }
  return null;
}

/// 뽑기에 나올 수 있는 스킨 (기본 스킨 제외)
Iterable<SkinDef> get gachaSkins => skins.where((s) => !s.isDefault);
