"""Separate the approved, nocked bow paintings. No new body parts are drawn.
The thin areas under the carried arrow and string use neighbouring garment,
skin, bow and hair pixels. All anchors below refer to the production originals.
Run at the root of the project. Requires Pillow, NumPy and SciPy.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates, label, binary_dilation, binary_fill_holes

ART = Path("assets/art/units")
SOURCES = {
    "archer": {
        "arrow": [(228,221),(263,220),(277,228),(455,222),(454,211),(460,211),(512,228),(512,232),
                  (456,248),(453,248),(461,236),(280,238),(265,251),(236,253),(236,249),(243,236)],
        "nock": (219,238), "top": (347,74), "bottom": (347,402),
        "top_visible": (230,222), "bottom_visible": (226,257),
        "shaft_start": (272,234), "shaft_end": (459,228),
        "feather": (227,219,283,254), "tip": (454,207,516,250),
    },
    "sharpshooter": {
        "arrow": [(224,211),(263,208),(273,218),(467,207),(465,197),(471,198),(512,211),(514,214),
                  (470,230),(465,229),(468,219),(273,229),(263,240),(230,243),(230,240),(238,222)],
        "nock": (214,231), "top": (351,53), "bottom": (352,386),
        "top_visible": (224,213), "bottom_visible": (227,251),
        "shaft_start": (266,224), "shaft_end": (469,214),
        "feather": (224,208,278,242), "tip": (464,195,518,231),
    }
}


def normal_restore(image, start, end, width, leave_start, leave_end):
    """Replace a narrow occluding ribbon with interpolated adjacent original pixels."""
    a, b = np.array(start), np.array(end)
    v = b-a
    n = np.array([-v[1], v[0]]) / np.linalg.norm(v)
    yy, xx = np.indices(image.shape[:2])
    xy = np.stack((xx, yy), axis=2)
    delta=xy-a
    t = delta @ v / (v @ v)
    d = delta @ n
    valid=(t>leave_start) & (t<leave_end) & (abs(d)<width)
    loc=xy[valid]
    nearest=(loc-a) @ n
    along=loc-nearest[:,None]*n
    s1=np.rint(along-n*(width+1.25)).astype(int)
    s2=np.rint(along+n*(width+1.25)).astype(int)
    before=image[s1[:,1],s1[:,0]].copy()
    after=image[s2[:,1],s2[:,0]].copy()
    # Use premultiplied pixels so interpolation against transparent space keeps colour.
    w=np.clip((nearest+width)/(2*width),0,1)[:,None]
    rgb=(before[:,:3]*before[:,3:]* (1-w)+after[:,:3]*after[:,3:]*w)
    alpha=before[:,3:]*(1-w)+after[:,3:]*w
    fill=np.concatenate((rgb/np.maximum(1,alpha),alpha),axis=1)
    image[valid]=fill


def repair_neck(image, poly, data, hero):
    """Continue the original cheek/scarf seam under the previously nocked fletching."""
    h,w=image.shape[:2]
    mask=Image.new("L",(w,h))
    ImageDraw.Draw(mask).polygon(poly,fill=255)
    yy,xx=np.where(np.asarray(mask)>0)
    # Sample the visible cheek and the folded collar from the same horizontal bands.
    if hero:
        seam=217.0 + 6*np.sin((xx-225)/52*np.pi)
        upper=data[204,245]; lower=data[246,240]
    else:
        seam=220.5 + 5*np.sin((xx-230)/52*np.pi)
        upper=data[215,260]; lower=data[251,276]
    t=np.clip((yy-seam)+0.5,0,1)[:,None]
    image[yy,xx]=upper*(1-t)+lower*t


def repair_shaft(image, cfg, hero):
    start=np.array(cfg['shaft_start']); tip=np.array(cfg['shaft_end'])
    for x in range(start[0]-1,tip[0]+3):
        t=(x-start[0])/(tip[0]-start[0])
        y=round(start[1]+(tip[1]-start[1])*t)
        upper=image[y-9,x].copy(); lower=image[y+8,x].copy()
        # The arm is a solid ink silhouette with a crisp upper edge.
        split=(y+4.5) if upper[3]<80 else y
        for k in range(y-8,y+8):
            w=np.clip(k-split+0.5,0,1)
            image[k,x]=upper*(1-w)+lower*w


def separate_arrow(original, cfg, hero):
    raw=np.array(original,dtype=float)
    yy,xx=np.indices(raw.shape[:2])
    x0,y0,x1,y1=cfg['feather']
    bright=(raw[:,:,0]>177) & (np.abs(raw[:,:,0]-raw[:,:,2])<35)
    bounds=Image.new("L",original.size)
    ImageDraw.Draw(bounds).polygon(cfg['arrow'],fill=255)
    included=np.asarray(bounds)>0
    arrow=np.zeros_like(raw)
    feather=(xx>=x0)&(xx<x1)&(yy>=y0)&(yy<=y1)&included&bright
    arrow[feather]=raw[feather]
    # The original shaft crosses both clothing and the bow. Transfer the clean
    # shaft strip beside its tip to the covered portion, keeping the painted shading.
    a=np.array(cfg['shaft_start']); b=np.array(cfg['shaft_end'])
    slope=(b[1]-a[1])/(b[0]-a[0])
    xlo=a[0]+1; xhi=(470 if hero else 461)
    for x in range(xlo,xhi+1):
        sample=445 if hero else 446
        sy=np.arange(original.height,dtype=float)+(sample-x)*slope
        sy=np.clip(sy,0,original.height-1)
        lo=np.floor(sy).astype(int); hi=np.minimum(lo+1,original.height-1)
        q=(sy-lo)[:,None]
        values=raw[lo,sample]*(1-q)+raw[hi,sample]*q
        center=a[1]+(x-a[0])*slope
        use=np.where(np.abs(np.arange(original.height)-center)<8)[0]
        arrow[use,x]=np.where(arrow[use,x,3:] > 100,arrow[use,x],values[use])
    headx=465 if hero else 454
    ix=(xx>=headx)&(yy>=(195 if hero else 208))&(yy<(232 if hero else 250))
    arrow[ix]=raw[ix]
    result=Image.fromarray(np.rint(np.clip(arrow,0,255)).astype('uint8'))
    return result.crop(result.getchannel('A').getbbox())


def walking_layers(folder, hero):
    """Keep the painted legs on their own plane behind the fixed bow and the cape.
    The reverse of the short cloak takes colour from adjacent original cloak pixels.
    """
    dst = folder/'animation'
    base=np.array(Image.open(dst/'body.png')).astype(int)
    yy,xx=np.indices(base.shape[:2])
    if hero:
        permitted = (yy>345) & (xx>122) & (xx<335)
        seam = np.interp(xx,[120,148,176,194,216,230,248,267,291,319,335],
                         [375,366,354,349,364,377,367,358,342,370,415])
        hem = np.interp(xx,[120,150,194,219,250,290,330],[369,378,389,393,379,365,363])
        cuff_start = 370
    else:
        permitted = (yy>366) & (xx>119) & (xx<352) & ((xx<328)|(yy>429))
        seam = np.interp(xx,[118,148,169,184,207,234,252,272,291,306,327,355],
                         [398,391,378,383,391,397,378,387,380,374,396,439])
        hem = np.interp(xx,[116,150,188,214,250,268,303,350],[386,393,400,407,414,414,394,383])
        cuff_start = 402
    warm=(base[:,:,0]-base[:,:,2]>4)
    trouser=(base[:,:,0]<164)&(base[:,:,1]<132)
    leg = permitted & (yy>=seam) & (base[:,:,3]>100) & warm & ((yy>cuff_start)|trouser)
    labels,n=label(leg)
    regions=sorted(range(1,n+1),key=lambda k:np.count_nonzero(labels==k),reverse=True)[:2]
    mask=binary_dilation(binary_fill_holes(np.isin(labels,regions)),iterations=1)&(base[:,:,3]>3)
    limbs=base.copy()
    limbs[:,:,3]*=mask
    # Extend the upper thigh slightly under its clothing; the original overlap
    # can then open at the hip during a longer stride without exposing a cut.
    for x in range(base.shape[1]):
        ys=np.flatnonzero(mask[:,x])
        if len(ys)<15 or ys[0]>cuff_start:continue
        y=ys[0]
        limbs[max(0,y-12):y+1,x]=base[min(y+4,len(mask)-1),x]
    Image.fromarray(limbs.astype('uint8')).save(dst/'walking_legs.png')
    for shirt in ['body','body_red']:
        a=np.array(Image.open(dst/(shirt+'.png')))
        coat=a.copy()
        coat[mask]=0
        donor=a[379 if hero else 400,215 if hero else 231].copy()
        under=mask&(yy<hem)&(xx<285 if hero else xx<308)
        coat[under]=donor
        Image.fromarray(coat).save(dst/('walking_'+shirt+'.png'))


def split(name, cfg):
    folder=ART/name
    dst=folder/"animation"
    dst.mkdir(exist_ok=True)
    for variant in ("formal","formal_red"):
        original=Image.open(folder/(variant+".png")).convert("RGBA")
        if variant=="formal":
            separate_arrow(original,cfg,name=="sharpshooter").save(dst/"arrow.png")
        body=np.array(original,dtype=float)
        # Upper and lower string portions end exactly where they disappear under the hand.
        normal_restore(body,cfg['top'],cfg['top_visible'],4.0,0.03,1.0)
        normal_restore(body,cfg['bottom_visible'],cfg['bottom'],4.4,0.0,0.97)
        if name == "sharpshooter":
            # The inked strand crosses the near eye. Borrow the clean eye's
            # painted iris edge only within the narrow previously hidden strip.
            # Both visible extremities of the original near eye remain in place.
            raw=np.array(original, dtype=float)
            for y in range(177,202):
                xline=351+(224-351)*(y-53)/(213-53)
                for x in range(round(xline)-8, round(xline)+9):
                    if not 237<=x<=257 or abs(x-xline)>6.5: continue
                    donor_x=292.0+(x-246.2)*0.83
                    donor_y=182.3+(y-187.8)*0.91
                    for ch in range(4):
                        body[y,x,ch]=map_coordinates(raw[:,:,ch], [[donor_y],[donor_x]], order=1)[0]
        # Shaft and tip often lie over clear pixels, with the riser beneath the central span.
        repair_shaft(body,cfg,name=='sharpshooter')
        x0,y0,x1,y1 = cfg['tip']
        body[y0:y1,x0:x1]=0
        # Alpha-only section between the wooden bow and its arrowhead.
        if name=="archer":
            body[217:239,437:458]=0
            repair_neck(body,[(228,220),(265,219),(282,228),(283,239),(266,252),(234,253),(234,248),(241,235)],np.array(original,dtype=float),False)
        else:
            body[203:224,445:467]=0
            repair_neck(body,[(224,209),(263,207),(277,218),(275,230),(263,241),(228,243),(229,239),(236,221)],np.array(original,dtype=float),True)
        result=Image.fromarray(np.clip(body,0,255).astype('uint8'))
        result.save(dst/("body_red.png" if variant=="formal_red" else "body.png"))
    # The milk-white string is an actual section of the strand from the supplied painting.
    # Straighten a clean segment wholly outside the body so both edges retain their alpha.
    orig=Image.open(folder/'formal.png').convert('RGBA')
    top=np.array(cfg['top']); end=np.array(cfg['top_visible']); d=(end-top)/np.linalg.norm(end-top)
    n=np.array([-d[1],d[0]]); origin=top+d*8-n*7
    # For hero, the clear window ends just before the hair at y=98.
    length=24
    affine=(d[0],n[0],origin[0],d[1],n[1],origin[1])
    thread=orig.transform((length,14),Image.Transform.AFFINE,affine,Image.Resampling.BICUBIC)
    thread.save(dst/'bowstring.png')


if __name__ == '__main__':
    for unit,data in SOURCES.items():
        split(unit,data)
        walking_layers(ART/unit,unit=="sharpshooter")
