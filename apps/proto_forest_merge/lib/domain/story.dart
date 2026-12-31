/// 숲 3막 스토리: 스토리 주문, 해금 장면, 대사.
///
/// 원본은 기획 문서 Part 3 "스토리텔링 (초안)". 이름이 아직 정해지지 않은 것
/// (요정·드워프 이름, 이음돌)은 가칭 그대로 쓴다.
library;

import 'catalog.dart';

/// 말하는 이. [scientist]는 플레이어(드래곤에게 소환된 미치광이 과학자, 기획 보강 6).
/// [dragon]은 아직 목소리로만 나온다.
enum Speaker { fairy, dwarf, narrator, scientist, dragon }

const Map<Speaker, String> speakerName = {
  Speaker.fairy: '요정',
  Speaker.dwarf: '드워프',
  Speaker.narrator: '',
  Speaker.scientist: '과학자',
  Speaker.dragon: '???',
};

class Line {
  const Line(this.speaker, this.text);
  final Speaker speaker;
  final String text;
}

const List<String> actTitles = ['잠든 숲', '다시 피는 숲', '동굴의 이웃'];

/// 한 막의 스토리 주문 수.
const int storiesPerAct = 3;

/// 스토리 주문 하나를 마치면 다음 스토리 주문까지 나오는 일상 주문 수 (기획 초안 1:2).
const int dailiesBetweenStories = 2;

const Speaker _f = Speaker.fairy,
    _d = Speaker.dwarf,
    _n = Speaker.narrator,
    _s = Speaker.scientist,
    _g = Speaker.dragon;

/// 월드 지도 첫 장면: 드래곤의 부름, 연구소째 숲 옆에 떨어진다 (마지막 줄에서 떨어짐).
/// 이야기 글은 짧게 (12-31 소현 님 요청). 보여 줄 수 있는 건 그림 안내로 보여 준다.
const List<Line> mapIntroScene = [
  Line(_s, '이 두 시약을 섞으면… 크하하!'),
  Line(_g, '합치는 자여, 이 세계를 부탁한다.'),
  Line(_n, '쿵! 연구소째 낯선 숲 옆으로.'),
];

/// 숲 보드 첫 장면: 과학자가 꺼진 연구소에서 나와 요정을 만난다.
const List<Line> introScene = [
  Line(_s, '전력이 나갔어! 시약 한 병도 사라졌고!'),
  Line(_f, '당신, 합치는 힘이 있구나. 숲을 도와줘!'),
];

/// 연구소가 처음 레벨업했을 때 (한 번).
const List<Line> labLevelUpScene = [Line(_s, '연구소가 조금 살아났다! 크하하!')];

/// 꽃 생성기에서 무지개색 시약이 나왔을 때 (섞는 법은 그림 안내).
const List<Line> rainbowScene = [Line(_s, '내 시약이 무지개색이 됐잖아?')];

/// 보라 + 무지개 시약을 섞었을 때 (연구소에 붓는 법은 그림 안내).
const List<Line> blackReagentScene = [Line(_s, '새까만 시약… 연구소에 부어 볼까?')];

/// 흑색 시약 + 연구소 → 융합 장치가 켜진다.
const List<Line> fusionScene = [
  Line(_s, '융합 장치 가동! 크하하!'),
  Line(_f, '옛날 우리 종족의 융합이랑 닮았어.'),
];

