"""Slice the delivered sprite sheets into normalised game-ready sprites.

Every gameplay sheet is a 768x1376 transparent canvas holding one or more
objects. Reel symbols are baked onto a square canvas at a fixed pixel size so
that the Flutter side can render every tile with identical layout code.
"""

import os
import shutil

import numpy as np
from PIL import Image, ImageDraw, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAMEPLAY = os.path.join(
    ROOT, 'Winter_Treasure_Quest_assets', 'Winter_Treasure_Quest_gameplay_assets'
)
ADDITIONAL = os.path.join(
    ROOT, 'Winter_Treasure_Quest_assets', 'Winter_Treasure_Quest_additional_assets'
)
SOUNDS = os.path.join(
    ROOT, 'Winter_Treasure_Quest_assets', 'Winter_Treasure_Quest_sounds_assets'
)

OUT = os.path.join(ROOT, 'assets')
OUT_SYM = os.path.join(OUT, 'symbols')
OUT_ART = os.path.join(OUT, 'art')
OUT_UI = os.path.join(OUT, 'ui')
OUT_SND = os.path.join(OUT, 'audio')

for d in (OUT_SYM, OUT_ART, OUT_UI, OUT_SND):
    os.makedirs(d, exist_ok=True)

_cache: dict[str, Image.Image] = {}


def sheet(name: str) -> Image.Image:
    if name not in _cache:
        _cache[name] = Image.open(os.path.join(GAMEPLAY, name)).convert('RGBA')
    return _cache[name]


def autocrop(im: Image.Image, threshold: int = 8) -> Image.Image:
    a = np.array(im)[:, :, 3]
    mask = a > threshold
    if not mask.any():
        return im
    ys, xs = np.where(mask)
    return im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def save_webp(im: Image.Image, path: str, quality: int = 94) -> None:
    im.save(path, 'WEBP', quality=quality, method=6, exact=True)
    print(f'  {os.path.relpath(path, ROOT)}  {im.size[0]}x{im.size[1]}')


def symbol(name: str, src: str, box=None, fill: float = 0.94, size: int = 320) -> None:
    """Bake a sprite centred on a transparent square canvas of `size` px."""
    im = sheet(src)
    if box:
        im = im.crop(box)
    im = autocrop(im)
    limit = size * fill
    scale = min(limit / im.width, limit / im.height)
    im = im.resize(
        (max(1, round(im.width * scale)), max(1, round(im.height * scale))),
        Image.LANCZOS,
    )
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    save_webp(canvas, os.path.join(OUT_SYM, f'{name}.webp'))


def art(name: str, src: str, box=None, max_side: int = 900, out_dir=None) -> None:
    """Export a tightly cropped character / prop sprite."""
    im = sheet(src)
    if box:
        im = im.crop(box)
    im = autocrop(im)
    scale = min(1.0, max_side / max(im.size))
    if scale < 1.0:
        im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    save_webp(im, os.path.join(out_dir or OUT_ART, f'{name}.webp'))


print('reel symbols')
# --- low pays: fruits -------------------------------------------------------
symbol('cherry', 'fruits_2_asset.webp', (46, 139, 340, 458))
symbol('lemon', 'fruits_2_asset.webp', (142, 932, 612, 1267))
symbol('plum', 'fruits_1_asset.webp', (438, 64, 737, 384))
symbol('watermelon', 'fruits_2_asset.webp', (9, 531, 383, 872))
symbol('grapes', 'fruits_1_asset.webp', (411, 418, 747, 809))
symbol('apple', 'fruits_1_asset.webp', (66, 47, 416, 388))
symbol('banana', 'fruits_1_asset.webp', (68, 811, 403, 1109))

# --- mid pays: classic slot icons ------------------------------------------
symbol('bell', 'bells_asset.webp', fill=0.98)
symbol('bar', 'bar_asset.webp', (34, 774, 732, 1182), fill=0.98)
symbol('lollipop', 'Lollipop_1_object_asset.webp', (26, 26, 742, 880), fill=0.99)
symbol('candy_heart', 'Candy_Symbols_Set_4_objects_asset.webp', (207, 16, 560, 328))

# --- high pays: gemstones ---------------------------------------------------
symbol('gem_red', 'Gemstone_Set_5_objects_asset.webp', (0, 17, 768, 272))
symbol('gem_purple', 'Gemstone_Set_5_objects_asset.webp', (0, 288, 768, 554))
symbol('gem_gold', 'Gemstone_Set_5_objects_asset.webp', (0, 562, 768, 834))
symbol('gem_green', 'Gemstone_Set_5_objects_asset.webp', (0, 843, 768, 1086))
symbol('gem_blue', 'Gemstone_Set_5_objects_asset.webp', (0, 1094, 768, 1372))

# --- premium + specials -----------------------------------------------------
symbol('zeus', 'zeus_front_asset.webp', fill=1.0)
symbol('wild', 'Joker_head_asset.webp', fill=1.0)
symbol('fish_gold', 'fishes_asset.webp', (168, 29, 533, 316), fill=1.0)
symbol('wheel', 'wheel_asset.webp', (0, 309, 768, 1077), fill=1.0)

