"""꽃 성장 그림(10프레임 한 줄, 아무 색) → Bloom Wave 칸 애니메이션 시트.

사용법 (apps/bloom_wave 에서):
    python tool/anim_convert/convert.py <원본.png> <스킨 id> [출력 폴더=assets/anim] [--top]
필요: Python 3, Pillow, numpy (pip install pillow numpy)

원본 규격: 투명 배경에 프레임 10개가 가로로 떨어져 놓인 한 장.
    기본(화분 옆모습): 화분 바닥선이 같은 높이 — 바닥선·화분 가운데에 맞춰 자른다.
    --top (위에서 본 모습): 잎 십자의 중심이 같은 높이 — 그 중심에 맞춰 자른다.
    1번 = 씨앗, 1~4 = 발아, 4~8 = 물을 줄 때 개화, 8~10 = 완성 후 만개.
꽃잎은 분홍·빨강 계열로 그린다 — 이 색만 골라 회색조로 바꾸고, 게임이 칸 색을 곱한다.

만드는 파일 (docs/anim/README.md 의 규격):
    seed_<스킨>.png             1번 프레임 전체를 회색조로 (씨앗이 칸 색으로 물든다)
    sprout_<스킨>(_light).png   1~4
    bloom_<스킨>(_light).png    4~8
    full_<스킨>(_light).png     8~10
  tint  (<이름>.png)       꽃잎·씨앗 — 회색조, 게임이 칸 색을 곱한다
  light (<이름>_light.png) 흙·잎·줄기·수술 — 원래 색 그대로 위에 얹는다
칸 바탕 타일은 그리지 않는다 (보드 바탕색이 그대로 보인다).
프레임 길이는 assets/anim/anim.json 에 따로 적는다.
"""
import os
import sys

import numpy as np
from PIL import Image

FR = 128   # 프레임 한 변 (px)
ART = 124  # 그림이 차지하는 한 변
PLAN = {   # 시트 → 원본 프레임 번호 (0부터)
    'seed': [0],
    'sprout': [0, 1, 2, 3],
    'bloom': [3, 4, 5, 6, 7],
    'full': [7, 8, 9],
}


def load_frames(path, view='pot'):
    """원본을 프레임 10개로 자른다.
    pot: 화분 가운데·바닥선을 맞춘 정사각형 / top: 위에서 본 그림 — 잎 십자의 공통 중심에 맞춘 정사각형"""
    if view == 'top':
        return _load_top(path)
    a = np.array(Image.open(path).convert('RGBA'))
    alpha = a[:, :, 3]
    cols = (alpha > 20).any(0)
    runs, s = [], None
    for x, v in enumerate(cols):
        if v and s is None:
            s = x
        if not v and s is not None:
            runs.append((s, x))
            s = None
    if s is not None:
        runs.append((s, len(cols)))
    if len(runs) != 10:
        sys.exit(f'프레임이 10개가 아니다 ({len(runs)}개): 프레임 사이를 투명하게 띄워 주세요')
    rows = np.where((alpha > 20).any(1))[0]
    top, bot = rows.min(), rows.max() + 1
    side = max(bot - top, max(x1 - x0 for x0, x1 in runs)) + 8
    frames = []
    for x0, x1 in runs:
        sub = alpha[bot - 40:bot, x0:x1] > 128
        xs = np.where(sub.any(0))[0]
        cx = x0 + (xs.min() + xs.max()) / 2
        left = int(round(cx - side / 2))
        top_ = bot + 4 - side
        own = a.copy()
        own[:, :x0, 3] = 0   # 옆 프레임이 섞이지 않게
        own[:, x1:, 3] = 0
        frames.append(Image.fromarray(own).crop((left, top_, left + side, top_ + side)))
    return frames


def _runs(alpha):
    cols = (alpha > 20).any(0)
    runs, s = [], None
    for x, v in enumerate(cols):
        if v and s is None:
            s = x
        if not v and s is not None:
            runs.append((s, x))
            s = None
    if s is not None:
        runs.append((s, len(cols)))
    # 이웃 프레임이 맞닿아 한 덩어리로 잡히면: 가장 넓은 덩어리를 가운데 부근에서 불투명 픽셀이 가장 적은 세로줄로 자른다
    counts = (alpha > 20).sum(0)
    while len(runs) < 10:
        k = max(range(len(runs)), key=lambda j: runs[j][1] - runs[j][0])
        x0, x1 = runs[k]
        lo, hi = x0 + (x1 - x0) // 4, x1 - (x1 - x0) // 4
        cut = lo + int(np.argmin(counts[lo:hi]))
        print(f'맞닿은 프레임 나눔: x {x0}~{x1} 를 {cut} 에서')
        runs[k:k + 1] = [(x0, cut), (cut, x1)]
    if len(runs) != 10:
        sys.exit(f'프레임이 10개가 아니다 ({len(runs)}개): 프레임 사이를 투명하게 띄워 주세요')
    return runs


