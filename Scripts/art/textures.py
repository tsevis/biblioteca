#!/usr/bin/env python3
"""Draws the spines of the books and the screens of the devices on biblioteca's shelf.

    python3 Scripts/art/textures.py OUT_DIR

The books are classics out of copyright, at least one in each language of the interface.
The letters are PF Centro Pro, which has to be installed. Scripts/art/scene.py stands the results on the shelf.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

FONTS = Path("/Library/Fonts/ParachuteFonts")
SLAB = FONTS / "PF CENTRO SLAB PRO/PFCentroSlabPro-Bold.otf"
SANS = FONTS / "PF CENTRO SANS PRO/PFCentroSansPro-Bold.otf"
SERIF = FONTS / "PF CENTRO SERIF PRO/PFCentroSerifPro-Bold.otf"
TEXT = FONTS / "PF CENTRO SERIF PRO/PFCentroSerifPro-Regular.otf"

# The colours of the bindings in the app, and two quiet ones between them.
INK, CREAM, GILT = "#16213c", "#efe6d2", "#e3bd72"
TERRACOTTA, MUSTARD, TEAL = "#c8553d", "#e0a526", "#1f7f74"
BURGUNDY, COBALT, SAGE, CHARCOAL = "#7d2e46", "#466eaa", "#8fa58b", "#2b2b2e"

ICON_RED = "#a8321c"  # deeper than on the shelf: the light of the icon is stronger

PIXELS_PER_UNIT = 640  # one unit of the scene is 10 cm
MARGIN = 0.08  # of a spine's height, clear at its head and foot

# name: (title, author, thickness, height, cloth, letters, font, decoration)
SPINES = {
    "odyssey": ("ΟΔΥΣΣΕΙΑ", "ΟΜΗΡΟΣ", 0.44, 2.28, COBALT, CREAM, SLAB, "bands"),
    "hamlet": ("Hamlet", "Shakespeare", 0.27, 1.98, CREAM, BURGUNDY, SERIF, "block"),
    "faust": ("FAUST", "GOETHE", 0.36, 2.16, TERRACOTTA, CREAM, SANS, "stripes"),
    "commedia": ("Divina Commedia", "Dante", 0.46, 2.34, BURGUNDY, GILT, SERIF, "bands"),
    "middlemarch": ("Middlemarch", "G. Eliot", 0.32, 2.05, SAGE, INK, SLAB, "block"),
    "quijote": ("DON QUIJOTE", "CERVANTES", 0.50, 2.30, MUSTARD, INK, SLAB, "stripes"),
    "kobzar": ("Кобзар", "Шевченко", 0.30, 2.00, INK, GILT, SERIF, "bands"),
    "lusiadas": ("Os Lusíadas", "Camões", 0.30, 2.12, TEAL, CREAM, SERIF, "bands"),
    "havelaar": ("Max Havelaar", "Multatuli", 0.34, 2.22, CREAM, TERRACOTTA, SANS, "stripes"),
    "miserables": ("Les Misérables", "Victor Hugo", 0.48, 2.26, TEAL, GILT, SLAB, "bands"),
    "iliad": ("ΙΛΙΑΔΑ", "ΟΜΗΡΟΣ", 0.42, 2.28, TERRACOTTA, CREAM, SLAB, "bands"),
    "dracula": ("DRACULA", "BRAM STOKER", 0.33, 2.08, CHARCOAL, TERRACOTTA, SANS, "block"),
    "candide": ("Candide", "Voltaire", 0.24, 1.92, MUSTARD, BURGUNDY, SERIF, "bands"),
    "emma": ("Emma", "Jane Austen", 0.31, 2.02, COBALT, CREAM, SERIF, "block"),
    "pinocchio": ("Pinocchio", "Collodi", 0.28, 2.10, SAGE, BURGUNDY, SLAB, "stripes"),
    "moby": ("MOBY-DICK", "MELVILLE", 0.46, 2.24, COBALT, CREAM, SANS, "bands"),
    "antigone": ("ΑΝΤΙΓΟΝΗ", "ΣΟΦΟΚΛΗΣ", 0.29, 2.04, CREAM, TEAL, SLAB, "stripes"),
    "germinal": ("Germinal", "Zola", 0.33, 2.16, CHARCOAL, MUSTARD, SERIF, "bands"),
    "frankenstein": ("Frankenstein", "Mary Shelley", 0.38, 2.20, SAGE, INK, SERIF, "bands"),
    "decameron": ("Decameron", "Boccaccio", 0.30, 2.02, BURGUNDY, CREAM, SERIF, "block"),
    "eyre": ("JANE EYRE", "C. BRONTË", 0.32, 2.10, TEAL, CREAM, SANS, "stripes"),
    "walden": ("WALDEN", "THOREAU", 0.29, 2.18, INK, CREAM, SANS, "stripes"),
}

IPAD_SIZE, KINDLE_SIZE = (1200, 1720), (1072, 1448)
ODYSSEY = (
    "Ἄνδρα μοι ἔννεπε, Μοῦσα, πολύτροπον, ὃς μάλα πολλὰ πλάγχθη, ἐπεὶ Τροίης ἱερὸν πτολίεθρον ἔπερσε· "
    "πολλῶν δ᾽ ἀνθρώπων ἴδεν ἄστεα καὶ νόον ἔγνω, πολλὰ δ᾽ ὅ γ᾽ ἐν πόντῳ πάθεν ἄλγεα ὃν κατὰ θυμόν, "
    "ἀρνύμενος ἥν τε ψυχὴν καὶ νόστον ἑταίρων. ἀλλ᾽ οὐδ᾽ ὣς ἑτάρους ἐρρύσατο, ἱέμενός περ· "
    "αὐτῶν γὰρ σφετέρῃσιν ἀτασθαλίῃσιν ὄλοντο, νήπιοι, οἳ κατὰ βοῦς Ὑπερίονος Ἠελίοιο ἤσθιον· "
    "αὐτὰρ ὁ τοῖσιν ἀφείλετο νόστιμον ἦμαρ."
)


def fitted(path: Path, text: str, size: int, room: float) -> ImageFont.FreeTypeFont:
    """The font at `size`, or smaller if `text` would be longer than `room`."""
    length = ImageFont.truetype(path, size).getlength(text)
    return ImageFont.truetype(path, size if length <= room else int(size * room / length))


def decorate(draw: ImageDraw.ImageDraw, style: str, size: tuple[int, int], color: str) -> None:
    """The bands, block or stripes of a spine lying on its side, its head at the left."""
    length, across = size
    line = length // 180
    if style == "bands":
        for edge in (0.045, 0.065, 0.93, 0.95):
            draw.rectangle((length * edge, 0, length * edge + line, across), fill=color)
    elif style == "block":
        draw.rectangle((0, 0, length * 0.06, across), fill=color)
        draw.rectangle((length * 0.965, 0, length, across), fill=color)
    else:
        for index in range(4):
            left = length * (0.022 + 0.014 * index)
            draw.rectangle((left, 0, left + line * 1.2, across), fill=color)


def spine(title: str, author: str, thickness: float, height: float, cloth: str, letters: str,
          font: Path, style: str) -> Image.Image:
    """A spine upright, its letters running from head to foot."""
    length, across = round(height * PIXELS_PER_UNIT), round(thickness * PIXELS_PER_UNIT)
    lying = Image.new("RGB", (length, across), cloth)
    draw = ImageDraw.Draw(lying)
    decorate(draw, style, lying.size, letters)
    left, right = length * (MARGIN + 0.03), length * (1 - MARGIN - 0.01)
    small = fitted(font, author, round(across * 0.27), length * 0.24)
    big = fitted(font, title, round(across * 0.6), right - left - small.getlength(author) - length * 0.06)
    draw.text((left, across / 2), title, font=big, fill=letters, anchor="lm")
    draw.text((right, across / 2), author, font=small, fill=letters, anchor="rm")
    return lying.rotate(-90, expand=True)


def voyage(size: tuple[int, int]) -> Image.Image:
    """The cover open on the iPad: a ship between the sun and the waves."""
    width, height = size
    art = Image.new("RGB", size, MUSTARD)
    draw = ImageDraw.Draw(art)
    middle, sea = width / 2, height * 0.66
    for index, color in enumerate((TERRACOTTA, "#e8b84a", CREAM)):
        radius = width * (0.36 - 0.085 * index)
        draw.circle((middle, height * 0.47), radius, fill=color)
    draw.polygon([(middle - 14, height * 0.36), (middle - 14, sea - 90), (middle - 250, sea - 90)], fill=INK)
    draw.polygon([(middle + 14, height * 0.31), (middle + 14, sea - 90), (middle + 270, sea - 90)], fill=BURGUNDY)
    draw.polygon([(middle - 310, sea - 60), (middle + 330, sea - 60), (middle + 220, sea + 60),
                  (middle - 210, sea + 60)], fill=INK)
    for row, color in enumerate((TEAL, COBALT, "#2c4a7c", INK)):
        top = sea + 20 + row * height * 0.085
        crest = [(x, top + 26 * math.sin(x / width * math.tau * 3 + row * 1.7)) for x in range(0, width + 1, 8)]
        draw.polygon(crest + [(width, height), (0, height)], fill=color)
    draw.text((middle, height * 0.12), "ΟΔΥΣΣΕΙΑ", font=fitted(SLAB, "ΟΔΥΣΣΕΙΑ", 210, width * 0.8), fill=INK, anchor="mm")
    draw.text((middle, height * 0.19), "ΟΜΗΡΟΣ", font=ImageFont.truetype(SANS, 66), fill=INK, anchor="mm")
    return art


def library(size: tuple[int, int]) -> Image.Image:
    """The other iPad: a page of small covers."""
    width, _ = size
    art = Image.new("RGB", size, "#f6f2ea")
    draw = ImageDraw.Draw(art)
    draw.text((90, 150), "Library", font=ImageFont.truetype(SERIF, 120), fill=INK, anchor="lm")
    books = list(SPINES.values())[:9]
    cell, tall = (width - 180 - 2 * 60) / 3, 400
    for index, (title, author, _, _, cloth, letters, font, _) in enumerate(books):
        left, top = 90 + index % 3 * (cell + 60), 270 + index // 3 * (tall + 70)
        draw.rounded_rectangle((left, top, left + cell, top + tall), 10, fill=cloth, outline="#d8d0c0", width=3)
        centre = left + cell / 2
        draw.text((centre, top + 130), title, font=fitted(font, title, 58, cell * 0.8), fill=letters, anchor="mm")
        draw.text((centre, top + 330), author, font=fitted(font, author, 32, cell * 0.6), fill=letters, anchor="mm")
    return art


def wrapped(text: str, font: ImageFont.FreeTypeFont, room: float) -> list[str]:
    lines = [""]
    for word in text.split():
        longer = f"{lines[-1]} {word}".strip()
        lines = [*lines[:-1], longer] if font.getlength(longer) <= room else [*lines, word]
    return lines


def reader(size: tuple[int, int]) -> Image.Image:
    """The page open on the Kindle: how the Odyssey begins."""
    width, height = size
    art = Image.new("L", size, 226)
    draw = ImageDraw.Draw(art)
    draw.text((width / 2, 130), "ΟΔΥΣΣΕΙΑ", font=ImageFont.truetype(SLAB, 84), fill=30, anchor="mm")
    draw.text((width / 2, 225), "α", font=ImageFont.truetype(SERIF, 72), fill=30, anchor="mm")
    font = ImageFont.truetype(TEXT, 58)
    for index, line in enumerate(wrapped(ODYSSEY, font, width - 180)):
        top = 310 + index * 82
        if top < height - 140:
            draw.text((90, top), line, font=font, fill=35)
    small = ImageFont.truetype(TEXT, 38)
    draw.text((90, height - 60), "1 / 484", font=small, fill=90, anchor="lm")
    draw.text((width - 90, height - 60), "1%", font=small, fill=90, anchor="rm")
    return art.convert("RGB")


def icon_spine() -> Image.Image:
    """The book of the icon, with the bands and the label of the one in the icon of Zetesis."""
    width, height = 397, 1779
    art = Image.new("RGB", (width, height), ICON_RED)
    draw = ImageDraw.Draw(art)
    for top, bottom, color in ((0.05, 0.075, GILT), (0.086, 0.094, GILT), (0.236, 0.572, CREAM),
                               (0.864, 0.872, GILT), (0.883, 0.908, GILT)):
        draw.rectangle((0, height * top, width, height * bottom), fill=color)
    for top in (0.3, 0.379, 0.457):
        draw.rectangle((width * 0.3, height * top, width * 0.7, height * (top + 0.032)), fill=ICON_RED)
    draw.circle((width / 2, height * 0.718), width * 0.19, fill=GILT)
    return art


def main() -> None:
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name, book in SPINES.items():
        spine(*book).save(folder / f"{name}.png")
    voyage(IPAD_SIZE).save(folder / "screen-voyage.png")
    library(IPAD_SIZE).save(folder / "screen-library.png")
    reader(KINDLE_SIZE).save(folder / "screen-reader.png")
    icon_spine().save(folder / "icon.png")


if __name__ == "__main__":
    main()
