/// 숲 테마의 고정 데이터: 체인, 생성기, 주문, 해금 비용, 시작 배치.
///
/// 숫자는 기획 문서(머지 게임 기획 + 레벨 디자인 초안)의 임시값이다.
/// 플레이해 보고 여기서만 고친다.
library;

import 'story.dart';

export 'story.dart';

/// 머지 체인 (생성기 하나당 체인 하나).
enum Chain { wood, flower, stone }

/// 체인 단계 수 (기획 [결정 필요] 4번 — 초안 7단계).
const int maxLevel = 7;

const Map<Chain, List<String>> itemNames = {
  Chain.wood: ['나뭇가지', '장작', '통나무', '목재 더미', '나무 상자', '작은 오두막', '나무집'],
  Chain.flower: ['씨앗', '새싹', '꽃봉오리', '들꽃', '꽃다발', '꽃바구니', '요정의 화관'],
  Chain.stone: ['자갈', '돌멩이', '돌덩이', '바위 조각', '원석', '빛나는 원석', '순수한 원석'],
};

/// 임시 그림 (이모지). 실제 아트가 오면 `ui/piece_view.dart`에서 바꾼다.
const Map<Chain, List<String>> itemEmoji = {
  Chain.wood: ['🌿', '🪵', '🪵', '🪚', '📦', '🛖', '🏡'],
  Chain.flower: ['🌰', '🌱', '🌷', '🌼', '💐', '🧺', '👑'],
  Chain.stone: ['🫘', '🪨', '🪨', '⛰️', '💎', '✨', '🔮'],
};

String itemName(Chain chain, int level) => itemNames[chain]![level - 1];
String itemIcon(Chain chain, int level) => itemEmoji[chain]![level - 1];

/// 생성기.
class GeneratorSpec {
  const GeneratorSpec({
    required this.chain,
    required this.name,
    required this.icon,
    this.leafCost = 0,
    this.logCost = 0,
  });

  final Chain chain;
  final String name;
  final String icon;

  /// 해금 비용: 나뭇잎.
  final int leafCost;

  /// 해금 비용: 보드 위 통나무(나무 3단계) 개수. 해금할 때 보드에서 사라진다.
  final int logCost;

  bool get startsUnlocked => leafCost == 0 && logCost == 0;
}

const Map<Chain, GeneratorSpec> generators = {
  Chain.wood: GeneratorSpec(chain: Chain.wood, name: '오래된 그루터기', icon: '🪾'),
  Chain.flower: GeneratorSpec(
    chain: Chain.flower,
    name: '꽃밭',
    icon: '🌺',
    leafCost: 20,
  ),
  Chain.stone: GeneratorSpec(
    chain: Chain.stone,
    name: '이끼 낀 바위',
    icon: '🗿',
    leafCost: 60,
    logCost: 1,
  ),
};

/// 생성기 탭 한 번에 2단계("가끔 장작/새싹")가 나올 확률.
const double generatorLevel2Chance = 0.15;

/// 요정 곁 꽃 핀 흙 8칸(머지 보너스)을 처음부터 켤지 (기획 결정 13).
/// false면 1막 끝 꽃밭 해금 때 켜진다. 2026-12-04 플레이 후 처음부터 켜기로.
const bool fairyAuraFromStart = true;

/// 요정 주변 8칸에서 머지하면 한 단계 더 높은 결과가 나올 확률.
const double fairyBonusChance = 0.10;

/// 에너지.
const int maxEnergy = 100;
const Duration energyRegen = Duration(minutes: 2);

/// 동시에 받는 주문 수. 동굴 앞 요정이 하나씩 요청한다.
const int activeOrderSlots = 1;

class OrderNeed {
  const OrderNeed(this.chain, this.level, this.count);
  final Chain chain;
  final int level;
  final int count;
}

class OrderTemplate {
  const OrderTemplate({
    required this.id,
    required this.title,
    required this.needs,
    this.leaves = 0,
    this.stone = 0,
    this.energy = 0,
    this.act = 0,
    this.speaker = Speaker.fairy,
    this.request,
    this.done = const [],
  });

  final String id;
  final String title;
  final List<OrderNeed> needs;
  final int leaves;
  final int stone;
  final int energy;

  /// 스토리 주문이면 몇 막인가 (일상 주문은 0).
  final int act;

