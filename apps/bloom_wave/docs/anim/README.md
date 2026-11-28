# 칸 애니메이션 에셋 (디자이너용) — 파일 위치 `assets/anim/`

게임 보드의 칸 하나하나가 이 그림으로 그려진다. **파일을 같은 이름으로 덮어쓰기만 하면 게임에 바로 적용된다** (코드 수정 없음).
지금 들어 있는 파일은 코드로 만든 임시 견본이다. 색을 입혀 재생한 모습: [cell_anim_preview.gif](cell_anim_preview.gif).

## 파일

| 파일 | 내용 | 프레임 |
|---|---|---|
| `seed.png` | 씨앗 칸 (정지) | 1 |
| `sprout.png` (+ `sprout_light.png`) | 발아: 씨앗 → 싹. **마지막 프레임 = 싹 칸 정지 모습** | 자유 (지금 8) |
| `bloom_<스킨>.png` (+ `_light.png`) | 개화: 싹 → 꽃. 스킨마다 한 벌. **마지막 프레임 = 꽃 칸 정지 모습** | 자유 (지금 8) |
| `full_<스킨>.png` (+ `_light.png`) | 완성 마무리 연출의 개화 → 만개. 스킨마다 한 벌. **첫 프레임 = 개화 정지 모습, 마지막 프레임 = 만개 모습** | 자유 (지금 10) |
| `seed_<스킨>.png`, `sprout_<스킨>.png` (+ `_light.png`) | 그 스킨 전용 씨앗·발아 (선택). 없으면 공용 `seed`·`sprout` 을 쓴다 | 자유 |
| `anim.json` | 시트별 한 프레임 길이(ms) | |

스킨 id: `basic`(기본 꽃) · `daisy`(데이지) · `tulip`(튤립) · `sakura`(벚꽃) · `sunflower`(해바라기) · `clover`(네잎클로버) · `rose`(장미).
`bloom_<스킨>` 의 시간은 `anim.json` 에 그 이름이 없으면 `"bloom"` 값을 쓴다 (`sprout_<스킨>` → `"sprout"`, `full_<스킨>` → `"full"` 도 같다).
파일이 없는 시트는 코드 견본으로 대신 그린다.

## 성장 그림 한 장으로 만들기 (튤립·장미, 2026-11-23)

> 새로 그릴 때의 크기·비율·색 규격: **[ART_SPEC_topview.md](ART_SPEC_topview.md)** (비율 가이드 [art_template_topview.png](art_template_topview.png))

꽃이 자라는 그림 **10프레임 한 줄**(투명 배경, 꽃잎은 분홍·빨강)을 주면 변환기가 네 시트로 나눈다.
원본은 `tool/anim_convert/src/` 에 둔다. 지금 쓰는 그림은 **위에서 내려다본 모습(탑뷰)**, ART_SPEC_topview.md 규격으로 다시 그린 `*_art.png` 다 (2026-11-23).

```
# 지금 에셋을 다시 만드는 명령 (Pillow·numpy 필요)
python tool/anim_convert/convert.py tool/anim_convert/src/tulip_art.png tulip --top
python tool/anim_convert/convert.py tool/anim_convert/src/rose_art.png rose --top
python tool/anim_convert/convert.py tool/anim_convert/src/tulip_art.png basic --top
```

- `--top`: 탑뷰 그림. 3~8번 프레임의 잎 십자 중심 높이에 모든 프레임을 맞춘다 (꽃이 커져도 잎은 제자리).
- `--top` 없이: 화분 옆모습 그림. 화분 바닥선·화분 가운데에 맞춘다.

| 원본 프레임 | 시트 | 쓰임 |
|---|---|---|
| 1 | `seed_<스킨>` | 씨앗 칸 (씨앗 전체가 칸 색으로 물든다) |
| 1~4 | `sprout_<스킨>` | 발아. 4번 = 발아 칸 정지 모습 |
| 4~8 | `bloom_<스킨>` | 물을 줄 때 개화. 8번 = 개화 칸 정지 모습 |
| 8~10 | `full_<스킨>` | 완성 후 Full Bloom 전에 물결치듯 만개 |

- 꽃잎(분홍 계열 픽셀)만 회색조로 바꿔 tint 레이어에 넣는다 → 스테이지 색으로 핀다. 잎·줄기·노란 수술(옆모습이면 흙도)은 원래 색 그대로 light 레이어.
- 칸 바탕 타일은 그리지 않는다 — 보드 바탕색(`C.boardBg`, 중간 밝기 회색)이 그대로 보인다.
- 프레임 길이는 `anim.json` 에 직접 적는다 (지금 튤립·장미: 발아 4×60ms, 개화 5×70ms, 만개 3×60ms).
- `tool/anim_export_test.dart` 는 `seed_<스킨>.png` 가 있는 스킨을 덮어쓰지 않는다.
- **기본 스킨(`basic`)은 전용 그림이 올 때까지 튤립 그림을 쓴다** (위 세 번째 명령). 튤립 원본을 고치면 이 줄도 다시 돌린다.

## 그리는 법

- **한 프레임 = 정사각형 한 칸** (권장 128×128). 프레임을 **가로로 이어 붙인** 한 장 → 프레임 수 = 가로 ÷ 세로.
- 칸 바탕(타일)까지 프레임 안에 그린다. 프레임 바깥은 잘리므로 튀어나오는 연출도 정사각형 안에서.
- 레이어 두 장:
  - **기본 파일(tint)** — **회색조로 그린다.** 게임이 칸 색을 곱한다: 흰색 = 칸 색 그대로, 50% 회색 = 절반 밝기, 검정 = 검정. 레벨마다 색이 달라 색을 넣어 그리면 안 된다.
  - **`_light` 파일(선택)** — 색을 입히지 않고 그대로 위에 얹는다. 반투명 흰색 하이라이트, 꽃 모양, 반짝임 등 칸 색보다 밝아야 하는 부분. (색을 넣으면 그 색 그대로 보인다)
  - 두 장의 크기·프레임 수가 같아야 한다.
- 투명(알파)을 쓸 수 있다. 프레임 사이 크기가 바뀌지 않게, 같은 자리에 맞춰 그린다.

## 시간 규칙

- 재생 길이 = 프레임 수 × frameMs. **360ms 이하**(기본 속도 틱의 80%)를 지킨다. x2 속도 예산은 240ms라 짧을수록 좋다. 지금 견본: 8 × 32ms = 256ms.
- 한 틱에 링 전체(수십 칸)가 조금씩 시차(칸당 최대 40ms)를 두고 동시에 재생된다.
- 끝나면 마지막 프레임에 머문다. 반복(loop)하지 않는다.

## 확인

```
flutter test test/ui/cell_sprites_test.dart          # 파일 규격 확인
flutter test tool/anim_export_test.dart --dart-define=ONLY_PREVIEW=true
                                                     # 지금 PNG 로 docs/anim/cell_anim_preview.gif 다시 만들기
```
`flutter test tool/anim_export_test.dart` (ONLY_PREVIEW 없이)는 **코드 견본으로 PNG 를 덮어쓴다** — 디자이너 파일을 넣은 뒤에는 쓰지 말 것.
