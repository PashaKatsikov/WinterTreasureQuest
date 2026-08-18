import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src_dir = os.path.join(ROOT, sys.argv[1])
out = os.path.join(ROOT, 'tools', '_preview', sys.argv[2])
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 6
cell = int(sys.argv[4]) if len(sys.argv) > 4 else 190

files = sorted(f for f in os.listdir(src_dir) if f.lower().endswith(('.webp', '.png')))
rows = (len(files) + cols - 1) // cols
sheet = Image.new('RGB', (cols * cell, rows * (cell + 18)), (26, 30, 48))
for i, f in enumerate(files):
    im = Image.open(os.path.join(src_dir, f)).convert('RGBA')
    im.thumbnail((cell - 8, cell - 8), Image.LANCZOS)
    x = (i % cols) * cell + (cell - im.width) // 2
    y = (i // cols) * (cell + 18) + (cell - im.height) // 2
    tile = Image.new('RGBA', im.size, (60, 66, 96, 255))
    tile.alpha_composite(im)
    sheet.paste(tile.convert('RGB'), (x, y))
from PIL import ImageDraw

d = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    d.text(
        ((i % cols) * cell + 4, (i // cols) * (cell + 18) + cell + 2),
        os.path.splitext(f)[0],
        fill=(220, 230, 255),
    )
sheet.save(out)
print(out, sheet.size, len(files), 'files')
