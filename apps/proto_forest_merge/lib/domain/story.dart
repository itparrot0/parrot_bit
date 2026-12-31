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

/// 월드 지도 첫 장면: 실험하던 과학자가 드래곤의 부름을 받고, 연구소가 통째로
/// 숲 옆 지역에 쿵 하고 떨어진다. 마지막 줄에서 연구소가 떨어진다.
/// 연구실 배경 그림이 오기 전까지는 해설로만 연구실을 그린다.
const List<Line> mapIntroScene = [
  Line(_n, '한밤의 연구실. 과학자가 양손에 보라색 시약 두 병을 들고 있다.'),
  Line(_s, '이 두 병을 섞으면... 크하하, 역사가 바뀐다!'),
  Line(_g, '...합치는 자여. 이 세계를 부탁한다.'),
  Line(_n, '쿵! 낯선 세계의 숲 옆에 연구소가 통째로 떨어졌다. 불은 모두 꺼졌다.'),
];

/// 숲 보드 첫 장면: 과학자가 꺼진 연구소에서 나와 숲으로 들어가 요정을 만난다.
/// 짧게 (첫 머지까지 빨리). 과학자만 엉뚱하고, 요정은 진지하게 (기획 보강 6의 톤 대비).
const List<Line> introScene = [
  Line(_s, '전력이 나갔어! 여긴 전기가 없는 세계인가... 내 시약! 한 병은 저기 떨어졌는데, 다른 한 병은?!'),
  Line(_f, '저 이상한 건물은 뭐야? 갑자기 하늘에서 떨어졌어!'),
  Line(_s, '내 연구소다! 이 세계의 에너지로 다시 돌려야 해.'),
  Line(_f, '그 손의 빛... 이음의 힘이야. 당신, 합칠 수 있어?'),
  Line(_f, '잃어버린 병은 숲 어딘가에 있을 거야. 숲을 살리다 보면 찾게 될지도.'),
];

/// 처음으로 정령이 깨어났을 때 (분석먼저 채널 브랜치 claude/forest-spirits에서 옮김).
const List<Line> firstSpiritScene = [
  Line(_n, '2단계 재료 둘이 합쳐지자 작은 얼굴이 눈을 뜬다.'),
  Line(_s, '이 세계의 재료는 다듬을수록 에너지를 품는군! 정령이 깨어났어!'),
  Line(_s, '보드에 두면 전력을 만들고, 연구소 칸에 보내면 연구 데이터를 줘. 어느 쪽이 좋을까?'),
];

/// 보드에 정령이 둘 생겼을 때 (균사 안내, 같은 브랜치에서 옮김).
const List<Line> myceliumScene = [
  Line(_s, '정령들이 땅속 균사로 이어져 있어! 상하좌우로 붙여 두면 하나마다 생산 +20%야.'),
];

/// 연구소가 처음 레벨업했을 때 (한 번).
const List<Line> labLevelUpScene = [
  Line(_s, '크하하! 이 세계의 에너지 구조가 조금씩 보인다! 연구소가 한 단계 살아났어!'),
];

/// 꽃 생성기에서 무지개색 시약이 나왔을 때.
const List<Line> rainbowScene = [
  Line(_s, '이건... 내 시약 병이잖아? 그런데 왜 보라색이 무지개색으로 변했지?'),
  Line(_f, '꽃밭에 오래 있었나 봐. 이 숲의 힘이 스며든 거야.'),
  Line(_s, '궁금한 건 못 참지! 남은 보라색 시약이랑 섞어 보자. (두 병을 겹쳐 보세요)'),
];

/// 보라 + 무지개 시약을 섞었을 때.
const List<Line> blackReagentScene = [
  Line(_n, '두 시약이 섞이자 빛 한 점 없는 검은 액체가 된다.'),
  Line(_s, '광택이 전혀 없어... 연구소의 꺼진 융합 장치에 넣으면 무슨 일이 생길까?'),
  Line(_s, '연구소로 가져가 보자! (연구소 칸에 부어 보세요)'),
];