  /// 요청하는 인물과 요청 대사 (스토리 주문).
  final Speaker speaker;
  final String? request;

  /// 납품을 마치면 나오는 대사.
  final List<Line> done;

  bool get isStory => act > 0;

  Set<Chain> get chains => {for (final n in needs) n.chain};
}

/// 일상 주문: 스토리 주문 사이사이에 무작위로 나와 자원을 모으게 한다 (↻로 바꿀 수 있다).
/// 필요한 생성기가 모두 열려 있는 주문만 나온다. 스토리 주문은 `story.dart`.
const List<OrderTemplate> dailyOrders = [
  OrderTemplate(
    id: 'firewood',
    title: '장작이 필요해',
    needs: [OrderNeed(Chain.wood, 2, 2)],
    leaves: 5,
  ),
  OrderTemplate(
    id: 'twigs',
    title: '불쏘시개',
    needs: [OrderNeed(Chain.wood, 1, 3)],
    leaves: 3,
  ),
  OrderTemplate(
    id: 'one_log',
    title: '통나무 하나',
    needs: [OrderNeed(Chain.wood, 3, 1)],
    leaves: 8,
  ),
  OrderTemplate(
    id: 'sprouts',
    title: '새싹 심기',
    needs: [OrderNeed(Chain.flower, 2, 2)],
    leaves: 6,
  ),
  OrderTemplate(
    id: 'bud',
    title: '꽃봉오리 선물',
    needs: [OrderNeed(Chain.flower, 3, 1)],
    leaves: 8,
  ),
  OrderTemplate(
    id: 'pebbles',
    title: '돌길 깔기',
    needs: [OrderNeed(Chain.stone, 2, 2)],
    leaves: 4,
    stone: 4,
  ),
  OrderTemplate(
    id: 'boulder',
    title: '울타리 받침',
    needs: [OrderNeed(Chain.stone, 3, 1), OrderNeed(Chain.wood, 2, 1)],
    leaves: 6,
    stone: 6,
  ),
  OrderTemplate(
    id: 'crate',
    title: '요정의 보관함',
    needs: [OrderNeed(Chain.wood, 5, 1)],
    leaves: 20,
    energy: 5,
  ),
];

/// 목표 아이템 "축복받은 광석"(첫 융합) 재료: 3막 끝에 공개, 요정에게 둘 다 바치면 완성.
const List<(Chain, int)> goalParts = [
  (Chain.stone, maxLevel),
  (Chain.flower, maxLevel),
];

/// 보드.
const int boardColumns = 6;
const int boardRows = 8;

typedef Pos = ({int col, int row});

/// 시작 배치: 묶인 칸 22개. 칸마다 아이템이 하나 묶여 있고, 같은 아이템을 겹쳐 머지하면 열린다.
/// 안쪽(아래)은 나무 낮은 단계, 바깥(위)으로 갈수록 높은 단계와 꽃·바위 체인.
/// 위 3줄 + 가장자리 4칸.
Map<Pos, (Chain, int)> startLocked() {
  const w = Chain.wood, f = Chain.flower, s = Chain.stone;
  const rows = <int, List<(Chain, int)>>{
    0: [(s, 3), (w, 4), (f, 4), (f, 4), (w, 4), (s, 3)],
    1: [(w, 3), (f, 3), (s, 2), (s, 2), (f, 3), (w, 3)],
    2: [(w, 2), (w, 3), (f, 2), (f, 2), (w, 3), (w, 2)],
  };
  return {
    for (final MapEntry(key: row, value: items) in rows.entries)
      for (var col = 0; col < boardColumns; col++)
        (col: col, row: row): items[col],
    (col: 0, row: 3): (w, 2),
    (col: 5, row: 3): (w, 2),
    (col: 0, row: 7): (w, 1),
    (col: 5, row: 7): (w, 1),
  };
}

const Pos startFairy = (col: 3, row: 5);
const Pos startStump = (col: 2, row: 6);

/// 과학자가 떨어뜨린 보라색 시약 (오른쪽, 과학자가 선 쪽).
/// 나머지 한 병(무지개색)은 꽃 생성기에서 [rainbowReagentChance] 확률로 한 번 나온다.
const double rainbowReagentChance = 0.02;

const Pos startReagent = (col: 5, row: 6);
const List<Pos> startBranches = [(col: 1, row: 5), (col: 4, row: 6)];
