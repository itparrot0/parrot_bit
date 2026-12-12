# Bloom Sort

화분 사이로 꽃을 옮겨 같은 꽃끼리 한 화분에 모으는 퍼즐 (2026-12-12 시작).
bloom_wave를 보류하고 만든 새 게임 두 개 중 하나 (다른 하나는 `apps/bloom_triple`).
하트·골드·아이템·상점·광고·결제·설정은 [`packages/feature_puzzle_meta`](../../packages/feature_puzzle_meta/).
처음 기획 프로토타입(브라우저, D=이 게임)은 [`apps/bloom_triple/design/prototype_c_d.html`](../bloom_triple/design/prototype_c_d.html).

## 규칙

- 화분을 탭해 고르면 맨 위 같은 꽃들이 들려 올라가고, 다른 화분을 탭하면 옮긴다 (들어갈 수 있는 만큼 한꺼번에).
- 빈 화분이나 맨 위가 같은 꽃인 화분에만 놓을 수 있다. 같은 꽃 4송이로 찬 화분은 완성.
- 꽃이 든 화분이 모두 완성되면 스테이지 완성. 옮길 곳이 없으면 실패.
- 아이템: **되돌리기** · **화분 추가**(빈 화분 1개, 한 판에 1번). 실패 뒤 둘 다로 이어 할 수 있다.

## 코드

```
lib/
├── domain/sort.dart       순수 Dart: 규칙(SortGame) · 생성기(generateSort) · 풀이기(solveSort)
├── screens/sort_screen.dart     화분·꽃 그리기와 탭 — 바깥 틀은 StageShell
├── strings.dart           게임 문구 · 아이템 정의(가격)
└── main.dart              GameInfo · 홈 그림
```

## 스테이지 생성

레벨 팩 파일이 없다. 스테이지 번호가 시드라서 **같은 번호는 언제나 같은 판**이다 (`SeededRandom`).
꽃 종류 수는 `colorsFor(stage)`: 3 → 8종, 21판부터는 7·8종이 번갈아 나오고 5판마다 6종으로 쉬어 간다.
빈 화분은 늘 2개, 화분 하나에 4송이. 꽃을 무작위로 섞은 뒤 처음부터 완성된 화분이 없고 풀이기가 푸는 판만 쓴다
(`test/domain/sort_test.dart`가 1~60판을 검사).

## 빌드

`flutter build apk --release --split-per-abi -Pkotlin.incremental=false` (JDK 17). applicationId `com.itparrot.bloomsort`.
