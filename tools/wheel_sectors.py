import math
import os

import numpy as np
from PIL import Image

p = os.path.join(
    'Winter_Treasure_Quest_assets',
    'Winter_Treasure_Quest_gameplay_assets',
    'wheel_asset.webp',
)
im = Image.open(p).convert('RGBA')
a = np.array(im).astype(int)
disc = a[309:1077, 0:768]
cx = cy = 384.0


def goldness(deg, r):
    t = math.radians(deg - 90)
    x = int(round(cx + r * math.cos(t)))
    y = int(round(cy + r * math.sin(t)))
    px = disc[y, x]
    return px[0] - px[2]  # gold => R much greater than B


for r in (240, 280, 300):
    vals = [max(goldness(d / 4.0, r) for r in (r - 8, r, r + 8)) for d in range(360 * 4)]
    vals = np.array(vals)
    thr = 40
    hot = vals > thr
    centers = []
    i = 0
    n = len(hot)
    while i < n:
        if hot[i]:
            j = i
            while j < n and hot[j]:
                j += 1
            centers.append(((i + j - 1) / 2.0) / 4.0)
            i = j
        else:
            i += 1
    # merge wrap-around
    print(f'r={r} spokes={len(centers)}')
    print('   centers:', [round(c, 1) for c in centers])
    if len(centers) > 1:
        diffs = [round(centers[k + 1] - centers[k], 1) for k in range(len(centers) - 1)]
        print('   diffs:', diffs)