/// 스토리 주문 9개 (막마다 3개). 순서대로 하나씩 나오고 ↻로 바꿀 수 없다.
const List<OrderTemplate> storyOrders = [
  // ── 1막 잠든 숲 ──
  OrderTemplate(
    id: 's1_1',
    act: 1,
    title: '불씨를 살려줘',
    needs: [OrderNeed(Chain.wood, 1, 2)],
    leaves: 3,
    request: '숲이 너무 차가워. 불 좀 피워 줄래?',
    done: [Line(_f, '따뜻해… 정말 오랜만이야.')],
  ),
  OrderTemplate(
    id: 's1_2',
    act: 1,
    title: '밤새 탈 장작',
    needs: [OrderNeed(Chain.wood, 2, 2)],
    leaves: 5,
    request: '밤새 탈 장작도 부탁해.',
    done: [Line(_f, '오늘 밤은 춥지 않겠다.')],
  ),
  OrderTemplate(
    id: 's1_3',
    act: 1,
    title: '다리 기둥',
    needs: [OrderNeed(Chain.wood, 3, 1)],
    leaves: 8,
    request: '냇가에 다리 기둥을 세우자.',
    done: [Line(_f, '옛날엔 동굴까지 다리가 있었어.'), Line(_s, '하중 계산은 맡겨! …계산기가 없네.')],
  ),
  // ── 2막 다시 피는 숲 ──
  OrderTemplate(
    id: 's2_1',
    act: 2,
    title: '꽃 장식',
    needs: [OrderNeed(Chain.flower, 4, 1)],
    leaves: 20,
    request: '옛날 등불 축제처럼 꾸미고 싶어.',
    done: [Line(_f, '그땐 숲 전체가 반짝였는데…')],
  ),
  OrderTemplate(
    id: 's2_2',
    act: 2,
    title: '요정의 정원',
    needs: [OrderNeed(Chain.flower, 5, 1), OrderNeed(Chain.wood, 3, 2)],
    leaves: 66,
    energy: 10,
    request: '내 정원을 다시 꾸밀래!',
    done: [Line(_f, '그땐 친구도 있었는데.')],
  ),
  OrderTemplate(
    id: 's2_3',
    act: 2,
    title: '등불 기둥',
    needs: [OrderNeed(Chain.wood, 4, 1)],
    leaves: 20,
    request: '등불 기둥을 세우자.',
    done: [Line(_f, '등불 만들던 친구가 저 동굴에 있어.'), Line(_n, '이끼 낀 바위가 흔들린다.')],
  ),
  // ── 3막 동굴의 이웃 ──
  OrderTemplate(
    id: 's3_1',
    act: 3,
    title: '동굴로 가는 다리',
    needs: [OrderNeed(Chain.wood, 4, 1), OrderNeed(Chain.stone, 3, 1)],
    leaves: 28,
    stone: 5,
    request: '동굴로 가는 다리를 놓자.',
    done: [Line(_d, '흥, 놓든 말든.'), Line(_f, '…포기 안 할 거야.')],
  ),
  OrderTemplate(
    id: 's3_2',
    act: 3,
    title: '이음 제단 복구',
    needs: [OrderNeed(Chain.stone, 5, 2)],
    leaves: 100,
    stone: 20,
    request: '이음돌 제단을 고쳐야 해.',
    done: [Line(_f, '두 종족이 재료를 묶던 곳이야.')],
  ),
  OrderTemplate(
    id: 's3_3',
    act: 3,
    title: '드워프의 시험',
    speaker: Speaker.dwarf,
    needs: [OrderNeed(Chain.stone, 6, 1)],
    leaves: 125,
    request: '원석 정령이라면 관심 있지.',
    done: [Line(_d, '흠… 진짜군.'), Line(_f, '이제 산맥 정령과 화관 정령을 줘. 첫 융합이야!')],
  ),
];

/// 생성기를 열 때 나오는 장면 (막의 끝).
const Map<Chain, List<Line>> unlockScenes = {
  Chain.flower: [Line(_n, '꽃밭이 깨어난다.'), Line(_s, '빛나는 꽃가루! 채집이다!')],
  Chain.stone: [
    Line(_n, '바위 아래 이음돌이 드러난다.'),
    Line(_f, '나야, 기억 안 나?'),
    Line(_d, '…처음 보는데.'),
  ],
};

/// 첫 융합(축복받은 광석)을 완성했을 때.
const List<Line> finaleScene = [
  Line(_f, '우리가 함께 만들던 거야. 기억나?'),
  Line(_d, '…이 빛, 알아. 용광로로 와.'),
  Line(_s, '고온 실험이다!'),
];

OrderTemplate orderById(String id) =>
    [...storyOrders, ...dailyOrders].firstWhere((t) => t.id == id);

/// 지금 판의 모든 대사 문장. 예전 판 저장에 남은 대사를 거를 때 쓴다.
final Set<String> currentStoryLines = {
  for (final l in [
    ...mapIntroScene,
    ...introScene,
    ...labLevelUpScene,
    ...rainbowScene,
    ...blackReagentScene,
    ...fusionScene,
    ...finaleScene,
    for (final s in unlockScenes.values) ...s,
    for (final t in storyOrders) ...t.done,
  ])
    l.text,
};
