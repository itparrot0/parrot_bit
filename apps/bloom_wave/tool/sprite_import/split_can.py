#!/usr/bin/env python3
"""받아온 물뿌리개 그림(투명 배경, 몸통이 파랑 한 색상)을 색을 입힐 수 있게 세 레이어로 나눈다.

  python3 tool/sprite_import/split_can.py           # design/can/ 에 세 장을 만든다
  python3 tool/sprite_import/split_can.py --check   # 여러 색을 입힌 확인용 그림도 만든다

입력  design/can/source/can.webp
출력  design/can/can_base.png   색을 입히지 않는 부분 (크림색 띠). 몸통 자리는 어두운 회색
      design/can/can_tint.png   몸통·주둥이·손잡이·외곽선을 회색조로 — 게임이 물 색을 곱한다
      design/can/can_light.png  몸통의 밝은 광택을 흰색으로 — 맨 위에 얹는다

필요한 것: Python 3, Pillow, numpy.  규격은 design/can/README.md.
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CAN_DIR = os.path.normpath(os.path.join(HERE, '..', '..', 'design', 'can'))
OUT_W = 320          # 출력 너비. 높이는 원본 비율을 따른다
MID = 55             # 몸통 밝기의 이 백분위수가 "물 색 그대로"가 된다. 그보다 밝으면 광택


def main(check=False):
    raw = Image.open(os.path.join(CAN_DIR, 'source', 'can.webp'))
    if raw.mode != 'RGBA':
        sys.exit('투명 배경(RGBA)이 아니다')
    arr = np.asarray(raw).astype(float) / 255
    fg = arr[..., 3] > .24
    ys, xs = np.where(fg)
    arr = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    im, alpha = arr[..., :3], arr[..., 3]
    # 손잡이 안쪽처럼 그림에 흰색으로 칠해진 빈 곳을 투명하게 뚫는다 (몸통의 광택은 하늘색이라 남는다)
    hole = (im.min(-1) > .93) & (im.max(-1) - im.min(-1) < .05)
    alpha = np.where(hole, 0, alpha)
    fg = alpha > .24

    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    mx, mn = im.max(-1), im.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    body = fg & (hue >= 180) & (hue <= 250) & (sat > .07)     # 파랑~남색: 몸통과 외곽선
    lum = .3 * r + .59 * g + .11 * b
    rel = lum / np.percentile(lum[body], MID)
    gray = np.clip(rel, 0, 1)
    shine = np.clip((rel - 1) / (rel[body].max() - 1), 0, 1) * .6

    h, w = fg.shape
    size = (OUT_W, round(h * OUT_W / w))

    def layer(rgb, a):
        pre = np.dstack([rgb * a[..., None], a[..., None]])
        return Image.fromarray((pre * 255).astype('uint8'), 'RGBa').resize(size, Image.HAMMING).convert('RGBA')

    under = im.copy()
    under[body] = (gray[body] * .4)[:, None]
    one = np.ones_like(im)
    base = layer(under, alpha)
    tint = layer(np.dstack([gray, gray, gray]), alpha * body)
    light = layer(one, alpha * body * shine)
    base.save(os.path.join(CAN_DIR, 'can_base.png'))
    tint.save(os.path.join(CAN_DIR, 'can_tint.png'))
    light.save(os.path.join(CAN_DIR, 'can_light.png'))
    print(f'can: {w}×{h} → {size[0]}×{size[1]}, 몸통이 그림의 {body.sum() / fg.sum():.0%}')

    if check:
        cols = [(229, 72, 77), (245, 217, 10), (70, 167, 88), (62, 155, 219), (142, 78, 198), (241, 156, 187)]
        sheet = Image.new('RGBA', (size[0] * 3 + 40, size[1] * 2 + 30), (243, 239, 230, 255))
        t = np.asarray(tint).astype(float) / 255
        for i, col in enumerate(cols):
            o = base.copy()
            tinted = np.dstack([t[..., :3] * (np.array(col) / 255), t[..., 3:]])
            o.alpha_composite(Image.fromarray((tinted * 255).astype('uint8'), 'RGBA'))
            o.alpha_composite(light)
            sheet.alpha_composite(o, (10 + (i % 3) * (size[0] + 10), 10 + (i // 3) * (size[1] + 10)))
        sheet.convert('RGB').save(os.path.join(CAN_DIR, 'can_check.png'))


if __name__ == '__main__':
    main(check='--check' in sys.argv)
