// 스킨(테마) 정의 (bloom_wave economy/skins.dart 에서 옮겨 옴, 2026-12-12).
// 어떤 스킨이 있는지와 그림은 앱이 [GameInfo.skins] · [GameInfo.skinArt] 로 넘긴다. 스킨이 없는 앱은 뽑기·스킨 화면이 나오지 않는다.
// 기본 스킨 말고는 뽑기로 퍼즐 조각을 모아 해금한다. 조각을 모두 모으면 해금.
import 'dart:ui';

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

/// 스킨 카드 그림: [rect] 안에 스킨 [skin] 을 대표하는 그림을 그린다 (조각 가림은 패키지가 한다)
typedef SkinArt = void Function(Canvas canvas, Rect rect, SkinDef skin);

/// 뽑기에 나올 수 있는 스킨 (기본 스킨 제외)
Iterable<SkinDef> gachaSkins(List<SkinDef> skins) =>
    skins.where((s) => !s.isDefault);
