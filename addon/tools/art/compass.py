"""Render the original compass faces and pointers to WoW RGBA TGA atlases.

Build with Python, Pillow and resvg-py. All geometry uses a 128-unit design
space. Locked ordering matches StickCompass.lua. Nothing is rendered in-game.
"""
from io import BytesIO
from pathlib import Path
from math import cos, pi, sin

from PIL import Image
from resvg_py import svg_to_bytes

DEST = Path(__file__).resolve().parents[2] / "TartarusDeck"


def path(d, stroke="none", width=1, fill="none", opacity=1):
    return (f'<path d="{d}" stroke="{stroke}" stroke-width="{width}" fill="{fill}" '
            f'opacity="{opacity}" stroke-linejoin="round" stroke-linecap="round"/>')


def circle(r, stroke="none", width=1, fill="none", opacity=1):
    return (f'<circle cx="0" cy="0" r="{r}" fill="{fill}" stroke="{stroke}" '
            f'stroke-width="{width}" opacity="{opacity}"/>')


def repeat(art, count, offset=0):
    return "".join(f'<g transform="rotate({offset + i * 360/count})">{art}</g>' for i in range(count))


def ticks(count, outer, length, ink, width, offset=0):
    return repeat(path(f"M0 {-outer}v{length}", ink, width), count, offset)


def segment(radius, a, b):
    def point(deg):
        angle = deg * pi/180
        return f"{radius*sin(angle):.3f},{-radius*cos(angle):.3f}"
    return f"M{point(a)}A{radius},{radius} 0 {int(b-a>180)} 1 {point(b)}"


def segmented(r, count, cover, color, width, offset=0):
    return repeat(path(segment(r, -cover/2, cover/2), color, width), count, offset)


def ring_field(r, opacity):
    return circle(r, fill="url(#field)", opacity=opacity)


def clean():
    return (ring_field(57,.70) + circle(56.7,"#091623",2.8) + circle(56.6,"#9bb4c1",1.4) +
            ticks(12,54,2.3,"#83a3b2",.85) + ticks(4,54,6.2,"#dae5ec",1.7) +
            path("M-2.8 -55.4L0 -59.2L2.8 -55.4Z",fill="#eef7fe") + circle(1.7,fill="#ecf7fb"))


def whisper():
    arcs = segmented(53.5,4,24,"#101824",2.5) + segmented(53.5,4,24,"#d1dce2",1.05)
    return arcs + ticks(4,53.5,3.5,"#d1dce2",1.3) + circle(1.6,"#132029",1.25,"#d3e0e8")


def ranger():
    bracket = path("M-17 -51L-9 -56H9L17 -51", "#0b180e", 4.5)
    bracket += path("M-17 -51L-9 -56H9L17 -51", "#acc37a", 2)
    bracket += path("M-11 -49L-7 -52H7L11 -49", "#7a925a", 1.15)
    reticle = path("M0 -48V-37M-3 -38H3M0 -14V-7","#bdd47f",1.6)
    return (ring_field(55,.66) + circle(50,"#778a50",.9) + repeat(bracket+reticle,4) +
            ticks(32,48,2,"#8da062",.95) + segmented(23,4,33,"#9bac68",.8,45) +
            circle(2.2,"#29341c",1.4,"#d9e695"))


def survey():
    field = ring_field(56,.85) + circle(57,"#32586c",2) + circle(55.5,"#84c9d5",.95)
    grid = []
    for n in (-24,-12,0,12,24):
        end = (37**2-n*n)**.5
        grid.append(path(f"M{n},{-end}V{end} M{-end},{n}H{end}","#527384",.55,opacity=.5))
    vernier = ticks(60,52.5,2.3,"#79a8af",.64) + ticks(12,53,5,"#b6e1e4",1.15)
    track = segmented(47,4,63,"#6296a7",1.25) + segmented(45,4,21,"#a3cfda",.75,45)
    index = path("M-2.6 -55.5L0 -60.5L2.6 -55.5Z",fill="#ecad62")
    return field + "".join(grid) + vernier + track + index + circle(2.6,"#cde2e7",.9)


