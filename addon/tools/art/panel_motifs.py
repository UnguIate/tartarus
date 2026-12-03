"""Render ten tintable panel corners, their painted variants and a comparison at HUD scale.

Run with Pillow and resvg-py. The 128-unit tile has a 32-unit clasp, detachable
arms on its top and left, and a separately tinted inlay at (64,64).
"""
import argparse
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree

from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageFont, ImageOps
from resvg_py import svg_to_bytes

DEST = Path(__file__).resolve().parents[2] / "TartarusDeck" / "PanelMotifs.tga"

DEFS = """
<linearGradient id="metal" x2="0%" y2="100%">
  <stop stop-color="#fff"/><stop offset=".27" stop-color="#dadada"/><stop offset=".46" stop-color="#8c8c8c"/>
  <stop offset=".63" stop-color="#5e5e5e"/><stop offset="1" stop-color="#b9b9b9"/>
</linearGradient>
<linearGradient id="pearl" x2="70%" y2="100%">
  <stop stop-color="#fff"/><stop offset=".48" stop-color="#ececec"/><stop offset=".6" stop-color="#aaa"/>
  <stop offset="1" stop-color="#6b6b6b"/>
</linearGradient>
"""
METAL, PEARL = "url(#metal)", "url(#pearl)"


def material(svg, pigment):
    # The unpainted casting ignores this annotation and keeps its original grey ramp.
    return f'<g data-pigment="{pigment}">{svg}</g>'


# Dark outline, shadow, body, lit face and strongest highlight. Using materials
# on individual components lets a petal and its leaf keep different colours.
PIGMENTS = {
    "emerald": ("#0e3528","#136144","#218c50","#59ba65","#beeea1"),
    "spring": ("#21452a","#3d7030","#69a644","#a5d563","#e1f3a2"),
    "leaf":   ("#152e23","#29482f","#50814a","#9dc477","#dcf3a4"),
    "petal":  ("#472034","#a13764","#d95a90","#ff9cbb","#ffe2d8"),
    "honey":  ("#61350c","#ad6015","#eba62a","#ffda62","#fff4b5"),
    "fire":   ("#4c1422","#911b23","#ea4523","#ff982e","#ffe888"),
    "core":   ("#9c3810","#eb7113","#ffbc38","#fff29b","#ffffe2"),
    "storm":  ("#1b2849","#323d74","#5968a4","#91a4cf","#dbe6fa"),
    "spark":  ("#24449b","#465cd0","#6792f5","#75d7ff","#e0ffff"),
    "gold":   ("#52301b","#87521c","#bf8335","#f3c569","#fff0b1"),
    "velvet": ("#331d40","#4f286a","#864798","#bd77bf","#ecd4e0"),
    "ruby":   ("#4e152b","#832044","#ce3461","#ff7388","#ffd9c0"),
    "ribbon": ("#482956","#683a96","#b35fbc","#f0a1d9","#ffe2f1"),
    "silk":   ("#294357","#3b7f9b","#63bfcc","#abefeb","#e0fffa"),
    "plush":  ("#573728","#9b5a41","#c98767","#efc098","#ffead4"),
    "blush":  ("#682d46","#a24a68","#e77996","#ffb4c3","#ffe4e1"),
    "iron":   ("#262b32","#394249","#566776","#8e9daa","#d7dcd5"),
    "bone":   ("#584536","#826a4f","#b49a75","#e2cd99","#fff1cc"),
    "copper": ("#4b211b","#773729","#b56440","#e79563","#ffd09e"),
    "trace":  ("#102b36","#175359","#179b92","#48e8c9","#beffed"),
    "chip":   ("#0d192c","#1c3152","#344e73","#667db6","#adbff1"),
    "bark":   ("#38271f","#604332","#8a5b43","#b78156","#e5b486"),
    "cord":   ("#534629","#826e44","#ad9569","#dbc18b","#f5e4b8"),
    "chert":  ("#233a38","#3f5a50","#658377","#a3b6a2","#dce8cb"),
}

# Primary casting, pearl details and the independently composited clasp inlay.
PAINT = {
    "bloom": ("leaf","petal","honey"), "wildfire": ("fire","core","core"),
    "tempest": ("spark","spark","honey"), "regalia": ("gold","gold","ruby"),
    "starlight": ("ribbon","silk","honey"), "paws": ("plush","blush","blush"),
    "ironmaw": ("iron","bone","copper"), "circuit": ("trace","honey","trace"),
    "flint": ("bark","chert","chert"), "laurel": ("emerald","spring","spring"),
}
RAILS = ("#a9b96e","#f68a43","#84cfe3","#d9af62","#e5a6dc","#ebae9e","#b78067","#48c9ad","#c4ae7f","#67b668")


