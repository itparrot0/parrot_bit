/// 숲 테마의 고정 데이터: 체인, 생성기, 주문, 해금 비용, 시작 배치.
///
/// 숫자는 기획 문서(머지 게임 기획 + 레벨 디자인 초안)의 임시값이다.
/// 플레이해 보고 여기서만 고친다.
library;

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

/// 요정 주변 8칸에서 머지하면 한 단계 더 높은 결과가 나올 확률.
const double fairyBonusChance = 0.10;

/// 에너지.
const int maxEnergy = 100;
const Duration energyRegen = Duration(minutes: 2);

/// 장애물은 내구도가 있다. 머지 한 번은 상하좌우로 맞닿은 장애물 **하나**의 내구도를 1 깎는다
/// (가장 많이 깎인 것부터). 덤불은 나뭇잎으로, 바위는 돌로 한 번에 걷어낼 수도 있다.
enum Obstacle { bush, rock }

const Map<Obstacle, String> obstacleIcon = {
  Obstacle.bush: '🌳',
  Obstacle.rock: '🪨',
};
const Map<Obstacle, String> obstacleName = {
  Obstacle.bush: '덤불',
  Obstacle.rock: '바위',
};
const Map<Obstacle, int> obstacleHp = {Obstacle.bush: 3, Obstacle.rock: 5};
const int obstacleClearCost = 5;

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
  });

  final String id;
  final String title;
  final List<OrderNeed> needs;
  final int leaves;
  final int stone;
  final int energy;

  Set<Chain> get chains => {for (final n in needs) n.chain};
}

/// 주문 목록. 앞 다섯 개는 기획 문서 예시, 나머지는 초반이 막히지 않게 더한 것.
/// 필요한 생성기가 모두 열려 있는 주문만 나온다.
const List<OrderTemplate> orderTemplates = [
  OrderTemplate(
    id: 'firewood',
    title: '장작이 필요해',
    needs: [OrderNeed(Chain.wood, 2, 2)],
    leaves: 5,
  ),
  OrderTemplate(
    id: 'flower_deco',
    title: '꽃 장식',
    needs: [OrderNeed(Chain.flower, 4, 1)],
    leaves: 10,
  ),
  OrderTemplate(
    id: 'bridge',
    title: '다리 수리',
    needs: [OrderNeed(Chain.wood, 4, 1), OrderNeed(Chain.stone, 3, 1)],
    leaves: 15,
    stone: 5,
  ),
  OrderTemplate(
    id: 'fairy_garden',
    title: '요정의 정원',
    needs: [OrderNeed(Chain.flower, 5, 1), OrderNeed(Chain.wood, 3, 2)],
    leaves: 25,
    energy: 10,
  ),
  OrderTemplate(
    id: 'shrine',
    title: '성소 기초',
    needs: [OrderNeed(Chain.stone, 5, 2)],
    stone: 20,
  ),
  // ── 초반 보조 주문 ──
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

/// 처음 요청하는 주문 순서 (쉬운 것부터). 다 끝나면 열린 체인에서 무작위.
const List<String> startOrders = ['twigs', 'firewood', 'one_log'];

OrderTemplate orderById(String id) =>
    orderTemplates.firstWhere((t) => t.id == id);

/// 목표 아이템 "축복받은 광석" 재료: 요정에게 둘 다 바치면 완성.
const List<(Chain, int)> goalParts = [
  (Chain.stone, maxLevel),
  (Chain.flower, maxLevel),
];

/// 보드.
const int boardColumns = 6;
const int boardRows = 8;

typedef Pos = ({int col, int row});

/// 시작 배치: 장애물 22칸 (위 3줄 + 가장자리 4칸), 위 1줄은 바위.
Map<Pos, Obstacle> startObstacles() => {
  for (var col = 0; col < boardColumns; col++)
    (col: col, row: 0): Obstacle.rock,
  for (var row = 1; row <= 2; row++)
    for (var col = 0; col < boardColumns; col++)
      (col: col, row: row): Obstacle.bush,
  (col: 0, row: 3): Obstacle.bush,
  (col: 5, row: 3): Obstacle.bush,
  (col: 0, row: 7): Obstacle.rock,
  (col: 5, row: 7): Obstacle.rock,
};

const Pos startFairy = (col: 3, row: 5);
const Pos startStump = (col: 2, row: 6);
const List<Pos> startBranches = [(col: 1, row: 5), (col: 4, row: 6)];