def sun():
    # Hammered brass rim, chased undercuts and a four-lobed sunburst.
    rim = ring_field(53,.82) + circle(52,"#2a180c",5.2) + circle(52,"url(#gold)",3.3) + circle(49.6,"#d8a85b",.75)
    crown = path("M-16 -49Q-5 -50 0 -62Q5 -50 16 -49L8 -46L3 -48L0 -42L-3 -48L-8 -46Z",
                 "#51301d",1.3,"url(#gold)")
    crown += path("M0 -60V-46M-13 -49L-3 -51M13 -49L3 -51","#fff0ac",.85)
    gem = path("M-2.8 -51.5L0 -56L2.8 -51.5L0 -48Z","#6a431d",.65,"#9fe2d2")
    inlay = repeat(path("M-9 -47Q-5 -43 0 -47Q4 -50 8 -45","#e1bc75",1.15),8,22.5)
    points = repeat(path("M0 -30L2 -8L0 -3L-2 -8Z",fill="#c79b54",opacity=.30),4,45)
    return rim + inlay + points + repeat(crown+gem,4) + repeat(path("M0 -55L3 -51L0 -48L-3 -51Z","#523621",1,"url(#gold)"),4,45) + circle(2.3,"#c99f50",.85,"#ffe8a0")


def arcane():
    field = ring_field(53,.72)
    field += circle(51,"#231536",3.2) + circle(51,"url(#lilac)",1.85) + circle(44,"#ad87df",.85)
    orbit = path("M0 -38L33 19H-33Z M0 38L-33 -19H33Z","#9781c6",.7,opacity=.37)
    runes = [path("M-3 -48L0 -46L2 -49 M0 -46V-44","#e6cbff",1.55),
             path("M-3 -45L0 -49L3 -45M-1 -46H1","#b8a0e7",1.5),
             path("M-3 -48Q-2 -44 2 -45L1 -48","#f2caff",1.4)]
    around = "".join(repeat(rune,4,15+i*28) for i,rune in enumerate(runes))
    stone = path("M0 -62L5 -54L0 -44L-5 -54Z","#452657",1.15,"url(#lilac)") + path("M0 -61L.2 -53L-4 -54Z",fill="#f7e5ff") + path("M.2 -53L4 -54L0 -46Z",fill="#7753bd")
    filigree = path("M-16 -51Q-8 -57 -4 -51M16 -51Q8 -57 4 -51","#b696e9",1.15)
    return field + orbit + around + repeat(stone+filigree,4) + circle(2.1,fill="#e3c2ff")


def grove():
    field = ring_field(52,.64) + circle(50,"#3d3821",2.4) + circle(50,"url(#vine)",1.3)
    sprig = path("M-33 -36Q-7 -58 25 -44 M-20 -44Q-29 -43 -32 -49 M4 -50Q13 -53 15 -57",
                 "#60563a",2)
    sprig += path("M-33 -36Q-7 -58 25 -44","#b6ad71",.8)
    leaf = path("M0 0Q3 -6 11 -7Q9 0 0 0Z","#334535",.85,"url(#vine)")
    leaf += path("M1 -1L9 -6","#c3d894",.7)
    for x,y,a in ((-30,-39,-95),(-20,-45,-100),(-12,-48,-65),(1,-50,-20),(11,-49,33),(18,-47,48)):
        sprig += f'<g transform="translate({x} {y}) rotate({a})">{leaf}</g>'
    pearl = path("M0 -60Q6 -54 0 -50Q-6 -54 0 -60Z","#5a5933",1,"url(#amber)")
    veins = segmented(45.5,4,42,"#a0a96e",.8,35)
    return field + veins + repeat(sprig,4,3) + repeat(pearl,4) + circle(2,"#b0c78d",.8,"#778f68")


def frost():
    ring = ring_field(53,.80) + circle(50.8,"#1b3444",5) + segmented(51.2,8,42,"url(#steel)",3)
    rivets = repeat(path("M-3 -50L0 -54L3 -50L0 -47Z","#294658",1,"#a8d8e3"),8,22.5)
    ice = path("M-11 -46L-8 -57L-3 -52L0 -63L5 -51L9 -55L12 -45L4 -48L0 -41L-3 -47Z",
               "#243751",1.15,"url(#ice)")
    ice += path("M0 -61V-47L-3 -51Z M-8 -55L-5 -48L-9 -49Z",fill="#e3faff")
    ice += path("M0 -47L4 -50L1 -43Z",fill="#5685ac")
    runes = repeat(path("M-3 -43L0 -47V-41M0 -44L3 -46", "#91dbe4",1.05),8,22.5)
    return ring + rivets + runes + repeat(ice,4) + segmented(43,4,38,"#638eaa",.7,45) + circle(2,"#c9ebf3",.9,"#6e98af")


