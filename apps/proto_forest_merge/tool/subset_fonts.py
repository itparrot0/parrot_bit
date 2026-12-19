# 한글·이모지 부분 글꼴 만들기: lib/ 안 글자 + KS X 1001 한글 2350자.
# 원본: google/fonts 저장소의 ofl/notosanskr/NotoSansKR[wght].ttf, ofl/notocoloremoji/NotoColorEmoji-Regular.ttf
# 쓰는 법: pip install fonttools && python3 tool/subset_fonts.py . <원본 폴더> assets/fonts

import glob, sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

app, src, out = sys.argv[1], sys.argv[2], sys.argv[3]
text = ''.join(open(f, encoding='utf-8').read() for f in glob.glob(app + '/lib/**/*.dart', recursive=True))
cps = {ord(c) for c in text}
# KS X 1001 한글 2350자 + ASCII + 라틴-1 + 기호
for cp in range(0xAC00, 0xD7A4):
    try:
        chr(cp).encode('euc-kr'); cps.add(cp)
    except UnicodeEncodeError:
        pass
cps |= set(range(0x20, 0x7F)) | set(range(0xA0, 0x100)) | set(range(0x2000, 0x2070)) | set(range(0x2190, 0x2200)) | set(range(0x25A0, 0x2600)) | set(range(0x3130, 0x3190))

def save_subset(font, unicodes, path):
    opts = subset.Options()
    opts.layout_features = ['*']
    opts.name_IDs = ['*']
    opts.notdef_outline = True
    s = subset.Subsetter(opts)
    s.populate(unicodes=unicodes)
    s.subset(font)
    font.save(path)

for wght, name in [(400, 'Regular'), (700, 'Bold')]:
    f = TTFont(src + '/NotoSansKR[wght].ttf'.replace('[wght]', '%5Bwght%5D'))
    f = instancer.instantiateVariableFont(f, {'wght': wght})
    save_subset(f, [c for c in cps if c < 0x1F000 or True], f'{out}/NotoSansKR-{name}.ttf')

emoji = TTFont(src + '/NotoColorEmoji.ttf')
cmap = emoji.getBestCmap()
ecps = {c for c in cps if c in cmap and (c >= 0x2000)} | {0xFE0F, 0x200D}
print('emoji', len(ecps), ''.join(chr(c) for c in sorted(ecps) if c not in (0xFE0F, 0x200D)))
save_subset(emoji, sorted(ecps), f'{out}/NotoColorEmoji-subset.ttf')
