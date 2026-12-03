"""Render the two gallery diagrams from the shipped keypad layout and compass atlas.

Requires Python 3.10+, Pillow 10+ and the DejaVu Sans/Serif fonts. On Debian
or Ubuntu install python3-pil and fonts-dejavu-core. You can also use the DejaVu
files shipped with matplotlib, or pass the directory containing the TTFs:
    python docs/art/gallery.py [--font-dir PATH] [--output-dir PATH]
"""
import argparse
from functools import lru_cache
from importlib.util import find_spec
import math
from pathlib import Path
import re

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "TartarusDeck"
WIDTH, HEIGHT = 1440, 900
SCALE = 2

BACKGROUND = "#0b171f"
SURFACE = "#11222b"
LINE = "#344751"
BRIGHT = "#f3f0e6"
MUTED = "#b2c5c8"
TEAL = "#82ddc1"
GOLD = "#ffcb80"
BLUE = "#78c0ff"
GREEN = "#62e1aa"


def locate_fonts(requested):
    if requested:
        candidates = [requested]
    else:
        candidates = [
            Path("/usr/share/fonts/truetype/dejavu"),
            Path("/usr/share/fonts/dejavu"),
            Path("/Library/Fonts"),
            Path.home() / "Library/Fonts",
        ]
        mpl = find_spec("matplotlib")
        if mpl and mpl.origin:
            candidates.append(Path(mpl.origin).parent / "mpl-data/fonts/ttf")
    for path in candidates:
        if all((path / f"DejaVu{face}.ttf").is_file()
               for face in ("Sans", "Sans-Bold", "Serif")):
            return path
    raise SystemExit("Install DejaVu Sans and Serif, or supply --font-dir.")


class Figure:
    def __init__(self, font_dir):
        self.font_dir = font_dir
        self.image = Image.new("RGB", (WIDTH * SCALE, HEIGHT * SCALE), BACKGROUND)
        self.draw = ImageDraw.Draw(self.image)

    @lru_cache(maxsize=32)
    def font(self, size, face):
        return ImageFont.truetype(str(self.font_dir / f"DejaVu{face}.ttf"), size * SCALE)

    def text(self, point, words, size, colour=BRIGHT, face="Sans", anchor="lt"):
        self.draw.text(tuple(round(i * SCALE) for i in point), words,
                       fill=colour, font=self.font(size, face), anchor=anchor)

    def line(self, points, colour, width=1):
        self.draw.line([(round(x*SCALE), round(y*SCALE)) for x,y in points],
                       fill=colour, width=round(width*SCALE))

    def box(self, bounds, fill, outline=None, width=1, radius=0):
        self.draw.rounded_rectangle(tuple(round(i*SCALE) for i in bounds),
                                    radius=radius*SCALE, fill=fill,
                                    outline=outline, width=width*SCALE)

    def circle(self, point, radius, colour):
        x,y = point
        self.draw.ellipse(tuple(round(i*SCALE) for i in
                                (x-radius,y-radius,x+radius,y+radius)), fill=colour)

    def tile(self, source, centre, side):
        tile = source.resize((round(side*SCALE),)*2, Image.Resampling.LANCZOS)
        x = round(centre[0]*SCALE-tile.width/2)
        y = round(centre[1]*SCALE-tile.height/2)
        self.image.paste(tile, (x,y), tile)

    def header(self, section, title, caption):
        self.text((64, 40), f"TARTARUS DECK   /   {section}", 17, TEAL, "Sans-Bold")
        self.text((61, 86), title, 53, BRIGHT, "Serif")
        self.text((64, 164), caption, 23, MUTED)
        self.line([(64, 213), (1376, 213)], LINE)

    def save(self, path):
        self.image.resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS).save(
            path, optimize=True)


def starter_keys():
    layout = (ADDON/"Layout.lua").read_text(encoding="utf-8-sig")
    match = re.search(r"^T\.grid\s*=\s*\{([^}]*)\}", layout, re.MULTILINE)
    if not match:
        raise ValueError("The starter-grid declaration changed in Layout.lua")
    keys = [int(n) for n in re.findall(r"\d+", match.group(1))]
    if len(keys) != 15:
        raise ValueError("Expected the 5 × 3 starter layout")
    return keys


