"""Generate the layered Icon Composer icon (App/Resources/AppIcon.icon) from the B1d design.

Same geometry and palette as gen3.py, split into layers so iOS 26+ can render depth, specular
highlights and proper dark / tinted / clear appearances. Baked-in effects from gen3.py (sheen,
drop shadow, vignette) are left out: the system draws its own.

    python3 docs/brand/icon/gen-layers.py     # needs Pillow for the glow layer
"""
import json, os, random
from PIL import Image, ImageDraw, ImageFilter

S = 1024
ROWS = ["..###..",
        ".##.##.",
        ".##.##.",
        "##...##",
        "#######",
        "##...##",
        "##...##"]
PAL = {
    'light': dict(bg=('#5330A0', '#1B0C40'), g=('#D6FFEC', '#3DF5A0', '#14B877'), p=('#B49BFF', '#6A48D0'),
                  glow='#3DF5A0', plate='#1A0B3D', edge='#8F72F0', dot='#C9B8FF', trace='#5EF2B0'),
    'dark':  dict(bg=('#1E1730', '#07050D'), g=('#B6FADA', '#2FDC92', '#0F9A62'), p=('#9578F5', '#4E35A8'),
                  glow='#34E39A', plate='#0E0A18', edge='#4A3A86', dot='#8D7AD0', trace='#34E39A'),
}
N, MARGIN, GAP = 7, 158, 22
CELL = (S - 2 * MARGIN - (N - 1) * GAP) / N
RX = CELL * 0.26
LIT = [(r, k) for r in range(N) for k in range(N) if ROWS[r][k] == '#']
LSET = set(LIT)

def pos(r, k): return MARGIN + k * (CELL + GAP), MARGIN + r * (CELL + GAP)

def weights():
    rnd = random.Random(11)  # same seed and draw order as gen3.py, so cell brightness matches
    w = {rk: max(0.55, 1.0 - 0.075 * rk[0] + rnd.uniform(-0.08, 0.04)) for rk in LIT}
    w[(0, 3)] = 1.0; w[(0, 2)] = 0.97; w[(0, 4)] = 0.97; w[(4, 3)] = 0.95
    unlit = {}
    for r in range(N):
        for k in range(N):
            if (r, k) not in LSET:
                near = min(abs(r - lr) + abs(k - lk) for lr, lk in LIT)
                unlit[(r, k)] = max(0.14, 0.40 - 0.10 * near + rnd.uniform(-0.07, 0.09))
    return w, unlit

W, UNLIT = weights()
svg = lambda defs, body: (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
                          f'<defs>{defs}</defs>{body}</svg>')
rect = lambda x, y, w, h, rx, extra: f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx:.1f}" {extra}/>'

def plate(c):
    pm = MARGIN - GAP * 1.7; pw = S - 2 * pm; prx = RX * 1.9
    b = [rect(pm, pm, pw, pw, prx, f'fill="{c["plate"]}" fill-opacity="0.72"'),
         rect(pm + 1.5, pm + 1.5, pw - 3, pw - 3, prx, f'fill="none" stroke="{c["edge"]}" stroke-width="3" stroke-opacity="0.55"')]
    for r in range(1, N):
        for k in range(1, N):
            x = MARGIN + k * (CELL + GAP) - GAP / 2; y = MARGIN + r * (CELL + GAP) - GAP / 2
            b.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3.2" fill="{c["dot"]}" fill-opacity="0.35"/>')
    return svg('', ''.join(b))

def grid(c):
    d = f'<linearGradient id="u" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["p"][0]}"/><stop offset="1" stop-color="{c["p"][1]}"/></linearGradient>'
    b = []
    for (r, k), a in UNLIT.items():
        x, y = pos(r, k)
        b.append(rect(x, y, CELL, CELL, RX, f'fill="url(#u)" fill-opacity="{a:.2f}"'))
        b.append(rect(x + 1.5, y + 1.5, CELL - 3, CELL - 3, RX, f'fill="none" stroke="{c["p"][0]}" stroke-opacity="{a * 0.9:.2f}" stroke-width="2.5"'))
    return svg(d, ''.join(b))