def cardinal():
    # Four free-standing fixed marks. No ground plane, hub, ring or intercardinals.
    mark = "M0 -57V-50"
    return repeat(path(mark,"#141923",3.8) + path(mark,"#e4eaf0",1.8),4)


def pinpoint():
    dots = '<g transform="translate(0 -52)">'+circle(2.3,"#142229",1.5,"#d5e8ea")+'</g>'
    north = path("M0 -56L3.4 -52L0 -48L-3.4 -52Z","#12212a",1.4,"#f1f5f6")
    return repeat(dots,4) + north + circle(1.25,"#17232d",1.1,"#bcd1d4")


def crosshair():
    marks = "M0 -44V-30 M-3.3 -30H3.3"
    return repeat(path(marks,"#152129",3.1) + path(marks,"#c2d8dc",1.45),4)


def hairline():
    return (segmented(53,4,80,"#172029",2.1) + segmented(53,4,80,"#becbd3",1.05) +
            path("M0 -56.5V-49","#1d2832",2.6) + path("M0 -56.5V-49","#fff4ce",1.3))


def glint():
    spark = "M0 -24Q1.1 -3.2 3 -2L18 0Q3 1.5 2 3L0 24Q-1.1 3.2 -3 2L-18 0Q-3 -1.5 -2 -3Z"
    return circle(24,fill="url(#glow)") + path(spark,fill="url(#glint)") + circle(2.5,fill="white")


def plain_ring():
    # The ticks join the inside of the rail. Its outer silhouette stays round.
    tick = "M0 -53.4V-45.8"
    markers = repeat(path(tick,"#191b1e",3.1,opacity=.88) + path(tick,"#f6f7f8",1.85),4)
    return markers + circle(54,"#191b1e",2.2,opacity=.72) + circle(54,"#f1f2f3",1.18,opacity=.90)


def eight_ticks():
    def mark(length, width):
        shape = f"M0 -56v{length}"
        return path(shape,"#191b1e",width+1.3,opacity=.74) + path(shape,"#f1f2f3",width,opacity=.92)
    return repeat(mark(7.5,1.75),4) + repeat(mark(3.75,1.45),4,45)


def mirrored(art):
    return art + '<g transform="scale(-1 1)">'+art+'</g>'


def metal(outline, width=1.65):
    return path(outline,"#1c2129",width,"url(#blade)")


# Each moving glyph balances around x=0. Light runs down the central spine or
# appears on both edges; a lateral highlight mustn't read as a second heading.
def moonblade():
    blade = "M0 -39Q3 -21 8 -15Q15 -6 25 -18Q24 -2 11 4Q6 6 3 13H-3Q-6 6 -11 4Q-24 -2 -25 -18Q-15 -6 -8 -15Q-3 -21 0 -39Z"
    edge = path("M1 -29Q6 -7 14 -9Q18 -9 21 -12Q17 -4 10 -3Q5 -3 2 -10Z",fill="#f7f9fb")
    hilt = path("M0 8V29","#1e2630",5.7)+path("M0 8V29","#aeb5bb",2.9)
    pommel = metal("M0 25L5 31L0 38L-5 31Z",1.5)+path("M0 27V34","#fff",1.1)
    return (hilt + pommel + metal(blade) + mirrored(edge) +
            path("M0 -36L2.2 -12L0 5L-2.2 -12Z",fill="white") +
            path("M-3 10H3M-2 19H2M-2 23H2","#e9edef",1.25))


def wayfinder():
    shaft = path("M0 -24V36","#20262c",5.6) + path("M0 -24V36","#d2d7d9",2.8)
    head = metal("M0 -39L15 -15L6 -17L0 -8L-6 -17L-15 -15Z")
    head += path("M0 -36L3 -21L0 -13L-3 -21Z",fill="#fff")
    plume = metal("M1 8L11 17L14 24L6 21L13 30L15 36L7 32L1 26Z",1.45)
    plume += path("M3 13L10 20M3 23L10 29","#eff3f5",1.15)
    return shaft + mirrored(plume) + head + path("M-2 -7H2M-2 -3H2","#7f898e",1.5)