def keypad(f, x, y, keys, colour, *, active, pitch=37):
    """Draw physical key numbers with an accent on the example key, 02."""
    width = 5*pitch + 12
    height = 3*pitch + 12
    f.box((x,y,x+width,y+height), "#0e1a22",
          colour if active else "#344a54", width=3 if active else 1, radius=8)
    for i, n in enumerate(keys):
        a = x + 8 + (i%5)*pitch
        b = y + 8 + (i//5)*pitch
        c = pitch - 5
        example = n == keys[0]
        f.box((a,b,a+c,b+c), colour if example else "#1a2c36",
              colour if example else "#3b515a", radius=4)
        f.text((a+c/2,b+c/2), f"{n:02}", 15,
               "#112028" if example else "#bacbcf", "Sans-Bold" if example else "Sans", "mm")
    return width


def modes(f, out):
    keys = starter_keys()
    f.header("PANELS", "What happens when you hold Shift?",
             "Both modes use the same physical keys. Choose how their actions appear on screen.")
    f.box((64,242,1376,516), SURFACE, radius=12)
    f.text((91,270), "Native zones", 36, BRIGHT, "Serif")
    f.text((92,329), "All four zones stay", 23, MUTED)
    f.text((92,363), "on screen. Shift gets", 23, MUTED)
    f.text((92,397), "the active border.", 23, MUTED)
    zones = [("Native",TEAL), ("Shift",GOLD), ("Ctrl","#86c4e9"), ("Alt","#bbabdf")]
    for idx, (label,colour) in enumerate(zones):
        x = 400 + idx*241
        f.text((x+98,278), label, 22, colour if idx == 1 else MUTED,
               "Sans-Bold" if idx==1 else "Sans", "mt")
        keypad(f,x,320,keys,colour,active=(idx==1))
        if idx==1:
            f.text((x+98,463), "Shift held", 19, GOLD, anchor="mt")
    f.box((64,535,1376,798), SURFACE, radius=12)
    f.text((91,565), "Focus", 36, BRIGHT, "Serif")
    f.text((92,622), "One panel stays in", 23, MUTED)
    f.text((92,656), "place. Holding Shift", 23, MUTED)
    f.text((92,690), "swaps its actions.", 23, MUTED)
    x1, x2, y = 432, 846, 618
    f.text((x1,572), "No modifier", 22, TEAL, "Sans-Bold")
    f.text((x2,572), "Shift held", 22, GOLD, "Sans-Bold")
    keypad(f,x1,y,keys,TEAL,active=True)
    keypad(f,x2,y,keys,GOLD,active=True)
    arrow_y = 675
    f.line([(667,arrow_y),(802,arrow_y)], MUTED, 2)
    f.line([(789,arrow_y-8),(802,arrow_y),(789,arrow_y+8)], MUTED, 2)
    f.text((733,697), "Hold Shift", 18, MUTED, anchor="mt")
    f.text((x1,755), "Key 02 → Bar 6 · slot 1", 18, BRIGHT)
    f.text((x2,755), "Key 02 → Bar 6 · slot 7", 18, BRIGHT)
    f.text((64,840), "Example uses the Analog preset’s starting assignments. Numbers on the grid are keypad positions.",
           20, MUTED)
    f.save(out/"gallery-panel-modes.png")


def crop_tile(img, i, cols, rows):
    w,h=img.width//cols,img.height//rows
    x,y=i%cols*w,i//cols*h
    return img.crop((x,y,x+w,y+h)).convert("RGBA")


def ink(tile, colour):
    # These WoW textures are neutral, then tinted for the selected marker.
    result=ImageOps.colorize(ImageOps.grayscale(tile), "#071218", colour).convert("RGBA")
    result.putalpha(tile.getchannel("A"))
    return result


def compass(f, out):
    f.header("COMPASS", "Calibrate your forward direction",
             "The Windows companion measures your forward angle. Rotation preserves how far you push.")
    # CompassFaces index 11 and CompassPointers column 3, rows 2/3 match
    # StickCompass.lua's Hairline dial and its physical/corrected pointers.
    with Image.open(ADDON/"CompassFaces.tga") as atlas:
        dial = crop_tile(atlas, 11, 4, 4)
    with Image.open(ADDON/"CompassPointers.tga") as atlas:
        tip_physical = crop_tile(atlas, 19, 8, 4)
        tip_corrected = crop_tile(atlas, 27, 8, 4)
    options = [(392, 24, BLUE, "Physical", "Your natural forward push", tip_physical),
               (1048, 0, GREEN, "Corrected", "The same push after calibration", tip_corrected)]
    for x, deg, tint, label, caption, tip in options:
        left = x-326
        f.box((left,244,left+652,691), SURFACE, radius=12)
        f.text((left+29,270), label, 31, tint, "Serif")
        f.text((left+621,279), f"{deg}°", 25, tint, "Sans-Bold", "rt")
        centre=(x,468)
        f.tile(dial,centre,278)
        f.text((x,316),"FWD",15,MUTED,"Sans-Bold","mt")
        travel=.75*115
        a=math.radians(deg)
        end=(x+travel*math.sin(a),centre[1]-travel*math.cos(a))
        f.line([centre,end],tint,2)
        arrow=ink(tip,tint).rotate(-deg,Image.Resampling.BICUBIC,expand=False)
        f.tile(arrow,end,49)
        f.circle(centre,3,tint)
        f.text((x,630),caption,22,BRIGHT,anchor="mt")
    f.box((64,714,1376,838), "#142c2e", radius=10)
    f.text((92,741), "Set my forward", 26, TEAL, "Sans-Bold")
    f.text((92,787), "Centre the stick, then hold your comfortable forward direction until the companion captures it.",
           22, BRIGHT)
    f.text((64,861), "Illustrated at 75% stick travel with a 24° forward offset.", 18, MUTED)
    f.save(out/"gallery-compass.png")


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font-dir", type=Path)
    parser.add_argument("--output-dir", type=Path, default=ROOT/"docs"/"images")
    args=parser.parse_args()
    args.output_dir.mkdir(parents=True,exist_ok=True)
    fonts=locate_fonts(args.font_dir)
    modes(Figure(fonts),args.output_dir)
    compass(Figure(fonts),args.output_dir)


if __name__=="__main__":
    main()
