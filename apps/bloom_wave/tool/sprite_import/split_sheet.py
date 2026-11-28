#!/usr/bin/env python3
"""받아온 꽃 스프라이트 시트(10열 또는 9열 × 4행, 투명 배경)를 게임용 두 레이어로 나눈다.

  python3 tool/sprite_import/split_sheet.py            # 다섯 스킨 모두
  python3 tool/sprite_import/split_sheet.py tulip      # 하나만
  python3 tool/sprite_import/split_sheet.py --check    # 색을 입힌 확인용 그림도 만든다

입력  design/skins/source/<스킨>.webp
출력  design/skins/<스킨>_base.png  색을 입히지 않는 부분 (꽃잎 자리는 어두운 회색)
      design/skins/<스킨>_tint.png  꽃잎만 회색조 — 게임이 칸 색을 곱해 base 위에 얹는다

필요한 것: Python 3, Pillow, numpy.  규격과 스킨별 설정은 design/skins/README.md.
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SKINS_DIR = os.path.normpath(os.path.join(HERE, '..', '..', 'design', 'skins'))

FRAME = 160            # 출력 프레임 한 변 (칸의 1.5배)
ANCHOR = (80, 122)     # 프레임 안에서 식물 밑동이 오는 자리
COLS, ROWS = 10, 4     # 열 수는 스킨 설정의 cols 로 바꿀 수 있다 (코스모스는 9열 = 36프레임)
LAST_WIDTH = 126       # 마지막 프레임(꽃송이)의 너비 = 칸(106.7)의 1.18배

# tint_from: 이 프레임(0부터)부터 꽃잎을 찾는다. 그 앞은 씨앗·떡잎·초록 봉오리라 색을 입히지 않는다
# sprout_end: 발아가 끝나는 프레임(0부터) = 개화의 첫 프레임. 앱이 이 값을 쓴다
# punch_white: 줄기 사이 빈 곳이 투명이 아니라 흰색으로 칠해진 시트에서 그 흰색을 투명하게 뚫는다 (흰 꽃잎이 있는 시트에는 쓰지 않는다)
SKINS = {
    'lily': dict(tint_from=8, sprout_end=9, petals='not_green'),
    'tulip': dict(tint_from=14, sprout_end=14, petals='yellow'),
    'forgetmenot': dict(tint_from=7, sprout_end=9, petals='blue'),
    'camellia': dict(tint_from=7, sprout_end=9, petals='red'),
    'cosmos': dict(tint_from=6, sprout_end=8, petals='pink', cols=9, punch_white=True),
}


def split(name, check=False):
    cfg = SKINS[name]
    COLS = cfg.get('cols', 10)
    raw = Image.open(os.path.join(SKINS_DIR, 'source', name + '.webp'))
    if raw.mode != 'RGBA':
        sys.exit(f'{name}: 투명 배경(RGBA)이 아니다. 체크무늬가 그려진 그림은 쓸 수 없다')
    arr = np.asarray(raw).astype(float) / 255
    im, alpha = arr[..., :3], arr[..., 3]
    if cfg.get('punch_white'):
        alpha = np.where((im.min(-1) > .9) & (im.max(-1) - im.min(-1) < .06), 0, alpha)
    fg = alpha > .24
    h, w = fg.shape

    def cuts(profile, n, size):
        out = [0]
        for k in range(1, n):
            g = int(size * k / n)
            out.append(g - 30 + int(np.argmin(profile[g - 30:g + 30])))
        return out + [size]

    ycuts, xcuts = cuts(fg.sum(1), ROWS, h), cuts(fg.sum(0), COLS, w)
    touching = [int(fg[y].sum()) for y in ycuts[1:-1]] + [int(fg[:, x].sum()) for x in xcuts[1:-1]]
    if any(touching):
        print(f'  경고: 프레임 사이가 붙어 있다 (경계선 위의 픽셀 수 {touching})')

    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    mx, mn = im.max(-1), im.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    lum = .3 * r + .59 * g + .11 * b

    # 꽃잎 찾기와 회색값
    if cfg['petals'] == 'not_green':      # 흰색~분홍 꽃잎: 초록(잎)과 노랑(꽃술)이 아닌 것
        green = (hue > 58) & (hue < 175) & (sat > .15)
        yellow = (hue >= 20) & (hue <= 58) & (sat > .3)
        petal, gray, normalize = fg & ~green & ~yellow, np.clip(mx * (1 - .38 * sat), 0, 1), False
    elif cfg['petals'] == 'yellow':       # 노랑~주황 꽃잎
        petal, gray, normalize = fg & (hue >= 14) & (hue <= 62) & (sat > .28) & (mx > .35), lum, True
    elif cfg['petals'] == 'red':          # 빨강 꽃잎 (주황·노랑 꽃술은 남긴다)
        petal, gray, normalize = fg & ((hue <= 13) | (hue >= 330)) & (sat > .3), mx * (1 - .25 * sat), True
    elif cfg['petals'] == 'pink':         # 분홍~자홍 꽃잎 (노란 꽃술은 남긴다)
        petal, gray, normalize = fg & ((hue >= 290) | (hue <= 4)) & (sat > .1), mx * (1 - .3 * sat), True
    else:                                 # 파랑~보라 꽃잎
        petal, gray, normalize = fg & (hue >= 180) & (hue <= 310) & (sat > .1), mx * (1 - .25 * sat), True

    frames = []
    for ri in range(ROWS):
        for ci in range(COLS):
            y0, y1, x0, x1 = ycuts[ri], ycuts[ri + 1], xcuts[ci], xcuts[ci + 1]
            m = fg[y0:y1, x0:x1]
            ys, xs = np.where(m.sum(1) > 0)[0], np.where(m.sum(0) > 0)[0]
            ty, by, lx, rx = y0 + ys[0], y0 + ys[-1], x0 + xs[0], x0 + xs[-1]
            # 밑동 = 맨 아래 네 줄의 가운데. 씨앗 세 장과 밑동이 한쪽으로 치우친 장은 그림 가운데
            bx = np.where(fg[by - 3:by + 1, lx:rx + 1].sum(0) > 0)[0]
            ax = lx + (bx[0] + bx[-1]) / 2
            if len(frames) < 3 or abs(ax - (lx + rx) / 2) > 14:
                ax = (lx + rx) / 2
            frames.append((lx, rx, ty, by, ax, y0, y1, x0, x1))

    if normalize:  # 꽃잎의 밝은 쪽(92%)이 흰색이 되게 맞춘다
        area = np.zeros_like(fg)
        for f in frames[cfg['tint_from']:]:
            area[f[5]:f[6], f[7]:f[8]] = True
        gray = np.clip(gray / np.percentile(gray[petal & area], 92), 0, 1)

    scale = LAST_WIDTH / (frames[-1][1] - frames[-1][0] + 1)
    base = Image.new('RGBA', (FRAME * COLS, FRAME * ROWS))
    tint = Image.new('RGBA', (FRAME * COLS, FRAME * ROWS))

    def resized(rgb, a):
        pre = np.dstack([rgb * a[..., None], a[..., None]])
        pil = Image.fromarray((pre * 255).astype('uint8'), 'RGBa')
        size = (max(1, round(pre.shape[1] * scale)), max(1, round(pre.shape[0] * scale)))
        return pil.resize(size, Image.HAMMING).convert('RGBA')

    for i, (lx, rx, ty, by, ax, y0, y1, x0, x1) in enumerate(frames):
        lx, rx, ty, by2 = max(lx - 2, x0), min(rx + 3, x1), max(ty - 2, y0), min(by + 3, y1)
        rgb, al, gy = im[ty:by2, lx:rx], alpha[ty:by2, lx:rx], gray[ty:by2, lx:rx]
        t = petal[ty:by2, lx:rx].copy()
        if i < cfg['tint_from']:
            t[:] = False
        under = rgb.copy()
        under[t] = (gy[t] * .42)[:, None] * np.array([1, .96, .96])   # 꽃잎 자리: 경계가 비치지 않게 어두운 회색
        pb, pt = resized(under, al), resized(np.dstack([gy, gy, gy]), al * t)
        ci, ri = i % COLS, i // COLS
        ox = ci * FRAME + ANCHOR[0] - round((ax - lx) * scale)
        oy = ri * FRAME + ANCHOR[1] - round((by + 1 - ty) * scale)
        if oy < ri * FRAME or ox < ci * FRAME or ox + pb.width > (ci + 1) * FRAME:
            print(f'  경고: {i + 1}번 프레임이 {FRAME}px 프레임을 넘친다')
        base.alpha_composite(pb, (max(ox, 0), max(oy, 0)))
        tint.alpha_composite(pt, (max(ox, 0), max(oy, 0)))

    base.save(os.path.join(SKINS_DIR, name + '_base.png'))
    tint.save(os.path.join(SKINS_DIR, name + '_tint.png'))
    print(f'{name}: {w}×{h} → {base.width}×{base.height}, 축소 {scale:.3f}, 발아 1~{cfg["sprout_end"] + 1} · 개화 {cfg["sprout_end"] + 1}~{COLS * ROWS}')

    if check:  # 빨강·파랑을 입혀 흙색 위에 올린 그림
        t = np.asarray(tint).astype(float) / 255
        rows = []
        for col in [(229, 72, 77), (62, 155, 219)]:
            o = Image.new('RGBA', base.size, (59, 44, 35, 255))
            o.alpha_composite(base)
            tinted = np.dstack([t[..., :3] * (np.array(col) / 255), t[..., 3:]])
            o.alpha_composite(Image.fromarray((tinted * 255).astype('uint8'), 'RGBA'))
            rows.append(o.convert('RGB'))
        sheet = Image.new('RGB', (base.width, base.height * 2))
        sheet.paste(rows[0], (0, 0))
        sheet.paste(rows[1], (0, base.height))
        sheet.save(os.path.join(SKINS_DIR, name + '_check.png'))


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    for skin in args or SKINS:
        if skin not in SKINS:
            sys.exit(f'모르는 스킨: {skin} (가능: {", ".join(SKINS)})')
        split(skin, check='--check' in sys.argv)
