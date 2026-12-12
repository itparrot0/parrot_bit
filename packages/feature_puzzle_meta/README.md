# feature_puzzle_meta

캐주얼 퍼즐 앱의 **메타 게임**: 하트·골드·아이템·상점·광고·결제·설정·저장, 그리고 홈과 스테이지 화면 틀.
bloom_wave(보류, 2026-12-12)에서 게임과 상관없는 부분을 꺼내 `bloom_triple` · `sort_for_what`가 함께 쓴다.
도메인(재화·하트)을 알기 때문에 `core_*`가 아니라 `feature_*` 패키지다 (docs/04-package-boundaries.md).

## 앱이 넘기는 것

```dart
const info = GameInfo(name: 'Bloom X', saveKey: 'bloomx.save', items: [...], ko: {...}, en: {...});
Future<void> main() => runPuzzleApp(info: info, adUnits: AdUnits.test, home: HomeScreen(stageBuilder: ...));
```

- `ItemDef`: 아이템 id·아이콘·골드 가격·묶음 개수·처음 개수. 문구 키는 `item_<id>`, `itemInfo_<id>`.
- 게임 문구: `title`, `subtitle`, `status`, `failTitle`, `failSub` 등. 패키지 문구와 키가 같으면 앱 쪽이 이긴다.
- 테마(선택): `GameInfo.skins`(`SkinDef` 목록, 기본 1개 + 뽑기용)와 `skinArt`(카드 그림). 넘기면 홈에 [테마 뽑기],
  상점에 테마 칸이 생긴다. 지금 쓰는 테마는 `MetaServices.skin`. 뽑기 규칙은 `lib/src/economy/gacha.dart`
  (100골드, 조각마다 같은 확률, 중복은 10골드 반환, 광고 보면 하루 1번 무료 기회). bloom_wave에서 옮겨 왔다.
- 스테이지 화면은 `StageShell`로 감싼다: 판(`board`), 아이템(`StageItem`: 지금 쓸 수 있나 + 쓰면 할 일),
  `onRestart`, 다음 스테이지 빌더, 위 줄 상태 문구, 실패 뒤 이어 하기를 허락할 아이템(`rescueItems`).
  게임은 `StageShellState.clear()` / `fail(titleKey, subKey, delayMs:)`로 끝을 알린다 (delayMs = 끝 연출 시간).
  테마 배경(`background`)과 글자색(`textColor`, `softTextColor`)도 넘길 수 있다.

## 흐름 (StageShell)

- 화면이 열리면 하트 1개를 쓰고, 완성하면 돌려받는다 (실패·그만두기는 1개를 잃는다). 하트가 없으면 하트 패널.
- 완성: 골드 10~30 → 완성 패널 [다음 스테이지] [홈] → 전면 광고(광고 제거 구매자는 없음) → 이동.
- 실패: [다시 하기](하트 1개) [홈], `rescueItems`가 있으면 "아이템으로 이어 하기".
- 아이템: 남아 있으면 바로 쓰고 1개 줄인다. 다 썼으면 골드로 사는 패널 (상점에서도 산다).
- 배너 광고는 스테이지 화면 맨 아래에만 (광고 제거 구매자·디버그 판은 없음).

## 조절 지점

| 무엇 | 파일 |
|------|------|
| 하트 최대·회복 시간·골드 충전 가격·광고 충전 | `lib/src/economy/lives.dart` |
| 완성 골드 범위 | `lib/src/economy/gold.dart` |
| 골드 인앱 상품 | `lib/src/economy/gold_packs.dart` |
| 광고 주기·배너 자리 높이 | `lib/src/platform/ads.dart` (`AdConfig`) |
| 꽃 아이콘 8종 (임시 그림) | `lib/src/ui/flower_icon.dart` |
| 테마 뽑기 가격·반환·무료 기회 | `lib/src/economy/gacha.dart` |

## 출시 전

AdMob 실제 광고 단위(`AdUnits`)와 각 앱 AndroidManifest의 APPLICATION_ID, Play Console 상품
(`remove_ads`, `gold_500`, `gold_1100`, `gold_3000`, `gold_6500`), 앱별 업로드 키(`android/key.properties`).
