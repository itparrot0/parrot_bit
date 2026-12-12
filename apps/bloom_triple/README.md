# Bloom Triple

겹겹이 쌓인 꽃 타일을 바구니로 집어, 같은 꽃 세 송이씩 꽃다발로 모으는 퍼즐 (2026-12-12 시작).
bloom_wave를 보류하고 만든 새 게임 두 개 중 하나 (다른 하나는 `apps/sort_for_what`).
하트·골드·아이템·상점·광고·결제·설정은 [`packages/feature_puzzle_meta`](../../packages/feature_puzzle_meta/).
처음 기획 프로토타입(브라우저, C=이 게임 · D=sort_for_what)은 [`design/prototype_c_d.html`](design/prototype_c_d.html).

## 규칙

- 위 겹 타일에 조금이라도 덮이지 않은(밝은) 타일만 집을 수 있다. 집은 타일은 바구니 7칸으로 간다.
- 바구니에서 같은 꽃이 3개 모이면 꽃다발로 사라진다. 7칸이 다 차면 실패, 꽃을 다 모으면 완성.
- 아이템: **되돌리기**(마지막 집기 취소) · **꺼내기**(바구니 앞 3개를 위 줄로) · **섞기**(화단 꽃 섞기).
  실패 뒤 되돌리기·꺼내기로 이어 할 수 있다.

## 코드

```
lib/
├── domain/triple.dart     순수 Dart: 규칙(TripleGame) · 생성기(generateTriple) · 풀이기(solveTriple)
├── screens/triple_screen.dart   판 그리기(화단·꺼낸 줄·바구니)와 탭 — 바깥 틀은 StageShell
├── strings.dart           게임 문구 · 아이템 정의(가격)
└── main.dart              GameInfo · 홈 그림
```

## 스테이지 생성

레벨 팩 파일이 없다. 스테이지 번호가 시드라서 **같은 번호는 언제나 같은 판**이다 (`SeededRandom`, 웹에서도 같다).
난이도는 `paramsFor(stage)`: 처음 10판은 표, 그 뒤는 겹 3~5 · 꽃 6~8종 · 섞는 폭이 돌아가며 오르내리고 5판마다 쉬어 간다.
생성기는 늘 풀리는 배치를 만든 뒤 일부를 섞고, 풀이기로 바구니 7칸 안에서 풀리는지 확인한다
(`test/domain/triple_test.dart`가 1~60판을 검사).

## 빌드

`flutter build apk --release --split-per-abi -Pkotlin.incremental=false` (JDK 17). applicationId `com.itparrot.bloomtriple`.
