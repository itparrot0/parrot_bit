# Sort for What?

그릇 사이로 옮겨 같은 것끼리 한 그릇에 모으는 정리 퍼즐 (2026-12-12 시작, 옛 이름 Bloom Sort).
무엇을 정리하는지는 **테마**가 정한다: 수족관의 물고기(기본), 화분의 꽃, 사탕병의 사탕.
하트·골드·아이템·상점·테마 뽑기·광고·결제·설정은 [`packages/feature_puzzle_meta`](../../packages/feature_puzzle_meta/).
처음 기획 프로토타입(브라우저, D=이 게임)은 [`apps/bloom_triple/design/prototype_c_d.html`](../bloom_triple/design/prototype_c_d.html).

## 규칙

- 그릇을 탭해 고르면 맨 위 같은 것들이 들려 올라가고, 다른 그릇을 탭하면 옮긴다 (들어갈 수 있는 만큼 한꺼번에).
- 빈 그릇이나 맨 위가 같은 것인 그릇에만 놓을 수 있다. 같은 것 4개로 찬 그릇은 완성.
- 모든 그릇이 완성되면 스테이지 완성.
- **더 옮길 곳이 없으면 게임 오버**: 테마의 끝 연출이 끝난 뒤 [다시 하기] [홈] 패널. 아이템으로 이어 하기는 없다.
- 아이템: **되돌리기** · **그릇 추가**(빈 그릇 1개, 한 판에 1번). 막히기 전에 쓴다.

## 테마

| id | 이름 | 그릇 · 옮기는 것 | 게임 오버 연출 |
|----|------|------------------|----------------|
| `sea` (기본) | 수족관 | 뚜껑 달린 원통 수족관 · 물고기 7종 (그림 파일) | 물고기가 기울며 색을 잃고 가라앉은 뒤 불이 꺼진다 |
| `garden` | 화분 | 유리 화분 · 꽃 8종 | 위쪽 꽃부터 갈색으로 시들며 고개를 떨구고 화분 밖으로 떨어진다, 꽃잎이 흩날림 |
| `candy` | 사탕 가게 | 뚜껑 달린 병 · 사탕 8종 | 사탕이 납작하게 녹아 바닥으로 내려앉고, 병 밑으로 시럽이 흘러내린다 |

- 그림 파일을 쓰는 테마(수족관)는 `assets/themes/<테마>/` 에 두고 `ThemeArt`(lib/themes/theme_art.dart)로 앱 시작 때 읽는다. 수족관 그릇은 위(뚜껑·수면) / 가운데(물 한 줄, 늘린다) / 아래(수초·모래·받침) 세 조각이라 칸 수가 바뀌어도 쓸 수 있다. 못 읽으면 코드 그림으로 그린다.
- 기본 말고는 테마 뽑기(홈 [테마 뽑기], 상점)로 퍼즐 조각 4개를 모아 연다. 상점에서 연 테마로 바꾼다.
- 테마를 더하려면 `lib/themes/`에 `SortTheme`을 하나 만들고 `sortThemes`에 넣는다 (id는 저장에 남으니 바꾸지 않는다).
  배경, 그릇, 7종 그림(색과 모양이 모두 달라야 한다), 게임 오버 연출(`endPose`, `paintEndingOverlay`)을 정한다.
- 그림은 모두 코드로 그린 임시 그림이다.

## 코드

```
lib/
├── domain/sort.dart       순수 Dart: 규칙(SortGame) · 생성기(generateSort) · 풀이기(solveSort)
├── themes/                테마별 그림과 게임 오버 연출 (sort_theme.dart = 공통 틀과 목록)
├── screens/sort_screen.dart     판 그리기와 탭, 게임 오버 순서 — 바깥 틀은 StageShell
├── strings.dart           게임 문구 · 아이템 정의(가격)
└── main.dart              GameInfo(테마 목록 포함) · 홈 그림
```

## 스테이지 생성

레벨 팩 파일이 없다. 스테이지 번호가 시드라서 **같은 번호는 언제나 같은 판**이다 (`SeededRandom`).
옮길 때마다 지금 배치를 풀 수 있는지 검사한다 (`SortGame.deadEnd`, `solvable`). 옮길 곳은 남았지만 더는 풀 수 없으면 판 아래에 막힘 알림이 뜬다: 되돌리기·그릇 추가로 벗어나거나 [포기]로 게임 오버. 옮길 곳이 아예 없으면 바로 게임 오버.
그릇 배치는 한 줄과 두 줄 가운데 그릇이 더 크게 들어가는 쪽을 고른다 (`SortLayout`, 테마의 `potSpan` 만큼 붙여 놓는다). 막혔을 때는 되돌리기(없으면 그릇 추가) 단추가 커졌다 작아지며 눈길을 끈다 (`StageItem.highlight`).
옮기는 것은 그릇 위로 올라가 옆으로 건너간 뒤 내려앉는다 (`_Flight`, 0.42초, 위에 있는 것부터 차례로).

난이도 (2026-12-13): 스테이지마다 계획(`planFor`: 종류 수 + 단계 쉬움·보통·까다로움·어려움)이 있다. 1~3판은 쉬운 판, 10판마다 어려운 판(위에 "어려운 판" 표시), 그 사이에 쉬어 가는 판. 종류는 3 → 7종으로 는다. 판은 `lib/domain/stage_seeds.dart` 의 씨앗 표(1~200판)로 만든다 — `dart run tool/gen_levels.dart` 가 후보 14개씩을 모의 플레이 40번으로 재서 단계 목표(`targetWinRate`)에 가장 가까운 판을 고른다 (결과는 `tool/levels_report.txt`). 200판 뒤로는 뒤쪽 100판을 되풀이하고 그림만 바뀐다. 계획·목표를 바꾸면 표를 다시 만든다.
1판에서는 처음 두 수를 손가락이 안내한다 (`SortGame.hint`).
빈 그릇은 늘 2개, 그릇 하나에 4개. 무작위로 섞은 뒤 처음부터 완성된 그릇이 없고 풀이기가 푸는 판만 쓴다
(`test/domain/sort_test.dart`가 1~60판을 검사).

## 빌드

`flutter build apk --release --split-per-abi -Pkotlin.incremental=false` (JDK 17, PowerShell에서는 `"-Pkotlin.incremental=false"`).
applicationId `com.itparrot.sortforwhat`, 저장 키 `sortforwhat.save`.
