"""Generate the layered Icon Composer icons in App/Resources from the B1d design.

Same geometry as gen3.py, split into layers so iOS 26+ can render depth, specular highlights and
proper dark / tinted / clear appearances. Baked-in effects from gen3.py (sheen, drop shadow,
vignette) are left out: the system draws its own.

    AppIcon.icon        Attention (primary): green signal on a purple board
    AppIcon-Night.icon  Night (alternate): green signal on a graphite board, no purple
    AppIcon-Mono.icon   Paper (alternate): purple ink on a paper board, no glow

    python3 docs/brand/icon/gen-layers.py     # needs Pillow for the glow layer
"""
import json, os, random, shutil, subprocess
from PIL import Image, ImageDraw, ImageFilter

S = 1024
ROWS = ["..###..",
        ".##.##.",
        ".##.##.",
        "##...##",
        "#######",
        "##...##",
        "##...##"]
# Each icon has a palette for the default (light) and the dark appearance. glow=None leaves the glow layer out.
ICONS = {
    'AppIcon': {
        'light': dict(bg=('#5330A0', '#1B0C40'), g=('#D6FFEC', '#3DF5A0', '#14B877'), p=('#B49BFF', '#6A48D0'),
                      glow='#3DF5A0', plate='#1A0B3D', edge='#8F72F0', dot='#C9B8FF', trace='#5EF2B0'),
        'dark':  dict(bg=('#1E1730', '#07050D'), g=('#B6FADA', '#2FDC92', '#0F9A62'), p=('#9578F5', '#4E35A8'),
                      glow='#34E39A', plate='#0E0A18', edge='#4A3A86', dot='#8D7AD0', trace='#34E39A'),
    },
    # Night: the signal after dark. Neutral graphite instead of purple, so it never reads as the primary's dark look.
    'AppIcon-Night': {
        'light': dict(bg=('#22262B', '#08090B'), g=('#D6FFEC', '#3DF5A0', '#14B877'), p=('#7C8794', '#3A424C'),
                      glow='#3DF5A0', plate='#0C0E11', edge='#3E5A4E', dot='#8FB3A2', trace='#5EF2B0'),
        'dark':  dict(bg=('#14171A', '#030304'), g=('#B6FADA', '#2FDC92', '#0F9A62'), p=('#5C6570', '#2A3037'),
                      glow='#34E39A', plate='#07080A', edge='#2C3E36', dot='#6B8A7C', trace='#34E39A'),
    },
    # Paper: printed rather than lit. Purple ink on warm paper, no glow; the dark look is lavender ink on dusk slate.
    # Dark ink on light paper inverts the luminance the tinted and clear looks are built from, so Paper also has a
    # tinted palette: bright cells on a quiet grid, like the other two icons, so the "A" survives tinting.
    'AppIcon-Mono': {
        'light': dict(bg=('#FDFCF9', '#EDE9F3'), g=('#8B63F0', '#5A2FC8', '#3A1A8F'), p=('#B8AAE2', '#9C8CCF'),
                      unlit=0.45, glow=None, plate='#F6F3FA', edge='#FFFFFF', dot='#9C8CCF', trace='#6A44D8'),
        'dark':  dict(bg=('#2C2938', '#15131B'), g=('#E6DCFF', '#B9A2FF', '#9A7EF4'), p=('#4A4462', '#2E2A40'),
                      unlit=0.7, glow=None, plate='#14121B', edge='#4C4664', dot='#8C84AA', trace='#BBA4FF'),
        'tinted': dict(bg=('#1A1A1A', '#000000'), g=('#FFFFFF', '#EEEEEE', '#CCCCCC'), p=('#6E6E6E', '#404040'),
                       unlit=0.7, glow=None, plate='#0C0C0C', edge='#3A3A3A', dot='#8A8A8A', trace='#D8D8D8'),
    },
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
        a *= c.get('unlit', 1.0)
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

def layer(name, ext, glass=False, tinted=False, **extra):
    # Default first, then the appearances. No plain "image-name": when a layer has one, Icon Composer and actool use
    # it for every appearance and ignore the specializations, so the dark files were never shown.
    specs = [{"value": f"{name}.{ext}"}, {"appearance": "dark", "value": f"{name}-dark.{ext}"}]
    if tinted: specs.append({"appearance": "tinted", "value": f"{name}-tinted.{ext}"})
    l = {"name": name, "image-name-specializations": specs}
    if glass: l["glass"] = True
    l.update(extra)
    return l

def build(root, name, pal):
    out = os.path.join(root, 'App', 'Resources', f'{name}.icon')
    assets = os.path.join(out, 'Assets'); os.makedirs(assets, exist_ok=True)
    glowing = pal['light']['glow'] is not None
    for v, c in pal.items():
        sfx = '' if v == 'light' else f'-{v}'
        for layer_name, fn in (('plate', plate), ('grid', grid), ('wires', wires), ('cells', cells)):
            open(os.path.join(assets, f'{layer_name}{sfx}.svg'), 'w').write(fn(c))
        if glowing: glow(c, os.path.join(assets, f'glow{sfx}.png'))
    t = 'tinted' in pal
    wire_layers = [layer("wires", "svg", tinted=t)] + ([layer("glow", "png", **{"blend-mode": "plus-lighter"})] if glowing else [])
    fills = [{"value": gradient(pal['light'])}, {"appearance": "dark", "value": gradient(pal['dark'])}]
    if t: fills.append({"appearance": "tinted", "value": gradient(pal['tinted'])})
    icon = {
        "fill-specializations": fills,
        # Front to back.
        "groups": [
            {"name": "Signal", "layers": [layer("cells", "svg", glass=True, tinted=t)],
             "shadow": {"kind": "layer-color", "opacity": 0.5}, "specular": True,
             "translucency": {"enabled": False, "value": 0.5}},
            {"name": "Wire", "layers": wire_layers,
             "shadow": {"kind": "none", "opacity": 0.5}, "specular": False},
            {"name": "Grid", "layers": [layer("grid", "svg", glass=True, tinted=t), layer("plate", "svg", tinted=t)],
             "shadow": {"kind": "neutral", "opacity": 0.35}, "specular": True,
             "translucency": {"enabled": True, "value": 0.3}},
        ],
        "supported-platforms": {"squares": ["iOS"]},
    }
    json.dump(icon, open(os.path.join(out, 'icon.json'), 'w'), indent=2)
    print('wrote', out)

ICTOOL = '/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool'

def previews(root, name):
    """Render the icon's default and dark looks into IconPreview-<name>.imageset for the Settings icon picker
    (alternate icons can't be loaded as images at runtime). Needs Xcode's ictool; skipped without it."""
    tool = shutil.which('ictool') if not os.path.exists(ICTOOL) else ICTOOL
    if not tool: print('ictool not found, previews not updated'); return
    out = os.path.join(root, 'App', 'Resources', 'Assets.xcassets', f'IconPreview-{name}.imageset')
    os.makedirs(out, exist_ok=True)
    images = []
    for rendition, file, dark in (('Default', 'preview.png', False), ('Dark', 'preview-dark.png', True)):
        subprocess.run([tool, os.path.join(root, 'App', 'Resources', f'{name}.icon'), '--export-image',
                        '--output-file', os.path.join(out, file), '--platform', 'iOS', '--rendition', rendition,
                        '--width', '32', '--height', '32', '--scale', '3'], check=True, capture_output=True)
        img = {"filename": file, "idiom": "universal", "scale": "3x"}
        if dark: img["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
        images.append(img)
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(out, 'Contents.json'), 'w'),
              indent=2)

def main():
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
    for name, pal in ICONS.items():
        build(root, name, pal)
        previews(root, name)

if __name__ == '__main__':
    main()
