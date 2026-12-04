import random
import numpy as np
from PIL import Image

src = np.array(Image.open('soil_seed.png').convert('RGB')).astype(np.float64)
# seed-free interior rects (x0, y0, x1, y1) of the 343x363 tile
clean = [(30, 26, 312, 84), (30, 286, 312, 336), (26, 84, 70, 286), (280, 84, 318, 286)]
P, STEP, N = 44, 32, 8  # patch, stride, grid -> 256 px
size = STEP * N
acc = np.zeros((size, size, 3))
wsum = np.zeros((size, size, 1))
# feathered weight
r = np.minimum(np.arange(P) + 1, P - np.arange(P)).astype(np.float64)
r = np.minimum(r / 8, 1)
wt = (r[:, None] * r[None, :])[:, :, None]
rng = random.Random(7)
for gy in range(N):
    for gx in range(N):
        x0, y0, x1, y1 = rng.choice([c for c in clean if c[2] - c[0] > P and c[3] - c[1] > P])
        sx = rng.randint(x0, x1 - P)
        sy = rng.randint(y0, y1 - P)
        patch = src[sy:sy + P, sx:sx + P]
        if rng.random() < 0.5:
            patch = patch[:, ::-1]
        ox, oy = gx * STEP - (P - STEP) // 2, gy * STEP - (P - STEP) // 2
        ys = (np.arange(P) + oy) % size
        xs = (np.arange(P) + ox) % size
        acc[np.ix_(ys, xs)] += patch * wt
        wsum[np.ix_(ys, xs)] += wt
out = (acc / wsum).clip(0, 255).astype(np.uint8)
Image.fromarray(out).save('soil.png')
Image.fromarray(np.tile(out, (2, 3, 1))).save('soil_tiled.png')
print(out.mean(axis=(0, 1)))

# soil_detail.png (flood_game_screen 의 색 흙 무늬): soil.png 의 밝기 - 흐린 밝기, ×1.6 + 128 (overlay 로 그린다)
