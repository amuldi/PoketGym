import os, re, sys, json, shutil
sys.path.insert(0, os.path.dirname(__file__))
import roster
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
PNG = os.path.join(os.path.dirname(__file__), 'png')
CAT = os.path.join(ROOT, 'PoketGym/Resources/Assets.xcassets/Stickers')
COUNTER = {'ship': '척', 'carrier': '척', 'space': '기', 'meteorite': '개', 'animal': '마리', 'dinosaur': '마리'}

def fmt(n):
    s = ('%.3f' % n).rstrip('0').rstrip('.')
    a, _, b = s.partition('.')
    return f"{int(a):,}" + (('.' + b) if b else '')

def note(kg):
    return f"약 {fmt(kg)}kg" if kg < 1000 else f"약 {fmt(kg/1000)}톤"

def lit(kg):
    s = repr(float(kg))
    return s[:-2] if s.endswith('.0') else s

items = []
for sh in roster.SHEETS:
    for it in sh[4]:
        i, ko, kg, en = it[:4]
        cat = it[4] if len(it) > 4 else sh[2]
        counter = COUNTER.get(cat) or (it[5] if len(it) > 5 else '대')
        items.append((i, ko, cat, counter, kg, sh[0]))
assert len({x[0] for x in items}) == 300

# 1. image sets (512 px, like the existing ones)
for i, *_ in items:
    d = os.path.join(CAT, i + '.imageset'); os.makedirs(d, exist_ok=True)
    im = Image.open(os.path.join(PNG, i + '.png')).convert('RGBA')
    im = im.resize((512, 512), Image.LANCZOS)
    im.save(os.path.join(d, i + '.png'), optimize=True)
    open(os.path.join(d, 'Contents.json'), 'w').write(json.dumps({"images": [{"filename": i + ".png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

# 2. catalog
lines = ['import Foundation', '',
 '/// The 300 stickers: AI-generated photorealistic illustrations cut out in-house (sources in PoketGym_Asset/RealStickers).',
 '/// `kg` is a rounded representative mass: a typical adult for animals, curb or operating weight for',
 '/// vehicles, aircraft and ships, a size-based estimate for prehistoric animals and the recorded mass for meteorites.',
 'enum StickerCatalog {',
 '    static let byID: [String: Sticker] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })', '',
 '    static let all: [Sticker] = [']
for i, ko, cat, counter, kg, col in items:
    lines.append(f'        .init(id: "{i}", nameKo: "{ko}", category: .{cat}, counter: "{counter}", kg: {lit(kg)},')
    lines.append(f'              weightNote: "{note(kg)}", credit: .inHouse),')
lines += ['    ]', '}', '']
open(os.path.join(ROOT, 'PoketGym/Core/Data/StickerCatalog.swift'), 'w').write('\n'.join(lines))

# 3. collections
c = ['import Foundation', '', '/// Themed sticker sets of ten.', 'enum StickerCollections {', '    static let all: [StickerCollection] = [']
for sh in roster.SHEETS:
    ids = ', '.join(f'"{x[0]}"' for x in sh[4])
    c.append(f'        .init(id: "{sh[0]}", name: "{sh[1]}",')
    c.append(f'              stickerIDs: [{ids}]),')
c += ['    ]', '}', '']
open(os.path.join(ROOT, 'PoketGym/Core/Data/StickerCollections.swift'), 'w').write('\n'.join(c))
print('ok', len(items))
