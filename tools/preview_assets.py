import os
import sys
from PIL import Image

SRC = os.path.join('Winter_Treasure_Quest_assets')
OUT = os.path.join('tools', '_preview')
os.makedirs(OUT, exist_ok=True)

for root, _dirs, files in os.walk(SRC):
    for f in files:
        if not f.lower().endswith(('.webp', '.png')):
            continue
        p = os.path.join(root, f)
        try:
            im = Image.open(p)
        except Exception as e:  # noqa: BLE001
            print('FAIL', p, e)
            continue
        print(f'{f}\t{im.size[0]}x{im.size[1]}\t{im.mode}')
        im = im.convert('RGBA')
        w, h = im.size
        scale = min(1.0, 900 / max(w, h))
        if scale < 1.0:
            im = im.resize((int(w * scale), int(h * scale)), Image.LANCZOS)
        # flatten onto checkerboard so transparency is visible
        bg = Image.new('RGBA', im.size, (40, 40, 40, 255))
        cell = 16
        for y in range(0, im.size[1], cell):
            for x in range(0, im.size[0], cell):
                if ((x // cell) + (y // cell)) % 2 == 0:
                    for yy in range(y, min(y + cell, im.size[1])):
                        for xx in range(x, min(x + cell, im.size[0])):
                            bg.putpixel((xx, yy), (80, 80, 80, 255))
        bg.alpha_composite(im)
        bg.convert('RGB').save(os.path.join(OUT, os.path.splitext(f)[0] + '.png'))
print('done')
