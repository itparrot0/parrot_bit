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

/// 1~2단계는 재료, 3~7단계는 정령 (기획 "두 역할 유닛: 숲의 정령", 이름은 임시).
const Map<Chain, List<String>> itemNames = {
  Chain.wood: ['나뭇가지', '장작', '꼬마 나무 정령', '나무 정령', '가지손 정령', '고목 정령', '숲지기 정령'],
  Chain.flower: ['씨앗', '새싹', '봉오리 정령', '꽃 정령', '꽃잎 정령', '꽃바람 정령', '화관 정령'],
  Chain.stone: ['자갈', '돌멩이', '조약돌 정령', '돌 정령', '바위 정령', '원석 정령', '산맥 정령'],
};

/// 이 단계부터 정령이다. 2단계 재료 둘을 합치면 깨어난다.
const int firstSpiritLevel = 3;

bool isSpiritLevel(int level) => level >= firstSpiritLevel;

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

  /// 해금 비용: 보드 위 꼬마 나무 정령(나무 3단계) 수. 해금할 때 보드를 떠난다.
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

// ── 생성기 레벨·횟수 (기획 "생성기 생성 횟수", 추정치) ─────────────

/// 생성기 레벨 하나의 규칙: 쿨타임 전 횟수 범위와 2단계 재료가 나올 확률.
class GeneratorLevelSpec {
  const GeneratorLevelSpec(this.minUses, this.maxUses, this.level2Chance);
  final int minUses;
  final int maxUses;
  final double level2Chance;
}

/// 생성기 Lv1~5. 생성기는 1~2단계 재료만 만든다.
const List<GeneratorLevelSpec> generatorLevels = [
  GeneratorLevelSpec(6, 10, 0.15),
  GeneratorLevelSpec(6, 13, 0.20),
  GeneratorLevelSpec(7, 16, 0.30),
  GeneratorLevelSpec(8, 20, 0.40),
  GeneratorLevelSpec(10, 25, 0.55),
];

int get maxGeneratorLevel => generatorLevels.length;
GeneratorLevelSpec generatorLevelSpec(int level) => generatorLevels[level - 1];

/// 횟수를 다 쓰면 쉬는 시간. 끝나면 범위 안에서 횟수를 새로 정한다.
const Duration generatorCooldown = Duration(minutes: 30);

/// 생성기 구매 값 (나뭇잎). 같은 체인을 하나 더 살 때마다 기본값만큼 오른다.
/// 기획 "정해야 할 것: 생성기 가격"의 임시값.
const Map<Chain, int> generatorBasePrice = {
  Chain.wood: 30,
  Chain.flower: 40,
  Chain.stone: 60,
};

// ── 정령과 균사 (기획 "단계별 수치", "숲의 에너지원: 균사", 추정치) ─────

/// 정령 하나가 [spiritPeriod]마다 만드는 숲의 에너지 (3~7단계).
const Map<int, double> spiritProduction = {3: 1, 4: 1.8, 5: 3.2, 6: 5.6, 7: 10};
const Duration spiritPeriod = Duration(minutes: 10);

/// 정령을 연구소에 보낼 때 얻는 연구 데이터 (3~7단계).
const Map<int, int> spiritResearch = {3: 2, 4: 5, 5: 12, 6: 30, 7: 75};

/// 상하좌우로 붙은 정령 하나마다 늘어나는 생산 비율 (최대 4마리, +80%).
const double myceliumBonus = 0.20;

/// 지역 변환율: 숲의 에너지를 전력으로 바꾸는 비율. 연구소에 보낸 숲 정령의
/// 연구 데이터(숲 분석도)가 [analysisForFullConversion]에 닿으면 최대.
const double conversionStart = 0.5;
const double conversionMax = 1.0;
const int analysisForFullConversion = 600;

// ── 연구소 레벨 (기획 "연구소 레벨: 보상표", 추정치) ───────────────

class LabLevelSpec {
  const LabLevelSpec(this.data, this.reward);

  /// 이 레벨이 되는 누적 연구 데이터.
  final int data;
  final String reward;
}

/// 연구소 Lv1~6. 모든 지역에서 이어지는 단일 성장 레벨.
const List<LabLevelSpec> labLevels = [
  LabLevelSpec(0, '정령을 연구소 칸에 보낼 수 있어요'),
  LabLevelSpec(30, '동시 주문 2개'),
  LabLevelSpec(100, '에너지 최대 120'),
  LabLevelSpec(250, '생성기 레벨 상한 Lv3'),
  LabLevelSpec(500, '연구소 보관함 2칸 (아직 준비 중)'),
  LabLevelSpec(900, '다음 지역으로 가는 길 (아직 준비 중)'),
];

int get maxLabLevel => labLevels.length;

/// 연구소 레벨별 동시 주문 수.
int orderSlotsAt(int labLevel) => labLevel >= 2 ? 2 : 1;

/// 연구소 레벨별 에너지(전력) 최대치.
int energyCapAt(int labLevel) => labLevel >= 3 ? 120 : maxEnergy;

/// 연구소 레벨별로 합쳐서 만들 수 있는 생성기 최고 레벨.
/// Lv1~3은 Lv2까지, Lv4부터 한 단계씩 (기획 Lv4 보상 "레벨 상한"을 이렇게 읽음).
int generatorCapAt(int labLevel) =>
    (labLevel <= 3 ? 2 : labLevel - 1).clamp(1, maxGeneratorLevel);

/// 에너지 (연구소 전력). 회복은 예비 발전기.
const int maxEnergy = 100;
const Duration energyRegen = Duration(minutes: 2);

/// 연구소 Lv1의 동시 주문 수.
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
/// 정령 주문 보상은 기획 기준(3단계 8, 4단계 20, 5단계 50, 6단계 125 나뭇잎)에 맞춘다.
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
    title: '꼬마 일손',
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
    title: '봉오리 정령 초대',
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
    leaves: 8,
    stone: 6,
  ),
  OrderTemplate(
    id: 'crate',
    title: '숲 손질 도우미',
    needs: [OrderNeed(Chain.wood, 5, 1)],
    leaves: 50,
    energy: 5,
  ),
];

/// 목표 아이템 "축복받은 광석"(첫 융합) 재료: 산맥 정령 + 화관 정령. 3막 끝에 공개,
/// 요정에게 둘 다 내면 두 정령이 힘을 합쳐 완성.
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

/// 연구소 칸: 연구소는 숲 옆 지역에 있고, 이 칸에 정령을 끌어다 놓으면 연구소로 떠난다.
const Pos startLab = (col: 0, row: 6);
const Pos startStump = (col: 2, row: 6);

/// 과학자가 떨어뜨린 보라색 시약 (오른쪽, 과학자가 선 쪽).
/// 나머지 한 병(무지개색)은 꽃 생성기에서 [rainbowReagentChance] 확률로 한 번 나온다.
const double rainbowReagentChance = 0.02;

const Pos startReagent = (col: 5, row: 6);
const List<Pos> startBranches = [(col: 1, row: 5), (col: 4, row: 6)];
