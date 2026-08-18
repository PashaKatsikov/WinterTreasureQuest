"""Instance the downloaded variable fonts into the static weights the app uses."""

import os

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'assets', 'fonts')

TARGETS = [
    ('Baloo2-VF.ttf', 'Baloo2', [('Bold', 700), ('ExtraBold', 800)]),
    ('Nunito-VF.ttf', 'Nunito', [('Regular', 400), ('SemiBold', 600), ('Bold', 700)]),
]

# Latin + punctuation + the few symbols the UI draws.
UNICODES = list(range(0x20, 0x7F)) + [
    0xA0, 0xD7, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x00A9,
]

for src, family, weights in TARGETS:
    src_path = os.path.join(FONTS, src)
    if not os.path.exists(src_path):
        print('missing', src)
        continue
    for label, wght in weights:
        font = TTFont(src_path)
        instancer.instantiateVariableFont(font, {'wght': wght}, inplace=True)
        options = subset.Options()
        options.layout_features = ['*']
        options.name_IDs = ['*']
        options.notdef_outline = True
        options.recalc_bounds = True
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(unicodes=UNICODES)
        subsetter.subset(font)
        out = os.path.join(FONTS, f'{family}-{label}.ttf')
        font.save(out)
        font.close()
        print(f'{os.path.basename(out)}  {os.path.getsize(out) // 1024} KB')

for src, _family, _weights in TARGETS:
    p = os.path.join(FONTS, src)
    if os.path.exists(p):
        os.remove(p)
print('done')
