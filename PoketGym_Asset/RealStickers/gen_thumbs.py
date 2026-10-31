"""256px copies of every sticker for small cells (calendar, grids): StickerThumbs/<id>.imageset.
Decoding a 512px sticker costs ~3 ms on the main thread; the thumbnail costs a fifth of that.
Run from the repo root after gen_swift.py: python3 PoketGym_Asset/RealStickers/gen_thumbs.py"""
import json, shutil, sys
from pathlib import Path
from PIL import Image

ROOT = Path("PoketGym/Resources/Assets.xcassets")
SRC, DST = ROOT / "Stickers", ROOT / "StickerThumbs"
SIDE = 256

DST.mkdir(exist_ok=True)
if not (DST / "Contents.json").exists():
    (DST / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}}, indent=2))
ids = sorted(p.name[:-9] for p in SRC.glob("*.imageset"))
for sid in ids:
    img = Image.open(SRC / f"{sid}.imageset" / f"{sid}.png").convert("RGBA")
    img.thumbnail((SIDE, SIDE), Image.LANCZOS)
    out = DST / f"{sid}.imageset"
    out.mkdir(exist_ok=True)
    img.save(out / f"{sid}.png", optimize=True)
    (out / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{sid}.png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}}, indent=2))
print(len(ids), "thumbnails,", sum(f.stat().st_size for f in DST.rglob("*.png")) // 1024, "KB")
