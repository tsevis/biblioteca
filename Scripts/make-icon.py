#!/usr/bin/env python3
"""Puts the render of biblioteca's icon on its tile, in every size.

    python3 Scripts/make-icon.py RENDER.png

The render is the β of Scripts/art/scene.py. The tile has the shape, the rim and the shadow of the icons of
Zetesis and AnaZetesis, in biblioteca's green. Writes:

    Biblioteca/Resources/Assets.xcassets/AppIcon.appiconset
    documents/icon.png
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ICONSET = ROOT / "Biblioteca/Resources/Assets.xcassets/AppIcon.appiconset"
DOCUMENT = ROOT / "documents/icon.png"

TOP, BOTTOM = (46, 160, 140), (14, 92, 84)

# macOS icon grid: an 824 pt body centred on a 1024 pt canvas.
CANVAS, BODY = 1024, 824
MARGIN = (CANVAS - BODY) // 2
# PIL does not anti-alias polygons, so the shape is drawn large and reduced.
SUPERSAMPLE = 4
SHAPE_POINTS, SHAPE_POWER = 1440, 2 / 5


def squircle(side: int) -> Image.Image:
    """The mask of a macOS icon: a superellipse."""
    large, radius = side * SUPERSAMPLE, side * SUPERSAMPLE / 2

    def place(value: float) -> float:
        return radius + radius * math.copysign(abs(value) ** SHAPE_POWER, value)

    angles = [math.tau * index / SHAPE_POINTS for index in range(SHAPE_POINTS)]
    mask = Image.new("L", (large, large))
    ImageDraw.Draw(mask).polygon([(place(math.cos(a)), place(math.sin(a))) for a in angles], fill=255)
    return mask.resize((side, side), Image.LANCZOS)


def gradient() -> Image.Image:
    column = Image.new("RGB", (1, BODY))
    for y in range(BODY):
        share = y / (BODY - 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * share) for a, b in zip(TOP, BOTTOM)))
    return column.resize((BODY, BODY)).convert("RGBA")


def rim(mask: Image.Image) -> Image.Image:
    """A thin light along the edge of the tile."""
    inner = Image.new("L", (BODY, BODY))
    inner.paste(mask.resize((BODY - 6, BODY - 6)), (3, 4))
    return ImageChops.subtract(mask, inner).point(lambda value: value * 0.28)


def icon(render: Path) -> Image.Image:
    mask, art = squircle(BODY), gradient()
    art.alpha_composite(Image.open(render).convert("RGBA").resize((BODY, BODY), Image.LANCZOS))
    art.paste((255, 255, 255), (0, 0), rim(mask))
    shadow = Image.new("RGBA", (CANVAS, CANVAS))
    shadow.paste((0, 0, 0, 95), (MARGIN, MARGIN + 12), mask)
    canvas = Image.new("RGBA", (CANVAS, CANVAS))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(13)))
    canvas.paste(art, (MARGIN, MARGIN), mask)
    return canvas


def main() -> None:
    made = icon(Path(sys.argv[1]))
    made.save(DOCUMENT)
    for file in sorted(ICONSET.glob("*.png")):
        with Image.open(file) as old:
            size = old.size
        made.resize(size, Image.LANCZOS).save(file)


if __name__ == "__main__":
    main()
