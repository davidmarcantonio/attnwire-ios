# Attnwire brand

## App icon
A 7x7 attention map whose lit cells spell an "A", with wire traces joining the lit cells. Sources are in `icon/`.

All three icons are layered Icon Composer files in `App/Resources` (iOS 26+): `AppIcon.icon` (Attention, primary),
`AppIcon-Night.icon` (Night) and `AppIcon-Mono.icon` (Paper). Run `python3 docs/brand/icon/gen-layers.py` (needs
Pillow, and Xcode for the picker previews) to regenerate them and the Settings picker previews
(`Assets.xcassets/IconPreview-*`). It splits the design into three groups,
front to back, and the system adds depth, specular highlights and the dark, tinted and clear looks:

| Group | Layers | Notes |
|---|---|---|
| Signal | `cells` (lit green cells) | Glass, specular, coloured shadow |
| Wire | `wires`, `glow` (blurred PNG, plus-lighter) | No shadow |
| Grid | `grid` (unlit purple cells), `plate` | Glass, 30% translucency |

Each layer has a `-dark` file used for the dark appearance, and Paper also has `-tinted` files (its dark ink on light
paper would otherwise lose the "A" in the tinted and clear looks). Layers list their files only in
`image-name-specializations`: a plain `image-name` makes Icon Composer and actool ignore the dark files. The background
is a gradient fill with the same specializations. Open the file in Icon Composer (Xcode > Open Developer Tool) to preview or tweak it, then fold any
change back into `gen-layers.py`. Previews: `icon/previews/`, rendered with
`ictool AppIcon.icon --export-image --platform iOS --rendition <Default|Dark|TintedLight|TintedDark|ClearLight|ClearDark>`.

| Icon | Idea |
|---|---|
| Attention (primary) | Green signal on a purple board |
| Night | Green signal on a graphite board, no purple, so it never reads as Attention's dark look |
| Paper | Purple ink on paper, no glow; lavender ink on slate in dark |

`gen3.py` and the `B1d-*.svg` files are the original flat designs, kept for reference.

## Colours (asset catalog)
| Name | Light | Dark | Use |
|---|---|---|---|
| `AccentColor` / `BrandGreen` | `#00804D` | `#3DF5A0` | Tint and text. Meets 4.5:1 on white and on black. |
| `BrandPurple` | `#6A3FD0` | `#B79CFF` | Tint and text. Meets 4.5:1 on white and on black. |
| `BrandGlow` | `#3DF5A0` | `#34E39A` | Icon-style highlights only, not for text on light backgrounds. |
| `BrandInk` | `#2A1458` | `#1E1730` | Deep purple surfaces. |
| `BrandPaper` | `#FBFAF7` | `#FBFAF7` | Paper surfaces. |