def soulshard():
    body = metal("M0 -39L14 -16L11 -2L0 11L-11 -2L-14 -16Z")
    facets = path("M0 -36L6 -15L0 -10L-6 -15Z",fill="#f7fafb")
    facets += mirrored(path("M1 -35L12 -16L7 -16Z M7 -14L12 -14L2 5Z",fill="#89949b"))
    facets += path("M-11 -15L0 -10L11 -15 M0 -10V6","#f3f8f8",1)
    shard = metal("M10 5L19 -3L17 10L9 18Z",1.3) + path("M11 13L17 1","#e2e9ed",1)
    tail = metal("M0 16L5 22L0 31L-5 22Z",1.3) + path("M0 33L2.2 36L0 39L-2.2 36Z",fill="#d0d8df")
    return body + facets + mirrored(shard) + tail


def wisp():
    # The middle and both trailing curls meet on explicitly paired paths.
    flame = "M0 -39C-2 -27 -12 -21 -11 -11Q-16 -13 -17 -20C-22 -5 -13 1 -9 8Q-5 15 -9 22Q-1 17 0 7Q1 17 9 22Q5 15 9 8C13 1 22 -5 17 -20Q16 -13 11 -11C12 -21 2 -27 0 -39Z"
    wake = mirrored(path("M12 6Q19 14 10 23Q6 27 6 32Q14 27 17 21Q21 12 12 6Z","#26313b",.9,"#a7b3be",.82))
    core = path("M0 -33C-1 -22 -8 -14 -6 -7Q-5 -2 0 2Q5 -2 6 -7C8 -14 1 -22 0 -33Z",fill="#fff")
    embers = path("M0 17L3 22L0 28L-3 22Z M0 31L2 35L0 39L-2 35Z",fill="#dae4e9")
    return wake + metal(flame,1.3) + core + embers


def needle():
    return metal("M0 -38L4.8 -1L2 3V36H-2V3L-4.8 -1Z",1.7) + path("M0 -26V25","#fff",1.3)


def chevron():
    shape = "M0 -23L26 6V22L0 -7L-26 22V6Z"
    return path(shape,"#202831",1.8,"#f1f4f5")


def kite():
    shape = "M0 -34L17 3L0 23L-17 3Z"
    return (path(shape,"#202831",1.8,"#eff1f3") + path("M-15 3L0 10L15 3L0 21Z",fill="#77848b") +
            path("M0 27L3 30L0 34L-3 30Z",fill="#d4dadc"))


def lance():
    shape = "M0 -36L15 22L0 12L-15 22Z M0 12V35"
    return path(shape,"#222934",5.2) + path(shape,"#f2f5f5",2.6)



GRADIENTS = {
    "gold": ["#fff4b4","#bc883d","#ffdc78","#906334","#ebca7d"],
    "lilac": ["#e8d9ff","#9170c9","#efbbff","#665297","#d3b8f9"],
    "vine": ["#d7cf91","#6e925b","#bdd19a","#4a7450"],
    "amber": ["#fff2ac","#d8b171","#90af8d"],
    "steel": ["#cddce7","#597386","#a7c5d1","#425161"],
    "ice": ["#f4ffff","#81cde4","#b8e6f5","#597fa2"],
}
DEFS = '<radialGradient id="field"><stop stop-color="#0b1720" stop-opacity=".34"/><stop offset=".72" stop-color="#101c26" stop-opacity=".40"/><stop offset="1" stop-color="#091117" stop-opacity=".93"/></radialGradient>'
DEFS += ('<linearGradient id="blade" x1="0" x2="0" y1="0" y2="1">'
         '<stop stop-color="#fafcfd"/><stop offset=".34" stop-color="#c5cbd0"/>'
         '<stop offset=".52" stop-color="#879098"/><stop offset=".72" stop-color="#d4dbe0"/>'
         '<stop offset="1" stop-color="#919ca4"/></linearGradient>'
         '<radialGradient id="glow"><stop stop-color="white" stop-opacity=".9"/>'
         '<stop offset=".25" stop-color="white" stop-opacity=".42"/>'
         '<stop offset=".65" stop-color="white" stop-opacity=".08"/>'
         '<stop offset="1" stop-color="white" stop-opacity="0"/></radialGradient>'
         '<radialGradient id="glint"><stop stop-color="white"/><stop offset=".34" stop-color="white" stop-opacity=".94"/>'
         '<stop offset="1" stop-color="white" stop-opacity="0"/></radialGradient>')
for key, colors in GRADIENTS.items():
    DEFS += f'<linearGradient id="{key}" x1="0%" y1="0%" x2="70%" y2="100%">'
    DEFS += "".join(f'<stop offset="{i/(len(colors)-1):.3f}" stop-color="{c}"/>' for i,c in enumerate(colors)) + '</linearGradient>'


