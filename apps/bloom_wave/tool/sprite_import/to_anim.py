"""design/skins 의 나눈 시트(base · tint, 160px 10×4) → 앱이 읽는 assets/anim/ 시트 (2026-11-29).

    python tool/sprite_import/to_anim.py            # 세 스킨 모두, assets/anim/ 을 새로 채운다

스킨마다 네 시트를 만든다. 한 프레임 = 160×160, 가로로 이어 붙인다.
  seed_<id>   1번 프레임 (씨앗)
  sprout_<id> 1번 ~ 발아 끝 프레임
  bloom_<id>  발아 끝 ~ 35번 (최대 18장으로 솎는다 — 540ms 예산, 텍스처 가로 4096 이하)
  full_<id>   35번 ~ 40번 (완성 마무리 연출의 만개). 동백은 개화 ~31번, 만개 31~36번
<sheet>.png 는 tint(칸 색을 곱한다), <sheet>_under.png 는 base(색 없이 tint 아래에 먼저 그린다).
anim.json 의 프레임 길이는 각 시트가 틱 예산(540ms) 안에 끝나게 정한다. 만개만 60ms.
assets/anim/ 의 다른 png 는 지운다 (예전 스킨).
"""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.normpath(os.path.join(HERE, '..', '..'))
SRC = os.path.join(APP, 'design', 'skins')
OUT = os.path.join(APP, 'assets', 'anim')
FR, COLS = 160, 10
BUDGET = 400  # 기본 틱 500ms 의 80% (2026-11-29: 360 → 540 → 400, 0.5초에 한 칸)
MAX_BLOOM = 18
FULL_FROM = 34  # 0부터: 35번 프레임

# sprout_end: 발아의 마지막 = 개화의 첫 프레임 (0부터, split_sheet.py 와 같은 값). skip: 빼는 프레임 (0부터)
# full: 만개 구간 (0부터, 끝 제외). 없으면 FULL_FROM ~ 40번. 개화는 만개의 첫 프레임까지
SKINS = {
    'tulip': dict(sprout_end=14, skip={19}),  # 20번: 꽃이 한 번 크게 벌어졌다 오므라드는 장
    'lily': dict(sprout_end=9, skip=set()),
    'forgetmenot': dict(sprout_end=9, skip=set()),
    # 동백 (2026-11-29): 31번에 다 피고 38~39번은 송이가 작아져 만개를 31~36번으로
    'camellia': dict(sprout_end=9, skip=set(), full=(30, 36)),
}


def frame(img, k):
    x, y = (k % COLS) * FR, (k // COLS) * FR
    return img.crop((x, y, x + FR, y + FR))


def thin(idx, n):
    """처음과 끝을 지키며 고르게 n 장으로 솎는다"""
    if len(idx) <= n:
        return idx
    return [idx[round(i * (len(idx) - 1) / (n - 1))] for i in range(n)]


def strip(img, idx):
    s = Image.new('RGBA', (FR * len(idx), FR))
    for j, k in enumerate(idx):
        s.paste(frame(img, k), (j * FR, 0))
    return s


def main():
    written, manifest = set(), {}
    for sid, cfg in SKINS.items():
        base = Image.open(os.path.join(SRC, sid + '_base.png')).convert('RGBA')
        tint = Image.open(os.path.join(SRC, sid + '_tint.png')).convert('RGBA')
        se = cfg['sprout_end']
        f0, f1 = cfg.get('full', (FULL_FROM, 40))
        bloom = thin([k for k in range(se, f0 + 1) if k not in cfg['skip']], MAX_BLOOM)
        plan = {
            'seed': [0],
            'sprout': list(range(0, se + 1)),
            'bloom': bloom,
            'full': list(range(f0, f1)),
        }
        for stage, idx in plan.items():
            name = f'{stage}_{sid}'
            strip(tint, idx).save(os.path.join(OUT, name + '.png'), optimize=True)
            strip(base, idx).save(os.path.join(OUT, name + '_under.png'), optimize=True)
            written |= {name + '.png', name + '_under.png'}
            if stage in ('sprout', 'bloom'):
                manifest[name] = {'frameMs': BUDGET // len(idx)}
            elif stage == 'full':
                manifest[name] = {'frameMs': 60}
            print(f'{name}: {len(idx)} frames {[k + 1 for k in idx]}')
    for f in os.listdir(OUT):
        if f.endswith('.png') and f not in written:
            os.remove(os.path.join(OUT, f))
            print('removed', f)
    with open(os.path.join(OUT, 'anim.json'), 'w', encoding='utf-8') as fp:
        json.dump(manifest, fp, indent=2)
        fp.write('\n')


if __name__ == '__main__':
    sys.exit(main())