def paint_defs():
    defs = []
    for name, (_,dark,body,light,shine) in PIGMENTS.items():
        # Flame tips approach white, with saturated orange across the body and a red base.
        stops = ((0,shine),(.25,light),(.56,body),(1,dark)) if name in ("fire","core") else (
            (0,shine),(.25,light),(.52,body),(.72,dark),(1,light))
        bands = "".join(f'<stop offset="{at}" stop-color="{colour}"/>' for at,colour in stops)
        defs.append(f'<linearGradient id="{name}" x2="14%" y2="100%">{bands}</linearGradient>')
    return "".join(defs)


def coloured_shapes(svg, body, detail):
    shapes=ElementTree.fromstring("<g>"+svg+"</g>")
    def paint(element, pigment):
        pigment=element.attrib.pop("data-pigment",pigment)
        for attr in ("fill","stroke"):
            value=element.get(attr)
            if value in (METAL,PEARL):
                chosen=pigment or (body if value==METAL else detail)
                element.set(attr,f"url(#{chosen})")
            elif value and value.startswith("#"):
                dyes=PIGMENTS[pigment or body]
                lightness=int(value[1:3] if len(value)==7 else value[1]*2,16)
                tone=sum(lightness>=cut for cut in (64,115,180,231))
                element.set(attr,dyes[tone])
        for child in element:
            paint(child,pigment)
    paint(shapes,None)
    return ElementTree.tostring(shapes,encoding="unicode")


def path(d, fill=METAL, stroke="#262626", width=1.65):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'


def ink(d, colour="#f5f5f5", width=1.5):
    return path(d, "none", colour, width)


def line(d, width=3.2):
    return ink(d, "#252525", width+2) + ink(d, "#d5d5d5", width)


def dot(x, y, radius, fill=PEARL):
    return f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{fill}"/>'


def transform(svg, attr):
    return f'<g transform="{attr}">{svg}</g>'


def flower(x, y, radius):
    petal = path("M0 1C-2 4 -6 10 -3 12Q0 14 3 12C6 10 2 4 0 1Z", PEARL, "#282828", 1.05)
    petals = "".join(transform(petal,f"rotate({i*60})") for i in range(6))
    centre = material(dot(0,0,3.5,"#474747") + dot(0,0,2.1),"honey")
    return transform(material(petals,"petal") + centre,
                     f"translate({x} {y}) scale({radius/13})")


def bloom():
    arm = line("M22 18Q36 1 57 11T89 11Q104 5 127 6",2.8)
    arm += path("M34 9Q39 1 49 2Q45 10 34 9Z M53 13Q64 13 69 23Q58 23 53 13Z M78 13Q81 6 89 4Q89 12 78 13Z")
    arm += flower(48,10,9) + flower(72,12,6.8) + flower(96,8,4.8)
    clasp = flower(15.5,15.5,15)
    return arm, clasp, dot(15.5,15.5,3.25)


def wildfire():
    arm = path("M20 25C34 20 38 3 54 2C47 6 46 11 46 15C60 14 65 1 83 2C74 6 76 12 72 15C85 16 88 5 104 4C98 7 99 10 98 11L127 5V7C113 8 111 15 97 17C79 18 74 27 60 26C66 21 66 19 66 18C49 21 41 30 20 28Z")
    arm += path("M33 25Q42 17 56 15C49 21 48 24 33 25Z M71 22Q81 14 90 13Q85 19 71 22Z","#f8f8f8","none")
    clasp = path("M4 27C2 21 7 17 5 5C12 9 11 16 13 17C16 13 19 6 17 1C29 7 23 18 22 20C26 19 28 15 28 13C34 25 24 32 16 31Q8 33 4 27Z")
    core = path("M10 26Q9 22 13 17Q13 21 15 22Q20 18 20 14C23 23 20 29 15 29Q11 29 10 26Z",PEARL,"#555",1)
    return arm, clasp, core


