"""Check actual panel motif slices and their readability at default HUD size. Requires Pillow."""
from collections import Counter
from colorsys import rgb_to_hsv
from itertools import combinations
from pathlib import Path

from PIL import Image, ImageChops, ImageStat


def coverage(mask):
    return ImageStat.Stat(mask).sum[0]/255


def hud_colours(tile):
    # The default illustrated corner has a 26-pixel clasp and a 50 × 17-pixel arm.
    clasp=tile.crop((0,0,64,64)).resize((26,26),Image.Resampling.LANCZOS)
    clasp.alpha_composite(tile.crop((128,128,192,192)).resize((26,26),Image.Resampling.LANCZOS))
    arm=tile.crop((64,0,256,64)).resize((50,17),Image.Resampling.LANCZOS)
    hues=Counter()
    for piece in (clasp,arm):
        for r,g,b,alpha in piece.getdata():
            h,s,v=rgb_to_hsv(r/255,g/255,b/255)
            if alpha>120 and s>.2 and v>.27:
                hues[int(h*12)%12]+=1
    return hues


def check():
    atlas = Image.open(Path(__file__).resolve().parents[1]/"TartarusDeck"/"PanelMotifs.tga")
    native = Image.open(Path(atlas.filename).with_name("PanelMotifsColour.tga"))
    assert atlas.size==(1024,1024) and atlas.mode=="RGBA"
    assert native.size==atlas.size and native.mode=="RGBA"
    assert ImageChops.difference(atlas.getchannel("A"),native.getchannel("A")).getbbox() is None, "Artwork must register at every finish"
    # Pairs are 30-degree hue sectors, chosen for the visible materials in each motif.
    pigments=((3,11),(0,1),(7,1),(1,9),(9,1),(0,11),(7,1),(5,1),(0,5),(2,4))
    masks=[]
    for i in range(len(pigments)):
        x,y=(i%4)*256,(i//4)*256
        tile=atlas.crop((x,y,x+256,y+256))
        painted=native.crop((x,y,x+256,y+256))
        hues=hud_colours(painted)
        assert all(hues[bucket]>8 for bucket in pigments[i]), ("lost original colours at HUD size",i,hues)
        if i==0:
            petal=painted.getpixel((32,16)); leaf=painted.getpixel((172,12)); pollen=painted.getpixel((160,160))
            assert petal[0]>petal[1]+70 and leaf[1]>max(leaf[0],leaf[2])+25 and pollen[0]>pollen[1]>pollen[2]+50
        if i==1:
            ink=[(r,g,b) for r,g,b,a in painted.crop((64,0,256,64)).getdata() if a>180]
            deep=sum(r>120 and g<75 and r>2*g for r,g,b in ink)
            hot=sum(r>235 and g>165 and g>b+55 for r,g,b in ink)
            assert min(deep,hot)>150, ("fire should have red body and hot gold tongues",deep,hot)
        r,g,b,alpha=tile.split()
        assert ImageChops.difference(r,g).getbbox() is None and ImageChops.difference(g,b).getbbox() is None, ("non-neutral casting",i)
        clasp=alpha.crop((0,0,64,64)).resize((14,14),Image.Resampling.LANCZOS)
        jewel=alpha.crop((128,128,192,192)).resize((14,14),Image.Resampling.LANCZOS)
        horizontal=alpha.crop((64,0,256,64)).resize((42,14),Image.Resampling.LANCZOS)
        vertical=alpha.crop((0,64,64,256)).transpose(Image.Transpose.TRANSPOSE).resize((42,14),Image.Resampling.LANCZOS)
        assert 70<coverage(clasp)<175 and 3<coverage(jewel)<40, ("missing or solid clasp/inlay",i)
        assert 95<coverage(horizontal)<300, ("missing or solid arm",i)
        assert coverage(ImageChops.difference(horizontal,vertical))<2, ("arm rotated incorrectly",i)
        # The art joins the thin rail two pixels down, including on compressed sides.
        assert horizontal.crop((40,1,42,4)).getextrema()[1]>90, ("disconnected rail",i)
        # At a smaller HUD size, the silhouettes must remain distinguishable.
        silhouette=Image.new("L",(56,14))
        silhouette.paste(clasp); silhouette.paste(horizontal,(14,0))
        masks.append(silhouette)
    for (i,a),(j,b) in combinations(enumerate(masks),2):
        ratio=coverage(ImageChops.difference(a,b))/coverage(ImageChops.lighter(a,b))
        assert ratio>.27, ("motifs too similar at HUD size",i,j,ratio)
    print("Ten neutral and original-colour panel motifs passed inlay, rail alignment, pigment and HUD silhouette checks.")


if __name__=="__main__":
    check()