def wires(c):
    b = []
    for (r, k) in LIT:
        x, y = pos(r, k)
        for dr, dk in ((0, 1), (1, 0)):
            if (r + dr, k + dk) in LSET:
                x2, y2 = pos(r + dr, k + dk)
                b.append(f'<line x1="{x + CELL / 2:.1f}" y1="{y + CELL / 2:.1f}" x2="{x2 + CELL / 2:.1f}" y2="{y2 + CELL / 2:.1f}" '
                         f'stroke="{c["trace"]}" stroke-width="10" stroke-linecap="round"/>')
    return svg('', ''.join(b))

def cells(c):
    d = (f'<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["g"][0]}"/>'
         f'<stop offset="0.45" stop-color="{c["g"][1]}"/><stop offset="1" stop-color="{c["g"][2]}"/></linearGradient>')
    # Opaque, so the wire traces stay hidden under the cells as in the flat icon.
    b = [rect(*pos(r, k), CELL, CELL, RX, 'fill="url(#g)"') for r, k in LIT]
    return svg(d, ''.join(b))

def glow(c, path):
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    col = tuple(int(c['glow'][i:i + 2], 16) for i in (1, 3, 5))
    dr = ImageDraw.Draw(img)
    for r, k in LIT:
        x, y = pos(r, k)
        dr.rounded_rectangle([x, y, x + CELL, y + CELL], radius=RX, fill=col + (int(255 * 0.6 * W[(r, k)]),))
    img.filter(ImageFilter.GaussianBlur(CELL * 0.42)).save(path)

def hexc(h):
    return 'srgb:' + ','.join(f'{int(h[i:i + 2], 16) / 255:.5f}' for i in (1, 3, 5)) + ',1.00000'

def gradient(c):
    return {"linear-gradient": [hexc(c['bg'][0]), hexc(c['bg'][1])],
            "orientation": {"start": {"x": 0.5, "y": 0}, "stop": {"x": 0.675, "y": 1}}}

def layer(name, ext, glass=False, **extra):
    l = {"name": name, "image-name": f"{name}.{ext}",
         "image-name-specializations": [{"appearance": "dark", "value": f"{name}-dark.{ext}"}]}
    if glass: l["glass"] = True
    l.update(extra)
    return l

def main():
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
    out = os.path.join(root, 'App', 'Resources', 'AppIcon.icon')
    assets = os.path.join(out, 'Assets'); os.makedirs(assets, exist_ok=True)
    for v, c in PAL.items():
        sfx = '' if v == 'light' else '-dark'
        for name, fn in (('plate', plate), ('grid', grid), ('wires', wires), ('cells', cells)):
            open(os.path.join(assets, f'{name}{sfx}.svg'), 'w').write(fn(c))
        glow(c, os.path.join(assets, f'glow{sfx}.png'))
    icon = {
        "fill-specializations": [{"value": gradient(PAL['light'])}, {"appearance": "dark", "value": gradient(PAL['dark'])}],
        # Front to back.
        "groups": [
            {"name": "Signal", "layers": [layer("cells", "svg", glass=True)],
             "shadow": {"kind": "layer-color", "opacity": 0.5}, "specular": True,
             "translucency": {"enabled": False, "value": 0.5}},
            {"name": "Wire", "layers": [layer("wires", "svg"), layer("glow", "png", **{"blend-mode": "plus-lighter"})],
             "shadow": {"kind": "none", "opacity": 0.5}, "specular": False},
            {"name": "Grid", "layers": [layer("grid", "svg", glass=True), layer("plate", "svg")],
             "shadow": {"kind": "neutral", "opacity": 0.35}, "specular": True,
             "translucency": {"enabled": True, "value": 0.3}},
        ],
        "supported-platforms": {"squares": ["iOS"]},
    }
    json.dump(icon, open(os.path.join(out, 'icon.json'), 'w'), indent=2)
    print('wrote', out)

if __name__ == '__main__':
    main()