print('jackpot badges')
symbol('badge_grand', 'Reward_Badges_Set_4_objects_asset.webp', (0, 183, 383, 669), size=360)
symbol('badge_major', 'Reward_Badges_Set_4_objects_asset.webp', (383, 183, 768, 669), size=360)
symbol('badge_minor', 'Reward_Badges_Set_4_objects_asset.webp', (0, 697, 382, 1186), size=360)
symbol('badge_mini', 'Reward_Badges_Set_4_objects_asset.webp', (382, 697, 768, 1186), size=360)

print('characters and props')
art('fisherman_side', 'man_without_road_asset.webp', max_side=1000)
art('fisherman_front', 'man_front_without_road_asset.webp', max_side=1000)
art('fisherman_rod', 'man_with_road_asset.webp', max_side=1100)
art('rod', 'road_asset.webp', (426, 18, 592, 1348), max_side=1200)
art('joker_side', 'joker_asset.webp', max_side=1000)
art('joker_front', 'joker_front_asset.webp', max_side=1000)
art('zeus_side', 'zeus_asset.webp', max_side=1000)
art('zeus_front', 'zeus_front_asset.webp', max_side=1000)
art('fish_ice', 'fishes_asset.webp', (28, 334, 653, 799), max_side=700)
art('fish_fire', 'fishes_asset.webp', (20, 823, 758, 1346), max_side=800)
art('fish_gold_big', 'fishes_asset.webp', (168, 29, 533, 316), max_side=600)

print('wheel parts')
wheel = sheet('wheel_asset.webp')
save_webp(wheel.crop((0, 309, 768, 1077)), os.path.join(OUT_ART, 'wheel_disc.webp'))
save_webp(
    autocrop(wheel.crop((312, 184, 452, 306))),
    os.path.join(OUT_ART, 'wheel_pointer.webp'),
)

print('backgrounds')
# The delivered panels are crimson casino velvet; the game is an arctic theme,
# so most are re-mapped through an icy ramp while keeping the quilted relief.
# The reel felt and the slot screen's own backdrop instead keep a warm casino
# red - closer to the fruit symbols - so the roulette itself reads differently
# from the icy fishing/wheel bonuses.
for src, name, ramp in (
    ('bg1_asset.webp', 'bg_felt', ('#1A0308', '#5C0F1C', '#B23347')),
    ('bg2_asset.webp', 'bg_deep', ('#02070F', '#0A2246', '#1F5C93')),
    ('bg2_asset.webp', 'bg_deep_red', ('#0A0203', '#39070E', '#7A1B26')),
    ('bg3_asset.webp', 'bg_glow', ('#03101F', '#10406F', '#54BDEA')),
):
    im = sheet(src).convert('L').resize((540, 968), Image.LANCZOS)
    im = ImageOps.colorize(im, black=ramp[0], mid=ramp[1], white=ramp[2])
    im.save(os.path.join(OUT_ART, f'{name}.webp'), 'WEBP', quality=88, method=6)
    print(f'  assets/art/{name}.webp  {im.size[0]}x{im.size[1]}')

print('ui / branding')
for src, name, quality in (
    ('Vertical_Loading_Screen.webp', 'loading_portrait', 88),
    ('Horizontal_Loading_Screen.webp', 'loading_landscape', 88),
):
    im = Image.open(os.path.join(ADDITIONAL, src)).convert('RGB')
    im.save(os.path.join(OUT_UI, f'{name}.webp'), 'WEBP', quality=quality, method=6)
    print(f'  assets/ui/{name}.webp  {im.size[0]}x{im.size[1]}')

logo = Image.open(os.path.join(ADDITIONAL, 'Game_Name.webp')).convert('RGBA')
save_webp(autocrop(logo), os.path.join(OUT_UI, 'logo.webp'))

icon = Image.open(os.path.join(ADDITIONAL, 'Icon.png')).convert('RGBA')
icon.save(os.path.join(OUT_UI, 'icon.png'))
print('  assets/ui/icon.png  512x512')

# Adaptive launcher foreground. Android reveals only the middle 72 of the
# 108 dp layer, so the art is drawn at 80 % of the canvas: wide enough that its
# square edge always falls outside every mask shape, tight enough that the
# chest and lightning bolt survive the crop.
fg = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
side = 410
inner = icon.resize((side, side), Image.LANCZOS)
offset = (512 - side) // 2
fg.alpha_composite(inner, (offset, offset))
fg.save(os.path.join(OUT_UI, 'icon_foreground.png'))
print('  assets/ui/icon_foreground.png  512x512')

print('audio')
for f in sorted(os.listdir(SOUNDS)):
    if not f.lower().endswith('.mp3'):
        continue
    name = f.replace('_asset.mp3', '').lower()
    shutil.copyfile(os.path.join(SOUNDS, f), os.path.join(OUT_SND, f'{name}.mp3'))
    print(f'  assets/audio/{name}.mp3')

print('done')
