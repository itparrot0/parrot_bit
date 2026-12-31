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

/// 1~2단계는 재료, 3~7단계는 정령 (두 역할 유닛 기획). 정령 이름은 임시.
const Map<Chain, List<String>> itemNames = {
  Chain.wood: ['나뭇가지', '장작', '꼬마 나무 정령', '나무 정령', '가지손 정령', '고목 정령', '숲지기 정령'],
  Chain.flower: ['씨앗', '새싹', '봉오리 정령', '꽃 정령', '꽃잎 정령', '꽃바람 정령', '화관 정령'],
  Chain.stone: ['자갈', '돌멩이', '조약돌 정령', '돌 정령', '바위 정령', '원석 정령', '산맥 정령'],
};

/// 정령이 깨어나는 첫 단계. 이보다 낮은 단계는 재료다.
const int spiritMinLevel = 3;

bool isSpiritLevel(int level) => level >= spiritMinLevel;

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

  /// 해금 비용: 보드 위 꼬마 나무 정령(나무 3단계) 개수. 해금할 때 보드에서 사라진다.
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

// ── 생성기 레벨·횟수·쿨타임 (기획 12-19 확정) ─────────────────

/// 생성기 레벨 상한.
const int maxGeneratorLevel = 5;

/// 레벨별 쿨타임 전 횟수 범위 (양 끝 포함)와 2단계가 나올 확률.
class GeneratorLevelSpec {
  const GeneratorLevelSpec(this.minCharges, this.maxCharges, this.level2Chance);
  final int minCharges;
  final int maxCharges;
  final double level2Chance;
}

const List<GeneratorLevelSpec> generatorLevels = [
  GeneratorLevelSpec(6, 10, 0.15), // Lv1
  GeneratorLevelSpec(6, 13, 0.20), // Lv2
  GeneratorLevelSpec(7, 16, 0.30), // Lv3
  GeneratorLevelSpec(8, 20, 0.40), // Lv4
  GeneratorLevelSpec(10, 25, 0.55), // Lv5
];

GeneratorLevelSpec generatorLevelSpec(int level) => generatorLevels[level - 1];

/// 횟수를 다 쓰면 들어가는 쿨타임 (기획 확정값, 3막부터).
const Duration generatorCooldown = Duration(minutes: 30);

/// 초반 쿨타임: 1·2막에서는 짧게 쉬어서 첫 세션에 생성기보다 에너지가 먼저 바닥나게 한다.
/// 자동 플레이로 확인한 임시값 (12-20). 없는 막은 [generatorCooldown].
const Map<int, Duration> earlyGeneratorCooldown = {
  1: Duration(minutes: 1),
  2: Duration(minutes: 3),
};

Duration generatorCooldownForAct(int act) =>
    earlyGeneratorCooldown[act] ?? generatorCooldown;

/// 생성기 하나 더 사는 첫 값 (나뭇잎). 기획 "정해야 할 것 4"가 정해지기 전 임시값.
const Map<Chain, int> generatorPrice = {
  Chain.wood: 15,
  Chain.flower: 25,
  Chain.stone: 40,
};

/// 같은 체인 생성기를 하나 살 때마다 값이 첫 값의 이만큼씩 오른다 (15 → 23 → 30 …).
const double generatorPriceStep = 0.5;

int generatorPriceFor(Chain chain, int bought) =>
    (generatorPrice[chain]! * (1 + generatorPriceStep * bought)).round();

/// 연구소 레벨로 생성기 레벨 상한을 둘지 (기획 "정해야 할 것 4"). 정해지기 전까지 끈다.
/// 켜면 연구소 Lv4 전에는 Lv1, Lv4부터 Lv2까지만 합칠 수 있다 (보상표 그대로).
const bool generatorCapByLab = false;

// ── 정령 (두 역할 유닛) ─────────────────────────────────

/// 정령이 [spiritTick]마다 만드는 숲의 에너지 (3~7단계).
const List<double> spiritProduction = [1, 1.8, 3.2, 5.6, 10];
const Duration spiritTick = Duration(minutes: 10);

/// 정령을 연구소로 보낼 때 얻는 연구 데이터 (3~7단계).
const List<int> spiritResearch = [2, 5, 12, 30, 75];

double spiritProductionOf(int level) =>
    spiritProduction[level - spiritMinLevel];
int spiritResearchOf(int level) => spiritResearch[level - spiritMinLevel];