def tempest():
    arm = path("M22 11L55 2L49 9L72 7L60 22L87 8L80 8L98 2H115L104 6L127 5V7L96 9L71 23L75 16L43 29L57 14L32 16L38 10L24 15Z")
    arm += ink("M36 10L53 4L47 11L67 9L59 18M85 5L98 3H109")
    clasp = path("M2 17C1 9 8 3 15 4Q22 -1 28 6C33 12 29 19 22 21L13 29L15 23C7 26 1 24 2 17Z")
    clasp += ink("M5 16Q6 9 13 10Q15 4 21 5Q26 6 26 10","#f6f6f6",2.1)
    bolt = path("M17 11L26 10L19 17L23 16L10 29L15 20L10 21Z",PEARL,"#454545",1.1)
    return arm, material(clasp,"storm"), bolt


def regalia():
    arm = line("M23 11C36 4 50 5 61 10Q75 17 88 9T112 5L127 6",3.4)
    arm += path("M36 9Q51 -5 62 6C69 12 63 18 57 15C55 12 57 10 60 10Q58 5 51 6Q42 7 36 12Z")
    arm += material(path("M66 12Q78 18 88 10C83 22 70 26 64 17Z"),"velvet")
    arm += "".join(dot(x,y,r) for x,y,r in ((43,15,2.4),(50,17,1.8),(99,7,2.7)))
    crown = path("M2 9L9 14L14 3L19 14L29 6L26 23L4 26Z")
    crown += path("M4 24L26 21L27 26L5 29Z") + ink("M6 25L24 23")
    crown += dot(2.8,8.7,2) + dot(14,3,2.3) + dot(28.5,6.4,2)
    return arm, crown, path("M11 17L14 12L18 16L15 21Z",PEARL,"#4e4e4e",.8)


def star(x, y, radius):
    shape = path("M0 -14L4 -4L14 -3L6 4L8 14L0 8L-10 13L-7 3L-14 -4L-4 -5Z",PEARL,"#2b2b2b",1.5)
    return transform(material(shape,"honey"),f"translate({x} {y}) scale({radius/14})")


def starlight():
    arm = path("M23 10C44 22 51 2 69 2C84 0 90 13 104 7Q113 4 127 5V7Q115 7 105 12C89 18 82 9 71 10C55 12 48 29 28 22Z")
    arm += path("M27 18Q45 30 60 17L53 26L45 25L39 30Z",PEARL)
    arm += ink("M35 18Q46 21 57 11Q66 4 74 5","#fff",1.9)
    arm += star(84,19,5) + star(110,2.5,2)
    clasp = star(15.8,15.3,14.5)
    return arm, clasp, path("M15 5L18 12L26 13L18 15L16 22L14 16L8 13L14 12Z",PEARL,"none")