def sprite(body, size, units):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
           f'viewBox="{-units/2} {-units/2} {units} {units}"><defs>{DEFS}</defs>{body}</svg>')
    return Image.open(BytesIO(svg_to_bytes(svg_string=svg))).convert("RGBA")


# The physical indicator is hollow; the output has a solid tip. These small
# silhouettes stay within a 9.5-unit radius, including their outer keyline.
POINTERS = [
    ("M0 -7.8L5.9 5.5L0 3.4L-5.9 5.5Z", "M0 -6L1.5 1L0 2.6L-1.5 1Z"),
    ("M0 -7L3.8 3.3L0 6.6L-3.8 3.3Z", "M0 -5.4L1.4 2.3L0 4.4L-1.4 2.3Z"),
    ("M0 -7.4L6 1.8V5.5L0 .4L-6 5.5V1.8Z", "M0 -6L4.3 -.6L0 -2L-4.3 -.6Z"),
    ("M0 -7.6L4.2 -1L2.8 6.3H-2.8L-4.2 -1Z", "M0 -6L2 -1L0 .8L-2 -1Z"),
    ("M0 -7.8L2.7 -.8L6.3 1.3L2.7 2.5L0 7L-2.7 2.5L-6.3 1.3L-2.7 -.8Z", "M0 -6L1.7 .1L0 4.2L-1.7 .1Z"),
    ("M0 -7.7L5.1 -.4L0 7.1L-5.1 -.4Z", "M0 -5.8L2.3 -.5L0 1.5L-2.3 -.5Z"),
    ("M0 -7.7Q4.6 -4.2 4.6 -.8Q4.6 3 0 7.1Q-4.6 3 -4.6 -.8Q-4.6 -4.2 0 -7.7Z", "M0 -5.4Q1.45 -2.2 0 3.5Q-1.45 -2.2 0 -5.4Z"),
    ("M0 -7.8L3.2 -1.1L5.3 .6L2 4L0 7.2L-2 4L-5.3 .6L-3.2 -1.1Z", "M0 -6.1L1.9 -.3L0 2.6L-1.9 -.3Z"),
    ("M0 -7.7L4.7 1.8L1.8 .6V6.4H-1.8V.6L-4.7 1.8Z", "M0 -4.8L.9 -.3H-.9Z"),
    ("M0 -7.1Q5.1 -.9 4 2.3Q3.2 5.3 0 5.5Q-3.2 5.3 -4 2.3Q-5.1 -.9 0 -7.1Z", "M0 -5L1.2 -.8H-1.2Z"),
    ("M0 -6.8L6.3 1.5V5L0 -.5L-6.3 5V1.5Z", "M0 -4.9L2.1 -2.5L0 -3L-2.1 -2.5Z"),
    ("M0 -7.7L3.7 .9L1.5 5.8H-1.5L-3.7 .9Z", "M0 -5L1.2 .2H-1.2Z"),
]

FACES = (clean,whisper,ranger,survey,sun,arcane,grove,frost,cardinal,pinpoint,crosshair,hairline)
ARROWS = (moonblade,wayfinder,soulshard,wisp,needle,chevron,kite,lance)


def main():
    faces = Image.new("RGBA",(2048,2048))
    pointers = Image.new("RGBA",(1024,512))
    for index, design in enumerate(FACES):
        faces.paste(sprite(design(),512,128),((index%4)*512,(index//4)*512))
        shape, bevel = POINTERS[index]
        outline = path(shape,"#172029",2.55) + path(shape,"#f4f8fa",1.2)
        solid = path(shape,"#172029",1.55,"url(#blade)") + path(bevel,fill="#fff")
        x,y = (index%8)*128,(index//8)*256
        pointers.paste(sprite(outline,128,28),(x,y))
        pointers.paste(sprite(solid,128,28),(x,y+128))
    for col, design in enumerate((glint,plain_ring,eight_ticks)):
        faces.paste(sprite(design(),512,128),(col*512,3*512))
    arrows = Image.new("RGBA",(2048,1024))
    for index, design in enumerate(ARROWS):
        arrows.paste(sprite(design(),512,128),((index%4)*512,(index//4)*512))
    arrows.save(DEST/"CompassArrowheads.tga")
    faces.save(DEST/"CompassFaces.tga")
    pointers.save(DEST/"CompassPointers.tga")


if __name__ == "__main__":
    main()
