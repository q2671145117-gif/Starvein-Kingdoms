"""Separate the EXISTING painted glove and sword from the two right-facing guard paintings.

The only pixels reconstructed are the narrow area formerly hidden by the weapon.
A registered clean plate supplies this hidden paint. Each team keeps its original fabric and metal.
Run at the project root. The body and weapon share a registration and a padded atlas.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage, signal
from scipy.interpolate import LinearNDInterpolator
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "assets/art/units"
GUTTER = 8

SWORDS = {
    "knight": [(12,5),(68,55),(114,169),(142,239),(149,258),(163,250),(171,245),(177,249),(182,261),
               (181,269),(170,279),(158,287),(158,292),(163,296),(166,304),(168,312),(170,323),
               (172,334),(174,347),(180,349),(185,354),(183,364),(177,373),(169,380),(161,377),
               (151,372),(148,365),(148,358),(152,353),(150,347),(143,349),(134,349),(123,345),
               (116,338),(111,330),(109,319),(111,309),(113,301),(88,314),(81,312),(77,307),
               (77,293),(80,283),(86,280),(97,278),(84,251),(3,87)],
    "captain": [(79,338),(85,328),(97,321),(108,323),(115,325),(119,325),(119,316),
                (123,310),(134,306),(148,305),(160,306),(169,310),(173,314),(176,311),
                (182,307),(185,294),(190,288),(198,286),(202,288),(203,305),(209,310),
                (215,307),(221,303),(230,305),(239,306),(447,288),(480,290),(517,295),
                (476,318),(463,322),(253,351),(226,356),(218,361),(208,355),(200,352),
                (198,373),(195,380),(185,381),(181,378),(180,357),(177,354),(169,352),
                (165,355),(157,356),(149,355),(144,357),(135,356),(130,353),(122,354),
                (117,350),(108,352),(101,358),(95,360),(87,355),(81,349)],
}
def matte(id_, size):
    k = 4
    large = Image.new("L", (size[0]*k,size[1]*k))
    ImageDraw.Draw(large).polygon([(x*k,y*k) for x,y in SWORDS[id_]],fill=255)
    return np.asarray(large.resize(size, Image.Resampling.LANCZOS)).copy()


def clean_plate(id_, original, mask, size):
    """Register the generated occlusion-only plate using still-visible paint landmarks."""
    source = Image.open(ROOT / "art_sources" / id_ / "phase6e1/occlusion_plate.png").convert("RGBA")
    bounds = source.getchannel("A").point(lambda a: 255 if a > 64 else 0).getbbox()
    src_size, offset = ((477,462),(6,7)) if id_ == "captain" else ((482,482),(31,7))
    rough = Image.new("RGBA", size)
    rough.paste(source.crop(bounds).resize(src_size, Image.Resampling.LANCZOS), offset)
    target = np.array(rough).astype(float)
    original = original.astype(float)
    def gray(im):
        rgb=im[...,:3] @ [0.44,0.42,0.14]
        return rgb*(im[...,3]/255)+(1-im[...,3]/255)*20
    ref, src = gray(original), gray(target)
    h,w=ref.shape
    matches=[(0,0),(w-1,0),(0,h-1),(w-1,h-1)]
    shifts=[(0,0)]*4
    radius=10
    for y in range(23,h-23,15):
        for x in range(23,w-23,15):
            a=ref[y-radius:y+radius+1,x-radius:x+radius+1]
            if a.std()<18 or mask[y-radius:y+radius+1,x-radius:x+radius+1].max()>30:
                continue
            window=src[y-radius-12:y+radius+13,x-radius-12:x+radius+13]
            kernel=np.ones(a.shape)
            dot=signal.correlate(window,a-a.mean(),mode="valid",method="fft")
            mean=signal.correlate(window,kernel,mode="valid",method="fft")/a.size
            variance=signal.correlate(window**2,kernel,mode="valid",method="fft")/a.size-mean**2
            score=dot/(a.size*a.std()*np.sqrt(np.maximum(1,variance)))
            dy,dx=np.unravel_index(np.argmax(score),score.shape)
            if score[dy,dx]>.82 and abs(dx-12)<11 and abs(dy-12)<11:
                matches.append((x,y));shifts.append((dx-12,dy-12))
    yy,xx=np.indices((h,w))
    shift=LinearNDInterpolator(matches,shifts,fill_value=0)(xx,yy)
    xy=[yy+shift[:,:,1],xx+shift[:,:,0]]
    warped=np.stack([ndimage.map_coordinates(target[:,:,i],xy,order=1) for i in range(4)],axis=-1)
    return np.uint8(np.clip(warped,0,255))


def separate(id_, source, clean):
    image = np.asarray(source).copy()
    h,w = image.shape[:2]
    mask = matte(id_, source.size)
    yy,xx=np.indices((h,w))
    if id_=="knight":
        silver=np.abs(image[:,:,2].astype(float)-image[:,:,0])<38
        mask[(yy<243) & (~silver)] = 0
    else:
        top=np.interp(xx[0], [223,232,242,306,370,421,449,470,514], [314,310,311,305,299,294,290,292,296])
        bot=np.interp(xx[0], [223,242,300,360,401,440,455,465,514], [359,353,345,336,332,326,324,320,297])
        core=(xx>=223)
        mask[core]=np.uint8(255*np.clip(np.minimum(yy-top[None,:]+1.0,bot[None,:]-yy),0,1))[core]
    weapon = image.copy()
    weapon[...,3] = np.rint(weapon[...,3].astype(float)*mask/255).astype(np.uint8)
    # Only pixels revealed beneath the original sword use the restored plate.
    # Include its one-pixel antialiased fringe so the swept edge stays clean.
    footprint = ndimage.binary_dilation(matte(id_,source.size)>40,iterations=2)
    if id_=='captain':
        footprint |= ndimage.binary_dilation(mask>40, iterations=2)
    blend=np.clip(ndimage.distance_transform_edt(footprint),0,2)/2
    body=np.uint8(np.rint(clean*blend[:,:,None]+image*(1-blend[:,:,None])))
    atlas=Image.new("RGBA",(2*w+2*GUTTER,h))
    atlas.paste(Image.fromarray(body),(0,0))
    atlas.paste(Image.fromarray(weapon),(w+2*GUTTER,0))
    return atlas


def recolor_hidden(clean, blue, red):
    gold_blue=(blue[:,:,:3].astype(float)-red[:,:,:3].astype(float))
    selected=(np.linalg.norm(gold_blue,axis=-1)>18)&(blue[:,:,3]>240)
    colors, indices=np.unique(blue[:,:,:3][selected],axis=0,return_index=True)
    red_samples=red[:,:,:3][selected][indices]
    out=clean.copy()
    rgb=clean[:,:,:3].astype(float)
    # The two teams retain the same skin, steel, gold and wood.
    allowed=(rgb[:,:,2]-rgb[:,:,0]>18)&(rgb[:,:,2]-rgb[:,:,1]>10)&(clean[:,:,3]>0)
    _,neighbor=cKDTree(colors.astype(float)).query(rgb[allowed])
    replacement=red_samples[neighbor].astype(float)+rgb[allowed]-colors[neighbor].astype(float)
    ink=out[:,:,:3]
    ink[allowed]=np.uint8(np.clip(replacement,0,255))
    return out


def emblem(source):
    # Golden fleur painted on the champion's blue tabard, including the original facets.
    crop=np.asarray(source.crop((283,350,324,406))).copy()
    color=crop[...,:3].astype(float)
    strength=np.clip((color[...,0]-color[...,2]-18)/31,0.,1.)
    mask=np.rint(strength*crop[...,3]).astype(np.uint8)
    labels,n=ndimage.label(mask>68)
    if not n:
        raise ValueError("Crest not found in the official artwork")
    component=1+np.argmax(np.bincount(labels.ravel())[1:])
    mask[~ndimage.binary_dilation(labels==component,iterations=1)]=0
    crop[...,3]=mask
    return Image.fromarray(crop)


def main():
    for unit in SWORDS:
        folder=SOURCES/unit
        blue = Image.open(folder/"formal.png").convert("RGBA")
        red = Image.open(folder/"formal_red.png").convert("RGBA")
        plate = clean_plate(unit, np.asarray(blue), matte(unit,blue.size),blue.size)
        for team, original, hidden in (("blue",blue,plate),("red",red,recolor_hidden(plate,np.array(blue),np.array(red)))):
            separate(unit,original,hidden).save(folder/"guard"/f"armour_{team}.png",optimize=True)
        if unit=="captain":
            emblem(blue).save(folder/"guard"/"lily.png",optimize=True)


if __name__=="__main__":
    main()
