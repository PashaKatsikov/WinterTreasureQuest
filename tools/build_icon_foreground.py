import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(ROOT, 'assets', 'ui', 'icon.png')
icon = Image.open(src).convert('RGBA')

fg = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
inner = icon.resize((344, 344), Image.LANCZOS)
mask = Image.new('L', (344, 344), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, 343, 343), radius=70, fill=255)
inner.putalpha(mask)
fg.alpha_composite(inner, (84, 84))
out = os.path.join(ROOT, 'assets', 'ui', 'icon_foreground.png')
fg.save(out)
print('wrote', out)