def paws():
    arm = line("M23 11Q36 3 45 8Q57 16 70 9Q84 2 98 7Q109 9 127 6",2.3)
    heart = path("M0 0C-7 -7 -13 2 -6 8L0 13L7 6C14 -1 6 -7 0 0Z",PEARL)
    arm += transform(heart,"translate(45 10) rotate(-14)") + transform(heart,"translate(76 9) scale(.71) rotate(14)")
    arm += dot(95,7,2.1) + dot(101,7,1.5)
    pad = path("M7 22Q9 18 12 15Q15 11 18 15Q21 18 24 21C29 28 24 31 19 28Q16 26 12 29C6 32 3 28 7 22Z")
    for x,y,rx,ry,ang in ((5.5,14,3.3,4.7,-27),(11.3,7.8,3.5,5.3,-12),(19.5,7.2,3.5,5.2,12),(26.5,12.5,3.1,4.75,28)):
        pad += f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({ang} {x} {y})" fill="url(#pearl)" stroke="#292929" stroke-width="1.4"/>'
    return arm, pad, path("M10 24Q14 16 16 17Q19 17 20 21Q17 19 15 22Q12 25 10 24Z",PEARL,"none")


def ironmaw():
    arm = path("M22 2L60 3L66 6H95L104 4H127V7L101 9L94 13L84 13L78 26L74 12H61L49 31L45 13L30 16L23 23Z")
    arm += path("M31 4H56L60 7L33 11Z M47 13L55 11L49 25Z M76 12L81 11L78 21Z",PEARL,"#383838",.9)
    arm += dot(38,7,2.1,"#4b4b4b") + dot(68,8,2,"#353535")
    jaw = path("M2 2L23 1L31 10L24 13L31 16L25 22L21 17L17 29L12 22L8 31L3 26L4 11Z")
    jaw += material(path("M5 5L21 3L26 8L15 8L6 16Z",PEARL),"copper") + ink("M6 23L12 16L16 20","#666",2)
    stud = path("M9 8L15 6L18 10L15 15L9 14Z",PEARL,"#333",.9)
    return arm, jaw, stud


def circuit():
    arm = line("M22 5H42L50 13H70L78 5H127",2.1) + line("M27 13H37L48 24H62",1.9)
    arm += material(line("M68 19H79L84 14H96",1.6),"honey")
    for x,y in ((62,24),(96,14),(78,5)):
        arm += dot(x,y,3.5,"#292929") + dot(x,y,2.1)
    chip = path("M6 5H23L27 9V23L23 27H6L3 24V8Z","#515151","#303030",1.5)
    chip += ink("M7 8H21L23 10V22H8Z","#eee",1.6)
    for k in (9,15,21):
        chip += line(f"M{k} 1V4M{k} 28V31M1 {k}H3M27 {k}H31",1.5)
    return arm, material(chip,"chip"), path("M11 11H20V20H11Z",PEARL,"#2c2c2c",1)


def flint():
    arm = path("M20 13L41 6L60 7L85 3L95 5L127 4V8L92 9L85 8L61 13L43 12L22 19Z")
    arm += ink("M35 11L48 9L57 10M91 7L116 6","#f0f0f0",1.4)
    for x,y in ((45,9),(49,9),(53,9),(91,6),(95,6)):
        arm += material(ink(f"M{x-2} {y-5}l4 10","#3b3b3b",4.4) + ink(f"M{x-2} {y-5}l4 10","#d5d5d5",2.1),"cord")
    arm += path("M67 11L77 10L78 16L69 24L66 17Z",PEARL)
    flake = path("M2 2L14 5L18 4L20 9L23 9L24 15L28 17L28 22L24 21L21 28L17 26L13 23L10 21L7 17L6 12Z")
    flake += path("M4 4L15 10L18 16L13 14L10 16Z M15 8L19 10L22 15L17 13Z","#f0f0f0","none")
    flake += material(ink("M24 19L19 26M27 21L22 28","#4a4a4a",4.3) + ink("M24 19L19 26M27 21L22 28","#d8d8d8",1.8),"cord")
    return arm, material(flake,"chert"), path("M5 5L12 9L16 15L11 12Z",PEARL,"none")


def laurel():
    # Each lance-shaped blade attaches at (0,0). Mirror the sprig around each corner.
    blade = path("M0 0Q2 -7 10 -7Q18 -8 25 -11Q19 1 9 3Q4 4 0 0Z")
    blade += ink("M1 0Q11 -1 22 -9M9 -1L11 -5M13 -3L18 -3", "#eeeeee", 1.2)
    arm = line("M21 21C39 12 58 15 78 11T127 6", 2)
    for x,y,angle,scale,dy,pigment in (
        (31,17,-21,.97,1,"spring"), (37,16,12,.92,-1,"emerald"),
        (55,14,-14,.83,1,"emerald"), (63,13,11,.78,-1,"spring"),
        (80,11,-9,.66,1,"spring"), (90,9,13,.55,-1,"emerald"),
        (105,7,-4,.47,1,"emerald")):
        arm += transform(material(blade,pigment),f"translate({x} {y}) scale(1 {dy}) rotate({angle}) scale({scale})")
    # A broad folded leaf faces inward at the corner, with two rows of side veins.
    clasp = path("M2 2Q18 2 25 10C31 17 25 23 30 30Q16 27 9 21Q3 15 2 2Z")
    clasp += material(path("M3 3Q13 11 18 17L29 29Q17 26 10 20Q5 14 3 3Z",PEARL,"none"),"spring")
    clasp += ink("M4 4Q15 14 29 29M12 12L11 7M17 18L17 10M20 20L24 21M13 15L7 13", "#dedede", 1.25)
    inlay = ink("M10 10L16 16L23 23", "#eeeeee", 2)
    return arm, clasp, inlay


MOTIFS = (bloom,wildfire,tempest,regalia,starlight,paws,ironmaw,circuit,flint,laurel)


def render(native=False):
    atlas = Image.new("RGBA",(1024,1024))
    defs = paint_defs() if native else DEFS
    for index,motif in enumerate(MOTIFS):
        arm, clasp, inlay = motif()
        if native:
            casting,details,stone=PAINT[motif.__name__]
            arm=coloured_shapes(arm,casting,details)
            clasp=coloured_shapes(clasp,casting,details)
            inlay=coloured_shapes(inlay,stone,stone)
        body = arm + transform(arm,"matrix(0 1 1 0 0 0)") + clasp + transform(inlay,"translate(64 64)")
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="768" height="768" viewBox="0 0 128 128"><defs>{defs}</defs>{body}</svg>'
        hi = Image.open(BytesIO(svg_to_bytes(svg_string=svg))).convert("RGBA")
        atlas.paste(hi.resize((256,256),Image.Resampling.LANCZOS),(index%4*256,index//4*256))
    return atlas


def tint(piece, colour):
    result=ImageChops.multiply(piece.convert("RGB"),Image.new("RGB",piece.size,colour)).convert("RGBA")
    result.putalpha(piece.getchannel("A"))
    return result


def frame(tile, width, height, accent, active, reach=56):
    result = Image.new("RGBA",(width,height))
    c = min(round(reach*.46),width//2,height//2)
    rx, ry = min(round(reach*1.35),width//2), min(round(reach*1.35),height//2)
    # Compose the same textures and one-pixel highlight as the in-game renderer.
    gain = 1 if active else .80
    tile = tint(tile,(round(255*gain),)*3)
    tl = Image.new("RGBA",(rx,ry))
    clasp = tile.crop((0,0,64,64))
    clasp.alpha_composite(tile.crop((128,128,192,192)))
    tl.alpha_composite(clasp.resize((c,c),Image.Resampling.LANCZOS))
    if rx>c: tl.alpha_composite(tile.crop((64,0,256,64)).resize((rx-c,max(1,round((rx-c)/3))),Image.Resampling.LANCZOS),(c,0))
    if ry>c: tl.alpha_composite(tile.crop((0,64,64,256)).resize((max(1,round((ry-c)/3)),ry-c),Image.Resampling.LANCZOS),(0,c))
    draw=ImageDraw.Draw(result)
    weight=4 if active else 1
    gain=1 if active else .72
    rgb=ImageColor.getrgb(accent)
    rim=tuple(round(v*.18) for v in rgb)
    rail=tuple(round(v*gain) for v in rgb)
    highlight=tuple(round((v+(255-v)*.125)*gain) for v in rgb)
    trim=round(c*.8)
    for inset,stroke,shade in ((1,weight+2,rim),(2,weight,rail),(2,1,highlight)):
        for y in (inset,height-inset-stroke):
            draw.rectangle((trim,y,width-trim-1,y+stroke-1),fill=shade)
        for x in (inset,width-inset-stroke):
            draw.rectangle((x,trim,x+stroke-1,height-trim-1),fill=shade)
    result.alpha_composite(tl)
    result.alpha_composite(ImageOps.mirror(tl),(width-rx,0))
    result.alpha_composite(ImageOps.flip(tl),(0,height-ry))
    result.alpha_composite(ImageOps.flip(ImageOps.mirror(tl)),(width-rx,height-ry))
    return result


def preview(atlas, destination):
    board = Image.new("RGB",(578,98+102*len(MOTIFS)),"#101820")
    draw = ImageDraw.Draw(board)
    title, regular=ImageFont.load_default(size=22),ImageFont.load_default(size=15)
    draw.text((18,13),"Original-colour panel borders",fill="#eaf1f0",font=title)
    draw.text((123,54),"Resting · 1 px",fill="#b5c5cc",font=regular)
    draw.text((350,54),"Active · 4 px",fill="#f3ce8b",font=regular)
    draw.line((18,80,559,80),fill="#34434d")
    for index,motif in enumerate(MOTIFS):
        y=92+index*102
        draw.text((18,y+33),motif.__name__.capitalize(),font=regular,fill="#eaf1f0")
        tile_x,tile_y=index%4*256,index//4*256
        tile=atlas.crop((tile_x,tile_y,tile_x+256,tile_y+256))
        for col in range(2):
            sample = frame(tile,153,91,RAILS[index],bool(col))
            pos=(123+col*227,y)
            draw.rounded_rectangle((*pos,pos[0]+152,pos[1]+90),radius=3,fill="#17242d")
            for i in range(1,5):
                draw.line((pos[0]+i*30,pos[1]+4,pos[0]+i*30,pos[1]+86), fill="#263640")
            for i in range(1,3):
                draw.line((pos[0]+4,pos[1]+i*30,pos[0]+148,pos[1]+i*30), fill="#263640")
            board.paste(sample,pos,sample)
    board.save(destination)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview",type=Path)
    args=parser.parse_args()
    render().save(DEST)
    image=render(native=True)
    image.save(DEST.with_name("PanelMotifsColour.tga"))
    if args.preview:
        preview(image,args.preview)