/// 균사: 상하좌우로 붙은 정령 하나마다 생산 +20%, 최대 4마리(+80%).
const double myceliumBonusPerNeighbor = 0.20;

/// 지역 변환율: 숲의 에너지를 전력으로 바꾸는 비율. 새 지역은 50%에서 시작해
/// 그 지역에서 보낸 연구 데이터(분석도)가 [conversionFullAt]에 이르면 100%가 된다.
/// 단계와 수치는 시뮬레이터로 정할 임시값.
const double conversionStart = 0.5;
const int conversionFullAt = 500;

// ── 연구소 레벨 (모든 테마 공통) ───────────────────────────

/// 레벨별 누적 연구 데이터. index 0이 Lv1.
/// 첫 세션 안에 Lv2~3이 되도록 앞쪽 문턱을 낮췄다 (12-20, 자동 플레이로 확인한 임시값).
const List<int> labLevelThresholds = [0, 10, 40, 150, 400, 900];

/// 레벨별 보상 설명 (보상표, 추정치).
const List<String> labRewards = [
  '시작 · 정령을 보낼 수 있어요',
  '동시 주문 2개',
  '전력 최대 120',
  '생성기 레벨 상한 Lv2',
  '연구소 보관함 2칸 (준비 중)',
  '다음 지역으로 가는 길 (준비 중)',
];

/// 연구소 레벨에 따른 동시 주문 수와 축전지 용량.
int orderSlotsForLab(int labLevel) => labLevel >= 2 ? 2 : 1;
int maxEnergyForLab(int labLevel) => labLevel >= 3 ? 120 : maxEnergy;
int generatorCapForLab(int labLevel) =>
    !generatorCapByLab ? maxGeneratorLevel : (labLevel >= 4 ? 2 : 1);

/// 요정 곁 꽃 핀 흙 8칸(머지 보너스)을 처음부터 켤지 (기획 결정 13).
/// false면 1막 끝 꽃밭 해금 때 켜진다. 2026-12-04 플레이 후 처음부터 켜기로.
const bool fairyAuraFromStart = true;

/// 요정 주변 8칸에서 머지하면 한 단계 더 높은 결과가 나올 확률.
const double fairyBonusChance = 0.10;

/// 에너지 (연구소 전력). 연구소 Lv3부터 최대치가 오른다 ([maxEnergyForLab]).
const int maxEnergy = 100;
const Duration energyRegen = Duration(minutes: 2);

/// 처음 동시에 받는 주문 수. 연구소 Lv2부터 2개 ([orderSlotsForLab]).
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

/// 정령 납품 보상 기준 (나뭇잎, 3~6단계). 단계마다 2배 넘게 올라 연구소로 보낼 때(2.5배)와 겨룬다.
/// 기획 "단계별 수치"의 주문 보상 기준. 7단계는 스토리 목표라 값이 없다.
const List<int> spiritOrderLeaves = [8, 20, 50, 125];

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
    title: '꼬마 정령 도움',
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
    title: '봉오리 정령 도움',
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
    leaves: 10,
    stone: 6,
  ),
  OrderTemplate(
    id: 'wood_spirit',
    title: '나무 정령의 도움',
    needs: [OrderNeed(Chain.wood, 4, 1)],
    leaves: 20,
  ),
  OrderTemplate(
    id: 'flower_spirit',
    title: '꽃 정령의 노래',
    needs: [OrderNeed(Chain.flower, 4, 1)],
    leaves: 20,
  ),
  OrderTemplate(
    id: 'stone_spirit',
    title: '돌 정령의 버팀목',
    needs: [OrderNeed(Chain.stone, 4, 1)],
    leaves: 20,
    stone: 4,
  ),
  OrderTemplate(
    id: 'crate',
    title: '요정의 보관함',
    needs: [OrderNeed(Chain.wood, 5, 1)],
    leaves: 50,
    energy: 5,
  ),
  OrderTemplate(
    id: 'old_tree',
    title: '고목 정령의 지혜',
    needs: [OrderNeed(Chain.wood, 6, 1)],
    leaves: 125,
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

/// 연구소 칸: 정령을 끌어다 놓으면 연구소로 보낸다. 요정처럼 옮길 수 있다.
const Pos startLab = (col: 0, row: 6);
const List<Pos> startBranches = [(col: 1, row: 5), (col: 4, row: 6)];
