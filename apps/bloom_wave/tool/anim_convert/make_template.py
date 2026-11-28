"""꽃 성장 그림(탑뷰) 비율 가이드 이미지를 만든다 → docs/anim/art_template_topview.png
사용법 (apps/bloom_wave 에서): python tool/anim_convert/make_template.py
규격은 docs/anim/ART_SPEC_topview.md 와 같다. 숫자를 바꾸면 두 곳을 같이 고친다."""
from PIL import Image, ImageDraw, ImageFont

C = 256                 # 한 칸 (px)
SAFE = 232              # 그림이 들어갈 안전 영역 (가장자리 12px 비움)
# 프레임별 (그림 전체 지름 %, 색 영역 지름 %, 노란 중심 지름 %, 이름)
FRAMES = [
    (70, 70, 0, '1 씨앗\n(정지)'),
    (60, 30, 0, '2 싹'),
    (66, 45, 0, '3 봉오리'),
    (70, 60, 0, '4 색 봉오리\n(발아 정지)'),
    (74, 66, 0, '5'),
    (78, 72, 12, '6'),
    (82, 78, 18, '7'),
    (86, 82, 24, '8 개화\n(정지)'),
    (91, 88, 24, '9'),
    (96, 94, 26, '10 만개'),
]
LABEL_H = 90
img = Image.new('RGBA', (C * 10, C + LABEL_H), (255, 255, 255, 255))
d = ImageDraw.Draw(img)
try:
    font = ImageFont.truetype('malgun.ttf', 20)
    small = ImageFont.truetype('malgun.ttf', 15)
except OSError:
    font = small = ImageFont.load_default()
for k, (outer, color, center, name) in enumerate(FRAMES):
    x0 = k * C
    cx, cy = x0 + C / 2, C / 2
    d.rectangle((x0, 0, x0 + C - 1, C - 1), fill=(201, 195, 184, 255), outline=(120, 120, 120, 255))
    m = (C - SAFE) / 2
    d.rectangle((x0 + m, m, x0 + C - m, C - m), outline=(255, 255, 255, 255), width=1)
    d.line((cx - 8, cy, cx + 8, cy), fill=(90, 90, 90, 255))
    d.line((cx, cy - 8, cx, cy + 8), fill=(90, 90, 90, 255))

    def circ(p, **kw):
        r = C * p / 100 / 2
        d.ellipse((cx - r, cy - r, cx + r, cy + r), **kw)

    if k == 0:   # 씨앗: 가로 70% × 세로 50% 타원
        rx, ry = C * 0.35, C * 0.25
        d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(240, 80, 122, 150), outline=(59, 48, 43, 255), width=8)
    elif k in (1, 2):   # 싹·초록 봉오리: 색 없음 (초록)
        circ(outer, fill=(110, 190, 80, 200), outline=(59, 48, 43, 255), width=8)
        circ(color, fill=(150, 210, 90, 255), outline=(59, 48, 43, 255), width=6)
    else:
        circ(outer, outline=(60, 150, 60, 255), width=3)                 # 잎 끝까지 (초록 선)
        circ(color, fill=(240, 80, 122, 150), outline=(59, 48, 43, 255), width=8)   # 색 영역 (분홍)
        if center:
            circ(center, fill=(250, 200, 40, 255))                          # 노란 중심
    d.multiline_text((x0 + 10, C + 6), name, font=font, fill=(30, 30, 30, 255), spacing=2)
    info = ('가로 70% × 세로 50%' if k == 0 else
            f'전체 {outer}%  (색 없음)' if k in (1, 2) else
            f'전체 {outer}%  색 {color}%' + (f'  노랑 {center}%' if center else ''))
    d.text((x0 + 10, C + 62), info, font=small, fill=(90, 90, 90, 255))
img.save('docs/anim/art_template_topview.png')
print('docs/anim/art_template_topview.png')