def _load_top(path):
    """탑뷰: 가로 중심 = 프레임마다 그림 가운데, 세로 중심 = 3~8번(잎 십자가 다 자란 프레임)의 가운데 높이 중앙값.
    꽃이 커지거나 한쪽으로 자라도 잎 십자는 제자리에 있게 한다. 한 변 = 모든 프레임이 들어가는 크기"""
    a = np.array(Image.open(path).convert('RGBA'))
    alpha = a[:, :, 3]
    runs = _runs(alpha)
    boxes = []
    for x0, x1 in runs:
        sub = alpha[:, x0:x1] > 20
        ys = np.where(sub.any(1))[0]
        xs = np.where(sub.any(0))[0]
        boxes.append((x0 + xs.min(), ys.min(), x0 + xs.max() + 1, ys.max() + 1))
    cy = float(np.median([(b[1] + b[3]) / 2 for b in boxes[2:8]]))
    half = 0.0
    for (l, t, r, b) in boxes:
        cx = (l + r) / 2
        half = max(half, cx - l, r - cx, cy - t, b - cy)
    side = int(np.ceil(half * 2)) + 8
    frames = []
    for (x0, x1), (l, t, r, b) in zip(runs, boxes):
        cx = (l + r) / 2
        left = int(round(cx - side / 2))
        top_ = int(round(cy - side / 2))
        own = a.copy()
        own[:, :x0, 3] = 0
        own[:, x1:, 3] = 0
        frames.append(Image.fromarray(own).crop((left, top_, left + side, top_ + side)))
    return frames


def petal_weight(rgb):
    """분홍·빨강 꽃잎일수록 1. 갈색 흙·씨앗, 초록 잎, 노란 수술은 0"""
    r, g, b = [rgb[:, :, i] / 255.0 for i in range(3)]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    d = mx - mn + 1e-9
    hue = np.where(mx == r, ((g - b) / d) % 6,
                   np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = d / (mx + 1e-9)
    dist = np.minimum(np.abs(hue - 345), 360 - np.abs(hue - 345))  # 345° 분홍에서 떨어진 각도
    w = np.clip((45 - dist) / 20, 0, 1)
    w *= np.clip((sat - 0.15) / 0.15, 0, 1)
    w *= np.clip((mx - 0.35) / 0.15, 0, 1)  # 어두운 갈색 제외
    return w


def _red_hue(rgb):
    """색조만 보고 분홍·빨강(315~15°)일수록 1. 채도가 아주 낮으면 0"""
    r, g, b = [rgb[:, :, i] / 255.0 for i in range(3)]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    d = mx - mn + 1e-9
    hue = np.where(mx == r, ((g - b) / d) % 6,
                   np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    dist = np.minimum(np.abs(hue - 345), 360 - np.abs(hue - 345))
    return np.clip((30 - dist) / 10, 0, 1) * np.clip((d / (mx + 1e-9) - 0.08) / 0.1, 0, 1)


def split(img, whole_tint):
    a = np.array(img.resize((ART, ART), Image.LANCZOS)).astype(float)
    rgb, al = a[:, :, :3], a[:, :, 3] / 255.0
    w = np.ones(al.shape) if whole_tint else petal_weight(rgb)
    lum = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]) / 255.0
    sel = lum[(w > 0.6) & (al > 0.5)]
    # 가장 밝은 쪽(상위 5~8%)이 흰색 = 칸 색 그대로가 되게 늘린다. 그늘은 어두운 칸 색
    ref = np.percentile(sel, 95 if whole_tint else 92) if sel.size > 20 else 1.0
    gray = np.clip(lum / ref, 0, 1) ** 0.9 * 255
    tint = np.zeros((FR, FR, 4))
    light = np.zeros((FR, FR, 4))
    o = (FR - ART) // 2
    sl = (slice(o, o + ART), slice(o, o + ART))
    for c in range(3):
        tint[sl + (c,)] = gray
    tint[sl + (3,)] = al * w * 255
    # 꽃잎으로 분류되지 않고 light 에 남은 붉은 계열(꽃잎 홈 선, 테두리 번짐)은 무채색으로 —
    # 그대로 두면 칸 색이 흰색·회색·검정일 때 가는 붉은 선으로 보인다
    red = 0 if whole_tint else _red_hue(rgb)
    gray_rgb = lum[:, :, None] * 255
    light[sl + (slice(0, 3),)] = rgb * (1 - red[:, :, None] if not whole_tint else 1) + \
        (gray_rgb * red[:, :, None] if not whole_tint else 0)
    light[sl + (3,)] = al * (1 - w) * 255
    return (Image.fromarray(tint.clip(0, 255).astype('uint8')),
            Image.fromarray(light.clip(0, 255).astype('uint8')))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    view = 'top' if '--top' in sys.argv else 'pot'
    if len(args) < 2:
        sys.exit(__doc__)
    src, skin = args[0], args[1]
    out = args[2] if len(args) > 2 else os.path.join('assets', 'anim')
    frames = load_frames(src, view)
    for stage, idx in PLAN.items():
        name = f'{stage}_{skin}'
        T = Image.new('RGBA', (FR * len(idx), FR))
        L = Image.new('RGBA', (FR * len(idx), FR))
        for k, i in enumerate(idx):
            t, l = split(frames[i], whole_tint=(i == 0))
            T.paste(t, (k * FR, 0))
            L.paste(l, (k * FR, 0))
        T.save(os.path.join(out, name + '.png'), optimize=True)
        lp = os.path.join(out, name + '_light.png')
        if np.array(L)[:, :, 3].max() > 0:
            L.save(lp, optimize=True)
        elif os.path.exists(lp):
            os.remove(lp)
        print(f'{name}: {len(idx)} 프레임')


if __name__ == '__main__':
    main()
