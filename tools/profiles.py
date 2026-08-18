import os

import numpy as np
from PIL import Image

SRC = os.path.join(
    'Winter_Treasure_Quest_assets', 'Winter_Treasure_Quest_gameplay_assets'
)


def alpha(name):
    im = Image.open(os.path.join(SRC, name)).convert('RGBA')
    return np.array(im)[:, :, 3] > 16


def runs(vals, name, axis):
    print(f'--- {name} {axis} runs of empty ---')
    empty = vals == 0
    start = None
    for i, e in enumerate(empty):
        if e and start is None:
            start = i
        elif not e and start is not None:
            if i - start >= 3:
                print(f'    empty {start}..{i - 1} (len {i - start})')
            start = None
    if start is not None:
        print(f'    empty {start}..{len(empty) - 1}')


m = alpha('Gemstone_Set_5_objects_asset.webp')
runs(m.sum(axis=1), 'gemstones', 'rows')

m = alpha('Reward_Badges_Set_4_objects_asset.webp')
rowsum = m.sum(axis=1)
runs(rowsum, 'badges', 'rows')
for band, (y0, y1) in enumerate([(177, 675), (691, 1192)]):
    colsum = m[y0:y1].sum(axis=0)
    print(f'badges band {band} col min region:')
    mid = colsum[300:470]
    print('    argmin at x =', 300 + int(np.argmin(mid)), 'value', int(mid.min()))

m = alpha('wheel_asset.webp')
rowsum = m.sum(axis=1)
print('--- wheel row widths ---')
for y in range(170, 400, 10):
    row = m[y]
    xs = np.where(row)[0]
    print(f'    y={y} count={int(row.sum())} x=[{xs.min() if len(xs) else -1},{xs.max() if len(xs) else -1}]')
print('--- wheel full box rows 1050..1090 ---')
for y in range(1050, 1090, 5):
    row = m[y]
    xs = np.where(row)[0]
    print(f'    y={y} count={int(row.sum())} x=[{xs.min() if len(xs) else -1},{xs.max() if len(xs) else -1}]')
