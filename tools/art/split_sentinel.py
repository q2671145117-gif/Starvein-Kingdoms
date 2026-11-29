"""Separate the approved grounded spear-guardian costume at its native registrations.

All visible colour comes from the source or the separately painted VFX atlas.
Coordinates follow the hand, two clothing hems, feathers and metal spear edges.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt

ROOT=Path(__file__).resolve().parents[2]
UNIT=ROOT/'assets/art/units/sky_warrior'
OUT=UNIT/'sentinel'
def poly(size, outline):
    im=Image.new('L',size)
    ImageDraw.Draw(im).polygon(outline,fill=255)
    return np.asarray(im)>0

def run():
    OUT.mkdir(parents=True,exist_ok=True)
    image=Image.open(UNIT/'formal.png').convert('RGBA')
    a=np.array(image); h,w=a.shape[:2]
    yy,xx=np.mgrid[:h,:w]
    def curve(pts):
        return np.interp(np.arange(h), *zip(*pts))[:,None]
    l=curve([(0,416),(74,403),(89,388),(114,373),(144,368),(167,373),(182,378),
        (195,378),(206,377),(222,377),(224,382),(270,366),(275,360),(285,359),
        (290,360),(292,348),(296,344),(301,342),(307,336),(312,334),(321,335),
        (327,338),(332,343),(336,346),(386,329),(397,325),(460,303),(465,297),
        (472,297),(481,294),(490,294),(503,292),(511,293)])
    r=curve([(0,480),(220,417),(224,401),(274,384),(279,385),(286,384),
        (290,379),(294,381),(302,381),(309,380),(318,377),(327,373),(332,369),
        (336,365),(338,362),(395,342),(458,321),(463,322),(470,318),(477,314),
        (487,308),(496,303),(505,297),(511,294)])
    spear=(xx>=l)&((xx<=r)|(yy<208))&(yy<=511)
    # Above the skirt the shaft is isolated against alpha. Include the native
    # antialiased perimeter without bringing across the adjacent armour.
    spear |= (yy>=219)&(yy<292)&(xx>=np.maximum(350,l-6))&(xx<r+9)
    spear |= (yy>=339)&(yy<385)&(xx>=l-6)&(xx<r+6)
    left=poly((w,h),[(0,0),(174,0),(170,178),(177,196),(188,209),(201,223),
        (185,227),(175,231),(167,239),(161,249),(157,261),(149,275),(145,281),
        (155,290),(164,288),(160,298),(147,305),(140,319),(136,337),
        (128,372),(94,409),(0,430)])&~spear
    right=poly((w,h),[(313,0),(385,0),(400,206),(367,241),(359,291),
        (342,305),(333,289),(329,263),(317,249),(305,243),(299,228),
        (307,191),(313,170),(308,141)])&~spear
    # Labels below the tabard and the split side skirt (boot and full greave).
    near=poly((w,h),[(178,492),(185,479),(194,468),(200,450),(204,442),(214,435),
        (222,423),(230,411),(234,396),(240,387),(249,391),(254,408),(246,431),
        (243,445),(228,462),(224,475),(218,486),(223,493),(226,509),(224,516),
        (172,516),(173,497)])
    far=poly((w,h),[(265,462),(277,463),(286,463),(296,466),(306,460),(307,473),
        (310,482),(325,491),(335,499),(336,512),(257,512),(258,483),(265,474)])
    near |= (yy>=484)&(xx<249)&(xx>=162)
    far |= (yy>=484)&(xx>=249)
    def masked(label,mask,base=a):
        im=base.copy(); im[~mask,3]=0; Image.fromarray(im).save(OUT/(label+'.png'))
    masked('halberd_hand',spear)
    masked('trailing_wing',left);masked('leading_wing',right)
    body=a.copy(); body[spear|left|right,3]=0
    # Continue the short white-gold cloth stripe hiding underneath the shaft
    # over the tabard. Each row interpolates adjoining original cloth samples.
    outer=curve([(370,310),(386,321),(398,327),(408,334),(429,348),(451,356),
        (462,341),(470,299),(487,309),(495,327),(503,329),(508,314)])
    for y in range(374,508):
        ids=np.flatnonzero(spear[y]&(xx[y]<=outer[y])&(a[y,:,3]>10))
        if not len(ids):continue
        xmin,xmax=ids[0],ids[-1]
        one=a[y,max(0,xmin-2)].astype(float)
        two=a[y,min(w-1,xmax+2)].astype(float)
        if max(one[3],two[3])<100:continue
        if min(one[3],two[3])<100:
            body[y,ids]=one if one[3]>=two[3] else two
        else:
            for x in ids:
                f=np.clip((x-xmin+1)/max(1,xmax-xmin)*2-0.5,0,1)
                body[y,x]=(1-f)*one+f*two
    # The original far wing stops behind a shoulder. Extend only its hidden
    # 8px root overlap with nearest painted feather for the modest backbeat.
    for file,mask,cx,cy in [('trailing_wing',left,182,240),('leading_wing',right,323,241)]:
        valid=mask&(a[:,:,3]>200)
        dist,ij=distance_transform_edt(~valid,return_indices=True)
        under=(dist<=7)&~mask&(((xx-cx)/38)**2+((yy-cy)/54)**2<1)&(body[:,:,3]>225)
        arr=np.array(Image.open(OUT/(file+'.png')))
        arr[under]=a[ij[0,under],ij[1,under]]
        Image.fromarray(arr).save(OUT/(file+'.png'))
    Image.fromarray(body).save(OUT/'cuirass.png')
    legs=near|far
    walking=body.copy()
    walking[legs,3]=0
    for y in range(389,477):
        cols=np.flatnonzero(near[y]&(body[y,:,3]>100)&(xx[y]<248))
        # The inner gusset is covered by the greave; retain the nearby cloth
        # at the top under the swinging leg instead of an empty square window.
        if len(cols) and y<459:
            donor=body[y,min(cols[-1]+2,255)]; walking[y,cols]=donor
    Image.fromarray(walking).save(OUT/'march_cuirass.png')
    for name,mask in [('front_greave',near),('rear_greave',far)]:
        leg=body.copy();leg[~mask,3]=0
        for x in range(w):
            ids=np.flatnonzero(leg[:,x,3]>180)
            if len(ids)>26:
                y=ids[0];leg[max(0,y-14):y,x]=leg[min(y+4,ids[-1]),x]
        Image.fromarray(leg).save(OUT/(name+'.png'))

def effects():
    art=ROOT/'art_sources/vfx/sentinel_lance/holy_lance.png'
    if not art.exists(): return
    im=Image.open(art).convert('RGBA'); w,h=im.size
    out=ROOT/'assets/art/vfx/sentinel_lance';out.mkdir(parents=True,exist_ok=True)
    for i,(name,size) in enumerate([('sunflight',284),('corona',242),('feather',140),('wing_wake',228)]):
        x=i%2;y=i//2
        tile=im.crop((x*w//2,y*h//2,(x+1)*w//2,(y+1)*h//2))
        alpha=tile.getchannel('A');box=alpha.point(lambda a:255 if a>6 else 0).getbbox()
        tile=tile.crop(box);tile.thumbnail((size,size),Image.Resampling.LANCZOS)
        o=Image.new('RGBA',(tile.width+8,tile.height+8));o.paste(tile,(4,4));o.save(out/(name+'.png'))

if __name__=='__main__':
    run()
    effects()
