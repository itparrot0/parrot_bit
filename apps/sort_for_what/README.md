# Sort for What?

그릇 사이로 옮겨 같은 것끼리 한 그릇에 모으는 정리 퍼즐 (2026-12-12 시작, 옛 이름 Bloom Sort).
무엇을 정리하는지는 **테마**가 정한다: 화분의 꽃(기본), 사탕병의 사탕, 유리관의 바다 친구.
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
| `garden` (기본) | 화분 | 유리 화분 · 꽃 8종 | 위쪽 꽃부터 갈색으로 시들며 고개를 떨구고 화분 밖으로 떨어진다, 꽃잎이 흩날림 |
| `candy` | 사탕 가게 | 뚜껑 달린 병 · 사탕 8종 | 사탕이 납작하게 녹아 바닥으로 내려앉고, 병 밑으로 시럽이 흘러내린다 |
| `sea` | 바닷속 | 물이 든 유리관 · 바다 친구 8종 | 관의 물이 빠지고, 친구들이 기울며 빛을 잃은 뒤 바다의 불이 꺼진다 |

- 기본 말고는 테마 뽑기(홈 [테마 뽑기], 상점)로 퍼즐 조각 4개를 모아 연다. 상점에서 연 테마로 바꾼다.
- 테마를 더하려면 `lib/themes/`에 `SortTheme`을 하나 만들고 `sortThemes`에 넣는다 (id는 저장에 남으니 바꾸지 않는다).
  배경, 그릇, 8종 그림(색과 모양이 모두 달라야 한다), 게임 오버 연출(`endPose`, `paintEndingOverlay`)을 정한다.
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
종류 수는 `colorsFor(stage)`: 3 → 8종, 21판부터는 7·8종이 번갈아 나오고 5판마다 6종으로 쉬어 간다.
빈 그릇은 늘 2개, 그릇 하나에 4개. 무작위로 섞은 뒤 처음부터 완성된 그릇이 없고 풀이기가 푸는 판만 쓴다
(`test/domain/sort_test.dart`가 1~60판을 검사).

## 빌드

`flutter build apk --release --split-per-abi -Pkotlin.incremental=false` (JDK 17, PowerShell에서는 `"-Pkotlin.incremental=false"`).
applicationId `com.itparrot.sortforwhat`, 저장 키 `sortforwhat.save`.
