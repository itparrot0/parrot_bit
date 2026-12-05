/// 숲 3막 스토리: 스토리 주문, 해금 장면, 대사.
///
/// 원본은 기획 문서 Part 3 "스토리텔링 (초안)". 이름이 아직 정해지지 않은 것
/// (요정·드워프 이름, 이음돌)은 가칭 그대로 쓴다.
library;

import 'catalog.dart';

enum Speaker { fairy, dwarf, narrator }

const Map<Speaker, String> speakerName = {
  Speaker.fairy: '요정',
  Speaker.dwarf: '드워프',
  Speaker.narrator: '',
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

const Speaker _f = Speaker.fairy, _d = Speaker.dwarf, _n = Speaker.narrator;

/// 스토리 주문 9개 (막마다 3개). 순서대로 하나씩 나오고 ↻로 바꿀 수 없다.
const List<OrderTemplate> storyOrders = [
  // ── 1막 잠든 숲 ──
  OrderTemplate(
    id: 's1_1',
    act: 1,
    title: '불씨를 살려줘',
    needs: [OrderNeed(Chain.wood, 1, 2)],
    leaves: 3,
    request: '그 빛... 혹시 이음의 힘? 아, 우선 불부터 좀 피워줄래?',
    done: [
      Line(_f, '따뜻해... 이렇게 따뜻한 거 정말 오랜만이야.'),
      Line(_f, '내 곁 꽃 핀 흙에서 합쳐 봐. 가끔 한 단계 더 자랄 거야!'),
    ],
  ),
  OrderTemplate(
    id: 's1_2',
    act: 1,
    title: '밤새 탈 장작',
    needs: [OrderNeed(Chain.wood, 2, 2)],
    leaves: 5,
    request: '밤새 탈 장작도 있으면 좋겠어. 여기서 혼자 지낸 지 오래됐거든.',
    done: [Line(_f, '고마워. 오늘 밤은 춥지 않겠다.')],
  ),
  OrderTemplate(
    id: 's1_3',
    act: 1,
    title: '다리 기둥',
    needs: [OrderNeed(Chain.wood, 3, 1)],
    leaves: 8,
    request: '냇가에 다리 기둥을 세우고 싶어. 통나무 하나면 돼.',
    done: [
      Line(_f, '이 냇가엔 다리가 있었어. 동굴까지 이어지는.'),
      Line(_f, '꽃밭이 다시 피면 좋을 텐데... 나뭇잎이 조금 더 필요해.'),
    ],
  ),
  // ── 2막 다시 피는 숲 ──
  OrderTemplate(
    id: 's2_1',
    act: 2,
    title: '꽃 장식',
    needs: [OrderNeed(Chain.flower, 4, 1)],
    leaves: 10,
    request: '들꽃으로 장식하고 싶어. 옛날 등불 축제처럼.',
    done: [Line(_f, '그땐 숲 전체가 반짝였는데...')],
  ),
  OrderTemplate(
    id: 's2_2',
    act: 2,
    title: '요정의 정원',
    needs: [OrderNeed(Chain.flower, 5, 1), OrderNeed(Chain.wood, 3, 2)],
    leaves: 25,
    energy: 10,
    request: '내 정원을 다시 꾸밀래. 꽃다발 하나랑 통나무 둘!',
    done: [Line(_f, '예전엔 매년 화관을 만들어 축제에 갔어. 그땐 친구도 있었는데.')],
  ),
  OrderTemplate(
    id: 's2_3',
    act: 2,
    title: '등불 기둥',
    needs: [OrderNeed(Chain.wood, 4, 1)],
    leaves: 15,
    request: '등불 기둥을 세우자. 목재 더미 하나면 돼.',
    done: [
      Line(_f, '등불을 만들어 주던 친구가 저 동굴 안에 있어. 날 기억할까?'),
      Line(_n, '동굴 입구의 이끼 낀 바위가 흔들린다.'),
    ],
  ),
  // ── 3막 동굴의 이웃 ──
  OrderTemplate(
    id: 's3_1',
    act: 3,
    title: '동굴로 가는 다리',
    needs: [OrderNeed(Chain.wood, 4, 1), OrderNeed(Chain.stone, 3, 1)],
    leaves: 15,
    stone: 5,
    request: '동굴로 가는 다리를 놓자. 그 친구를 다시 만나고 싶어.',
    done: [Line(_d, '흥, 다리를 놓든 말든.'), Line(_f, '...그래도 포기 안 할 거야.')],
  ),
  OrderTemplate(
    id: 's3_2',
    act: 3,
    title: '이음 제단 복구',
    needs: [OrderNeed(Chain.stone, 5, 2)],
    stone: 20,
    request: '이음돌 앞 제단을 고쳐야 해. 원석 두 개가 필요해.',
    done: [Line(_f, '여기서 두 종족이 서로의 재료를 하나로 묶었어.')],
  ),
  OrderTemplate(
    id: 's3_3',
    act: 3,
    title: '드워프의 시험',
    speaker: Speaker.dwarf,
    needs: [OrderNeed(Chain.stone, 6, 1)],
    leaves: 20,
    request: '옛날 얘기는 모르겠고. 빛나는 원석이라면 관심 있지.',
    done: [
      Line(_d, '흠... 진짜군.'),
      Line(_f, '이제 마지막이야. 순수한 원석이랑 요정의 화관을 내게 줘.'),
      Line(_f, '우리 둘의 재료로 첫 융합을 보여줄게!'),
    ],
  ),
];

/// 생성기를 열 때 나오는 장면 (막의 끝).
const Map<Chain, List<Line>> unlockScenes = {
  Chain.flower: [
    Line(_n, '잠들어 있던 꽃밭이 빛을 받아 깨어난다.'),
    Line(_f, '꽃이 피니까 내 힘도 더 돌아오는 것 같아!'),
  ],
  Chain.stone: [
    Line(_n, '바위 아래에서 빛을 잃은 이음돌이 드러나고, 동굴 길이 열린다.'),
    Line(_f, '나야, 기억 안 나?'),
    Line(_d, '...요정? 처음 보는데.'),
  ],
};

/// 첫 융합(축복받은 광석)을 완성했을 때.
const List<Line> finaleScene = [
  Line(_f, '우리가 함께 만들던 거야. 이제 기억나?'),
  Line(_d, '...이 빛, 알아. 용광로에 불을 붙여야겠군. 들어와, 여행자.'),
  Line(_n, '숲의 이음돌이 다시 빛난다.'),
];

OrderTemplate orderById(String id) =>
    [...storyOrders, ...dailyOrders].firstWhere((t) => t.id == id);