/// 흑색 시약 + 연구소 → 융합 장치가 켜진다.
const List<Line> fusionScene = [
  Line(_n, '검은 시약이 스며들자 연구소 안쪽의 융합 장치가 웅웅 울리며 켜진다.'),
  Line(_s, '크하하! 융합 장치 가동! 이제 이 세계의 재료로 융합 실험을 할 수 있다!'),
  Line(_f, '융합...? 옛날 우리 종족들이 하던 거랑 비슷해.'),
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
    request: '우선 불부터 피워줄래? 숲이 너무 오래 차가웠어.',
    done: [
      Line(_f, '따뜻해... 이렇게 따뜻한 거 정말 오랜만이야.'),
      Line(_f, '내 곁 꽃 핀 흙에서 합쳐 봐. 가끔 한 단계 더 자랄 거야!'),
      Line(_s, '촉매 없이 반응이 한 단계 더? 이 꽃, 논문감인데!'),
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
    request: '냇가에 다리 기둥을 세우고 싶어. 꼬마 나무 정령 하나가 도와주면 돼.',
    done: [
      Line(_f, '이 냇가엔 다리가 있었어. 동굴까지 이어지는.'),
      Line(_f, '꽃밭이 다시 피면 좋을 텐데... 나뭇잎이 조금 더 필요해.'),
      Line(_s, '하중 계산은 내게 맡겨! ...아, 계산기가 없지.'),
    ],
  ),
  // ── 2막 다시 피는 숲 ──
  OrderTemplate(
    id: 's2_1',
    act: 2,
    title: '꽃 장식',
    needs: [OrderNeed(Chain.flower, 4, 1)],
    leaves: 20,
    request: '꽃 정령에게 장식을 부탁하고 싶어. 옛날 등불 축제처럼.',
    done: [Line(_f, '그땐 숲 전체가 반짝였는데...')],
  ),
  OrderTemplate(
    id: 's2_2',
    act: 2,
    title: '요정의 정원',
    needs: [OrderNeed(Chain.flower, 5, 1), OrderNeed(Chain.wood, 3, 2)],
    leaves: 66,
    energy: 10,
    request: '내 정원을 다시 꾸밀래. 꽃잎 정령 하나랑 꼬마 나무 정령 둘이 도와줘!',
    done: [Line(_f, '예전엔 매년 화관을 만들어 축제에 갔어. 그땐 친구도 있었는데.')],
  ),
  OrderTemplate(
    id: 's2_3',
    act: 2,
    title: '등불 기둥',
    needs: [OrderNeed(Chain.wood, 4, 1)],
    leaves: 20,
    request: '등불 기둥을 세우자. 나무 정령 하나면 돼.',
    done: [
      Line(_f, '등불을 만들어 주던 친구가 저 동굴 안에 있어. 날 기억할까?'),
      Line(_n, '동굴 입구의 이끼 낀 바위가 흔들린다.'),
      Line(_s, '움직이는 바위라니! 표본 채취 시간이다!'),
    ],
  ),
  // ── 3막 동굴의 이웃 ──
  OrderTemplate(
    id: 's3_1',
    act: 3,
    title: '동굴로 가는 다리',
    needs: [OrderNeed(Chain.wood, 4, 1), OrderNeed(Chain.stone, 3, 1)],
    leaves: 28,
    stone: 5,
    request: '동굴로 가는 다리를 놓자. 그 친구를 다시 만나고 싶어.',
    done: [
      Line(_d, '흥, 다리를 놓든 말든.'),
      Line(_s, '저 무뚝뚝함... 연구 대상으로 아주 흥미로운데?'),
      Line(_f, '...그래도 포기 안 할 거야.'),
    ],
  ),
  OrderTemplate(
    id: 's3_2',
    act: 3,
    title: '이음 제단 복구',
    needs: [OrderNeed(Chain.stone, 5, 2)],
    leaves: 100,
    stone: 20,
    request: '이음돌 앞 제단을 고쳐야 해. 바위 정령 둘이 힘을 보태 줘야 해.',
    done: [Line(_f, '여기서 두 종족이 서로의 재료를 하나로 묶었어.')],
  ),
  OrderTemplate(
    id: 's3_3',
    act: 3,
    title: '드워프의 시험',
    speaker: Speaker.dwarf,
    needs: [OrderNeed(Chain.stone, 6, 1)],
    leaves: 125,
    request: '옛날 얘기는 모르겠고. 원석 정령이라면 관심 있지.',
    done: [
      Line(_d, '흠... 진짜군.'),
      Line(_f, '이제 마지막이야. 산맥 정령이랑 화관 정령을 내게 데려와 줘.'),
      Line(_f, '우리 둘의 재료로 첫 융합을 보여줄게!'),
    ],
  ),
];

/// 생성기를 열 때 나오는 장면 (막의 끝).
const Map<Chain, List<Line>> unlockScenes = {
  Chain.flower: [
    Line(_n, '잠들어 있던 꽃밭이 빛을 받아 깨어난다.'),
    Line(_f, '꽃이 피니까 내 힘도 더 돌아오는 것 같아!'),
    Line(_s, '빛나는 꽃가루! 한 병만 채집해도 되겠지?'),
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
  Line(_s, '용광로? 고온 실험이라니, 심장이 뛰는군!'),
  Line(_n, '숲의 이음돌이 다시 빛난다.'),
];

OrderTemplate orderById(String id) =>
    [...storyOrders, ...dailyOrders].firstWhere((t) => t.id == id);
