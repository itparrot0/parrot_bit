# proto_forest_merge (숲 머지 — 프로토타입)

6×8 보드에서 생성기로 재료를 만들고 합쳐 정령을 깨우고, 정령을 보드에 두어 전력을 만들지
주문(요정)이나 연구소 칸으로 보낼지 고르는 숲 테마 프로토타입 (2026-12-20 정령 기획 반영, PRD 마지막 절).

- 기획·규칙: [`docs/prd/proto_forest_merge.md`](../../docs/prd/proto_forest_merge.md)
- **기본값은 폐기다.** 승격 시 `apps/<정식이름>`을 새로 만들고 검증된 코드만
  이식한다 (`docs/03-architecture.md` §6).

## 구조

```
lib/
├── domain/                 순수 Dart. Flutter 없이 테스트된다
│   ├── catalog.dart            체인·생성기·주문·비용·시작 배치 (수치는 여기만 고친다)
│   └── forest_game.dart        보드 규칙: 생성·머지·이동·납품·해금·에너지·저장
├── data/save_repository.dart   core_storage에 JSON 저장
└── ui/
    ├── board_view.dart         보드판 이미지 + 6×8 칸 + 정령 사이 균사 실
    ├── piece_view.dart         조각 그림 (이모지 임시)
    └── game_screen.dart        HUD·주문·드래그 입력·판매·해금
assets/forest/              보드판(board.webp)과 흙 칸 두 장 (소현 제공 이미지)
assets/ui/                  상단 HUD 프레임·에너지/잎사귀/골드 바·메뉴 책·자원 아이콘·융합 메뉴 플라스크·말풍선(숲: 꼬리 왼쪽/오른쪽/없음, 과학자: 실험실 틀+꼬리) (소현 제공, ui/hud.dart)
assets/items/               체인 아이템·생성기 그림 (<체인>_<단계>.png, <체인>_gen.png, 소현 제공 시트에서 추출), 시약 3종(reagent_*.png, 플라스크 색만 바꿈)·연구소 임시 그림(lab.png)
assets/fairy/               보드 위 요정 자세·표정 8종 (소현 제공 시트에서 추출)
assets/cast/                대화 장면 상체 그림: 요정(왼쪽), 미치광이 과학자(오른쪽, 좌우 반전) (소현 제공)
assets/energy/              테마별 에너지 배지(링·불꽃: 숲/용광로/드래곤/실험실)와 테마 색 에너지 바(bar_energy[_empty]_<테마>.png, 원본 게이지·테두리 색상만 바꿈) (소현 제공)
```

보드판 이미지를 바꾸면 `BoardArt`(board_view.dart)의 이미지 크기와 칸 범위만 고친다.

## 웹으로 보기

```sh
flutter build web --release --no-web-resources-cdn
```
