"""Register two occlusion-only clean plates to the formal original illustrations.

The hands, sword, stone knuckles, chest crystal and armour all sample the
shipped artwork. The plates supply only the hidden patch revealed when an arm
moves. Atlas quadrants keep one fixed registration for all poses / both teams.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt, map_coordinates
from scipy.interpolate import LinearNDInterpolator
from scipy.signal import correlate

ROOT = Path(__file__).resolve().parents[2]
GUTTER = 8
PARTS = {
    "magic_swordsman": [
        [(124,278),(133,271),(143,267),(148,266),(154,267),(160,273),(173,274),
         (179,272),(186,265),(193,263),(198,264),(202,264),(212,265),(219,268),
         (225,274),(226,268),(231,266),(236,267),(237,272),(247,272),(253,265),
         (250,255),(249,248),(253,246),(262,244),(269,245),(279,249),(277,253),
         (276,262),(283,264),(294,257),(451,257),(512,278),(513,283),(456,304),
         (291,304),(280,300),(280,305),(282,311),(274,314),(257,316),(249,313),
         (252,305),(253,299),(244,293),(236,294),(233,299),(225,297),(225,293),
         (217,292),(213,297),(205,299),(193,297),(187,294),(182,289),(158,292),
         (152,297),(144,301),(139,298),(129,290),(125,286)]
    ],
    "golem": [
        [(-2,220),(33,188),(53,180),(72,178),(90,181),(107,188),(115,199),
         (120,210),(119,222),(131,232),(140,242),(151,244),(164,261),(164,279),
         (157,290),(157,301),(161,313),(157,328),(148,343),(138,352),(128,363),
         (116,365),(100,379),(73,390),(18,362),(0,303)],
        [(355,269),(365,251),(377,239),(392,227),(403,218),(414,215),(429,213),
         (439,215),(444,218),(452,215),(466,218),(482,234),(501,249),(519,266),
         (521,344),(487,378),(461,391),(408,389),(389,361),(383,347),(382,334),
         (370,320),(361,309),(355,287)]
    ],
}


def mask(size, outline):
    factor=4
    im=Image.new("L",(size[0]*factor,size[1]*factor))
    ImageDraw.Draw(im).polygon([(int(x*factor),int(y*factor)) for x,y in outline], fill=255)
    return np.asarray(im.resize(size,Image.Resampling.LANCZOS))


def gray(rgba):
    alpha = rgba[:,:,3]/255
    return (rgba[:,:,:3] @ [0.35,0.45,0.2])*alpha + 36*(1-alpha)


def register(original, covered, plate, box):
    """Find paint correspondences on visible areas, interpolate into occlusions."""
    h,w=original.shape[:2]
    lo_x,lo_y,hi_x,hi_y=box
    trim=plate.getchannel("A").point(lambda a:255 if a>60 else 0).getbbox()
    initial=Image.new("RGBA",(w,h))
    initial.paste(plate.crop(trim).resize((hi_x-lo_x,hi_y-lo_y),Image.Resampling.LANCZOS),(lo_x,lo_y))
    initial=np.asarray(initial).astype(float)
    ref,src = gray(original),gray(initial)
    yy,xx=np.indices((h,w))
    points=[(0,0),(w-1,0),(0,h-1),(w-1,h-1)]
    offsets=[(0,0)]*4
    for y in range(28,h-28,15):
        for x in range(28,w-28,15):
            a=ref[y-10:y+11,x-10:x+11]
            if a.std()<17 or np.any(covered[y-10:y+11,x-10:x+11]):
                continue
            patch=src[y-24:y+25,x-24:x+25]
            dot=correlate(patch,a-a.mean(),mode="valid",method="fft")
            ones=np.ones(a.shape)/a.size
            mean=correlate(patch,ones,mode="valid",method="fft")
            var=correlate(patch**2,ones,mode="valid",method="fft")-mean**2
            score=dot/(a.size*a.std()*np.sqrt(np.maximum(1,var)))
            dy,dx=np.unravel_index(np.argmax(score),score.shape)
            if score[dy,dx]>0.84 and abs(dx-14)<13 and abs(dy-14)<13:
                points.append((x,y));offsets.append((dx-14,dy-14))
    warp=LinearNDInterpolator(points,offsets,fill_value=0)(xx,yy)
    xy=[yy+warp[:,:,1],xx+warp[:,:,0]]
    return np.uint8(np.clip(np.stack([map_coordinates(initial[:,:,ch],xy,order=1) for ch in range(4)],axis=-1),0,255))


def unpack(unit):
    dest=ROOT/"assets/art/units"/unit/"terra"
    orig = Image.open(dest.parent/"formal.png").convert("RGBA")
    pixels=np.asarray(orig).copy()
    w,h=orig.size
    masks=[mask(orig.size,contour).copy() for contour in PARTS[unit]]
    clean_file=ROOT/"art_sources"/unit/"phase6e2"/"occlusion_plate.png"
    covered=binary_dilation(np.maximum.reduce(masks)>35,iterations=2)
    plate=Image.open(clean_file).convert("RGBA")
    box=(6,7,352,433) if unit=="magic_swordsman" else (55,7,449,414)
    clean=register(pixels,covered,plate,box)
    coverage=np.clip(distance_transform_edt(covered)/1.7,0,1)[:,:,None]
    body=np.asarray(np.rint(pixels*(1-coverage)+clean*coverage),dtype=np.uint8)
    pieces=[body]
    for alpha in masks:
        p=pixels.copy()
        p[:,:,3]=np.rint(p[:,:,3].astype(float)*alpha/255).astype(np.uint8)
        pieces.append(p)
    if unit=="magic_swordsman":
        runes=np.asarray(orig.crop((287,258,453,303))).copy()
        rgb=runes[:,:,:3].astype(float)
        strength=np.clip((rgb[:,:,2]-rgb[:,:,1]-19)/32,0,1)*np.clip((rgb[:,:,0]-rgb[:,:,1]-7)/17,0,1)
        runes[:,:,3]=np.rint(runes[:,:,3]*strength).astype(np.uint8)
        Image.fromarray(runes).save(dest/"rune_strip.png")
    if unit=="golem":
        # Keep the same painted mineral on the chest and the small moss cutting on the elbow.
        crystal=orig.crop((287,197,346,263))
        arr=np.asarray(crystal).copy()
        strength=np.clip((arr[:,:,2].astype(float)-arr[:,:,0]-10)/36,0,1)
        arr[:,:,3]=np.rint(arr[:,:,3]*strength).astype(np.uint8)
        Image.fromarray(arr).save(dest/"heart_cut.png")
        shard=orig.crop((93,65,124,108)).copy()
        arr=np.asarray(shard).copy()
        strength=np.clip((arr[:,:,2].astype(float)-arr[:,:,0]-13)/30,0,1)
        arr[:,:,3]=np.rint(arr[:,:,3]*strength).astype(np.uint8)
        Image.fromarray(arr).save(dest/"crystal_chip.png")
        facet=orig.crop((218,260,266,290))
        arr=np.asarray(facet).copy()
        shape=mask(facet.size,[(1,3),(22,4),(46,12),(33,29),(13,22)])
        arr[:,:,3]=np.uint8(np.rint(arr[:,:,3].astype(float)*shape/255))
        Image.fromarray(arr).save(dest/"rock_chip.png")
    sheet=Image.new("RGBA",(2*w+2*GUTTER,2*h+2*GUTTER))
    for index,piece in enumerate(pieces):
        sheet.paste(Image.fromarray(piece),(index%2*(w+2*GUTTER),index//2*(h+2*GUTTER)))
    sheet.save(dest/"painted_parts.png",optimize=True)


def output_fx():
    master = Image.open(ROOT/"art_sources/vfx/terra_magic/rune_and_stone_master.png").convert("RGBA")
    # This commissioned atlas leaves an asymmetric gutter between the broad
    # sweep/dust and compact effects. A 50% cut would trim their fingertips.
    names = ["rune_arc", "quartz_contact", "stone_dust", "cyan_facet"]
    for name, box in zip(names, [(0,0,1000,512),(1000,0,1536,512),(0,512,1000,1024),(1000,512,1536,1024)]):
        image = master.crop(box)
        b = image.getchannel("A").point(lambda a: 255 if a>=4 else 0).getbbox()
        padded = (max(0,b[0]-5), max(0,b[1]-5), min(image.width,b[2]+5), min(image.height,b[3]+5))
        stamp = image.crop(padded)
        stamp.thumbnail((288,240),Image.Resampling.LANCZOS)
        stamp.save(ROOT/"assets/art/vfx/terra_magic"/(name+".png"),optimize=True)

if __name__=="__main__":
    output_fx()
    for unit in PARTS:
        unpack(unit)
