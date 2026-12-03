"""Check the shipped compass textures at runtime sampling sizes. Requires Pillow."""
from pathlib import Path
from math import atan2, ceil, cos, degrees, floor, hypot, radians, sin, sqrt
from PIL import Image, ImageChops, ImageDraw, ImageOps, ImageStat

ADDON = Path(__file__).resolve().parents[1] / "TartarusDeck"


def tile(atlas, col, row, side):
    return atlas.crop((col*side, row*side, (col+1)*side, (row+1)*side))


def support(image):
    return image.getchannel("A").point(lambda a: 255 if a >= 16 else 0)


def check_pointer(image, label):
    alpha = support(image)
    size = image.width
    left, top, right, bottom = alpha.getbbox()
    cap = alpha.crop((0, top, size, top+max(1,(bottom-top)//30))).getbbox()
    assert abs(left+right-size) <= 2 and abs(cap[0]+cap[2]-size) <= 2, (label, "heading tip/pivot")
    safe = Image.new("L", image.size)
    draw=ImageDraw.Draw(safe)
    centre=(size-1)/2
    radius=size*.34
    for y in range(ceil(centre-radius),floor(centre+radius)+1):
        half=sqrt(radius**2-(y-centre)**2)
        draw.line((ceil(centre-half),y,floor(centre+half),y),fill=255)
    assert not ImageChops.subtract(alpha, safe).getbbox(), (label, "rotated texture crop")
    # Comparing both backgrounds detects off-centre outlines and offset shiny facets.
    for level in (0,255):
        flat=Image.alpha_composite(Image.new("RGBA",image.size,(level,level,level,255)),image)
        error=ImageStat.Stat(ImageChops.difference(flat,ImageOps.mirror(flat))).mean[:3]
        assert max(error)<.25, (label, "bilateral luminance", error)
    small=alpha.resize((32,32),Image.Resampling.LANCZOS)
    assert small.getextrema()[1]>=240 and small.getbbox(), (label, "lost at small size")
    return small


def ray_alpha(mask, angle):
    """Sample a one-pixel radial line through the centre of a square tile."""
    bearing = radians(angle)
    centre = (mask.width - 1) / 2
    return [mask.getpixel((round(centre+r*sin(bearing)), round(centre-r*cos(bearing))))
            for r in range(mask.width//2)]


def check_quiet_guides(faces):
    ring_face = tile(faces,1,3,512)
    ring = ring_face.getchannel("A")
    for angle in range(360):
        ink = [r for r,alpha in enumerate(ray_alpha(ring,angle)) if alpha>=16]
        assert ink and 217<=max(ink)<=222, ("broken rail or outward tick",angle)
        assert 6<=len([r for r in ink if r>=212])<=11, ("uneven rail",angle)
        if angle%90==0:
            assert 174<=min(ink)<=182 and len(ink)>=40, ("missing cardinal tick",angle)
        elif abs((angle+45)%90-45)>=3:
            assert 210<=min(ink) and len(ink)<=12, ("extra marking on ring",angle)

    # At 75% HUD scale a tick should read over both pale ground and dark terrain.
    diameter = round(116*.75)
    for background in (32,235):
        terrain = Image.new("RGBA",ring_face.size,(background,background,background,255))
        flat = Image.alpha_composite(terrain,ring_face).convert("L").resize((diameter,diameter),Image.Resampling.LANCZOS)
        for angle in (0,90,180,270):
            inside_rail = ray_alpha(flat,angle)[31:35]
            assert max(abs(p-background) for p in inside_rail)>=40, ("low tick contrast at 75%",angle,background)

    ticks = tile(faces,2,3,512).getchannel("A")
    for y in range(512):
        for x in range(512):
            if ticks.getpixel((x,y))<16:
                continue
            dx,dy = x-255.5, 255.5-y
            deviation = abs((degrees(atan2(dx,dy))+22.5)%45-22.5)
            assert 185<hypot(dx,dy)<234 and deviation<2.5, ("unexpected tick or ring",x,y)
    for angle in range(0,360,45):
        ink = [r for r,alpha in enumerate(ray_alpha(ticks,angle)) if alpha>=16]
        assert ink and 224<=max(ink)<=232, ("missing or misplaced tick",angle)
        assert (36<=len(ink)<=46 if angle%90==0 else 22<=len(ink)<=30), ("tick length",angle)
    small_ring = ring.resize((48,48),Image.Resampling.LANCZOS)
    small_ticks = ticks.resize((48,48),Image.Resampling.LANCZOS)
    assert all(max(ray_alpha(small_ring,a))>=50 for a in range(360)), "small ring too faint"
    assert all(max(ray_alpha(small_ticks,a))>=85 for a in range(0,360,45)), "lost tick at small size"


def check():
    arrows=Image.open(ADDON/"CompassArrowheads.tga")
    faces=Image.open(ADDON/"CompassFaces.tga")
    pointers=Image.open(ADDON/"CompassPointers.tga")
    assert arrows.size==(2048,1024) and faces.size==(2048,2048) and pointers.size==(1024,512)
    assert all(atlas.mode=="RGBA" for atlas in (arrows,faces,pointers))

    masks=[]
    for index in range(8):
        arrow=tile(arrows,index%4,index//4,512)
        mask=check_pointer(arrow,("arrow",index))
        # The horizontal balance is deliberate. Opposite bearings must look different.
        up_down=ImageStat.Stat(ImageChops.difference(mask,ImageOps.flip(mask))).sum[0]
        assert up_down>ImageStat.Stat(mask).sum[0]*.20, ("ambiguous bearing",index)
        masks.append(mask)
    for i in range(4,8):
        for j in range(i):
            difference=ImageStat.Stat(ImageChops.difference(masks[i],masks[j])).sum[0]
            union=ImageStat.Stat(ImageChops.lighter(masks[i],masks[j])).sum[0]
            assert difference/union>.25, ("similar small arrows",i,j)

    for index in range(12):
        x,y=index%8,2*(index//8)
        raw=tile(pointers,x,y,128)
        output=tile(pointers,x,y+1,128)
        check_pointer(raw,("physical",index))
        check_pointer(output,("corrected",index))
        # Physical arrows have an open core. The filled output must occupy that core.
        void=ImageChops.subtract(support(output),support(raw))
        assert void.getbbox() and ImageStat.Stat(void).sum[0]>255*40, ("raw vs output",index)

    for index in range(8,12):
        face=support(tile(faces,index%4,index//4,512))
        area=ImageStat.Stat(face).sum[0]/255
        assert 400<area<512**2*.11, ("minimal face field",index)
    cardinal=support(tile(faces,0,2,512))
    end=72
    allowed=Image.new("L",cardinal.size)
    draw=ImageDraw.Draw(allowed)
    for bounds in ((242,0,270,end),(242,512-end,270,512),(0,242,end,270),(512-end,242,512,270)):
        draw.rectangle(bounds,fill=255)
        assert cardinal.crop(bounds).getbbox(), ("missing cardinal",bounds)
    assert not ImageChops.subtract(cardinal,allowed).getbbox(), "extra marks on cardinal reference"
    glint=tile(faces,0,3,512).getchannel("A")
    assert glint.getpixel((256,256))==255 and 0<glint.getpixel((256,205))<200
    assert not glint.crop((0,0,140,512)).getbbox()
    check_quiet_guides(faces)
    print("Compass atlases passed 32 pointer symmetry and rotation checks, small-size silhouettes, four- and eight-way guides, cardinal ring and glint.")


if __name__=="__main__":
    check()
