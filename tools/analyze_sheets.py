"""Report connected alpha components for each gameplay sprite sheet."""

import os

import numpy as np
from PIL import Image
from scipy import ndimage

SRC = os.path.join(
    'Winter_Treasure_Quest_assets', 'Winter_Treasure_Quest_gameplay_assets'
)

for f in sorted(os.listdir(SRC)):
    if not f.lower().endswith('.webp'):
        continue
    im = Image.open(os.path.join(SRC, f)).convert('RGBA')
    a = np.array(im)[:, :, 3]
    mask = a > 16
    if not mask.any():
        print(f, 'EMPTY ALPHA (opaque background)')
        continue
    # close small gaps so a single object is not split into pieces
    closed = ndimage.binary_dilation(mask, iterations=6)
    labels, n = ndimage.label(closed)
    objs = ndimage.find_objects(labels)
    parts = []
    for i, sl in enumerate(objs, start=1):
        sub = mask[sl]
        area = int(sub.sum())
        if area < 2000:
            continue
        ys, xs = sl
        parts.append((xs.start, ys.start, xs.stop, ys.stop, area))
    parts.sort(key=lambda p: (p[1], p[0]))
    print(f'{f}  size={im.size}  components={len(parts)}')
    for x0, y0, x1, y1, area in parts:
        print(f'    box=({x0},{y0},{x1},{y1}) w={x1 - x0} h={y1 - y0} area={area}')
