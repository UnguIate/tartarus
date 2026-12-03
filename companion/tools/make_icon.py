"""Build apphost and Windows notification-area artwork from the Tartarus Deck mark."""
from io import BytesIO
from pathlib import Path
import struct

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs/images/project-icon.png"
OUTPUT = ROOT / "companion/Windows/TartarusDeck.ico"
# Pixel-aligned keys preserve a visible gap at each shell scale.
SMALL = {
    16: (3, 2, 3, 2, 2, 5, 3, 12, 6),
    20: (4, 3, 3, 2, 2, 5, 3, 15, 6),
    24: (5, 3, 3, 3, 2, 5, 4, 18, 8),
    32: (5, 3, 4, 4, 4, 7, 5, 24, 10),
}


def tray(size):
    cols, rows, width, height, left, top, pitch_y, underline_y, underline_w = SMALL[size]
    smooth = 8
    base = Image.new("RGBA", (size * smooth, size * smooth))
    d = ImageDraw.Draw(base)
    d.ellipse((2, 2, base.width-3, base.height-3), fill="#12252B", outline="#E6AB51", width=smooth)
    im = base.resize((size, size), Image.Resampling.LANCZOS)
    d = ImageDraw.Draw(im)
    for row in range(rows):
        for col in range(cols):
            x, y = left + col*(width+1), top + row*pitch_y
            d.rectangle((x,y,x+width-1,y+height-1), fill="#F5C573")
            if height > 2:
                d.line((x,y+height-1,x+width-1,y+height-1), fill="#E3A54C")
    x = (size-underline_w)//2
    d.rectangle((x,underline_y,x+underline_w-1,underline_y+(1 if size >= 24 else 0)), fill="#5BE3C2")
    return im


def large(source, size):
    im = source.copy()
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).ellipse((43,43,597,597), fill=255)
    im.putalpha(mask)
    thumb = im.crop((40,40,600,600)).resize((size,size),Image.Resampling.LANCZOS)
    if size <= 64:
        x, y = round(.4*size), round(.7*size)
        ImageDraw.Draw(thumb).rectangle((x,y,size-x-1,y+1), fill="#5BE3C2")
    return thumb


def encode(im):
    buffer = BytesIO()
    if im.width == 256:
        im.save(buffer, format="PNG", optimize=True)
        return buffer.getvalue()
    im.save(buffer, format="ICO", sizes=[im.size], bitmap_format="bmp")
    # Use a standard 32-bit DIB and an explicit 1bpp transparency mask; some readers
    # use the mask even for colour icons. ICO rows are bottom-up and DWORD aligned.
    data = buffer.getvalue()[22:22+40+im.width*im.height*4]
    stride = (im.width+31)//32*4
    mask = bytearray(stride*im.height)
    for y in range(im.height):
        for x in range(im.width):
            if im.getpixel((x,im.height-y-1))[3] == 0:
                mask[y*stride+x//8] |= 128 >> (x%8)
    return data+mask


def main():
    source = Image.open(SOURCE).convert("RGBA")
    sizes = (16,20,24,32,40,48,64,96,128,256)
    frames = [encode(tray(n) if n in SMALL else large(source,n)) for n in sizes]
    table = bytearray(struct.pack("<HHH",0,1,len(sizes)))
    offset = 6+16*len(sizes)
    for n,data in zip(sizes,frames):
        table.extend(struct.pack("<BBBBHHII", n%256,n%256,0,0,1,32,len(data),offset))
        offset += len(data)
    OUTPUT.write_bytes(table+b"".join(frames))


if __name__ == "__main__":
    main()
