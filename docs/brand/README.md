# Attnwire brand

## App icon
A 7x7 attention map whose lit cells spell an "A", with wire traces joining the lit cells. Sources are in `icon/`.

The primary icon is the layered Icon Composer file `App/Resources/AppIcon.icon` (iOS 26+). Run
`python3 docs/brand/icon/gen-layers.py` (needs Pillow) to regenerate it. It splits the design into three groups,
front to back, and the system adds depth, specular highlights and the dark, tinted and clear looks:

| Group | Layers | Notes |
|---|---|---|
| Signal | `cells` (lit green cells) | Glass, specular, coloured shadow |
| Wire | `wires`, `glow` (blurred PNG, plus-lighter) | No shadow |
| Grid | `grid` (unlit purple cells), `plate` | Glass, 30% translucency |

Each layer has a `-dark` file used for the dark appearance; the background is a purple gradient fill with a dark
specialization. Open the file in Icon Composer (Xcode > Open Developer Tool) to preview or tweak it, then fold any
change back into `gen-layers.py`. Previews: `icon/previews/`, rendered with
`ictool AppIcon.icon --export-image --platform iOS --rendition <Default|Dark|TintedLight|TintedDark|ClearLight|ClearDark>`.

The alternate icons are still flat PNGs from `gen3.py`, rendered at 1024x1024 with no alpha channel:

| Asset | Source |
|---|---|
| `AppIcon-Night` (alternate) | `B1d-dark.svg` |
| `AppIcon-Mono` "Paper" (alternate) | `B1d-paper.svg` |

## Colours (asset catalog)
| Name | Light | Dark | Use |
|---|---|---|---|
| `AccentColor` / `BrandGreen` | `#00804D` | `#3DF5A0` | Tint and text. Meets 4.5:1 on white and on black. |
| `BrandPurple` | `#6A3FD0` | `#B79CFF` | Tint and text. Meets 4.5:1 on white and on black. |
| `BrandGlow` | `#3DF5A0` | `#34E39A` | Icon-style highlights only, not for text on light backgrounds. |
| `BrandInk` | `#2A1458` | `#1E1730` | Deep purple surfaces. |
| `BrandPaper` | `#FBFAF7` | `#FBFAF7` | Paper surfaces. |
