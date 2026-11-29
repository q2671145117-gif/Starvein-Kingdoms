"""Register two existing painted staffs and boots on separate native transparent layers.

Run from anywhere with Python, Pillow, NumPy and SciPy. Edges specified below
trace the approved illustration. Small concealed folds use pixels of neighbouring
cloth. Maps and colours are artwork data and never participate in combat.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT/'assets/art'
def curve(length, knots):
    return np.interp(np.arange(length), *zip(*knots))

def split(unit):
    path=ART/'units'/unit
    raw=np.array(Image.open(path/'formal.png').convert('RGBA'))
    h,w=raw.shape[:2]
    xx=np.arange(w)[None,:]
    yy=np.arange(h)[:,None]
    if unit=='frost_mage':
        left=curve(h,[(0,260),(145,260),(158,272),(199,276),(236,266),(256,262),
            (267,251),(283,245),(305,232),(319,224),(344,212),(354,203),(395,181),
            (443,155),(449,145),(455,142),(463,135),(483,135),(493,135),(498,145),(499,146),(520,146)])
        right=curve(h,[(0,413),(230,413),(258,294),(270,277),(280,263),(293,254),
            (319,242),(336,231),(354,217),(394,197),(444,171),(452,174),(460,173),(464,165),
            (478,163),(487,153),(496,142),(499,136),(520,136)])
        mask=(xx>=left[:,None])&(xx<=right[:,None])&(yy<497)
        # The full two hands, as painted in front of the pole.
        rgb=raw.astype(int)
        skin=(rgb[:,:,0]-rgb[:,:,2]>25)&(rgb[:,:,0]-rgb[:,:,1]>14)
        hands=skin&(((yy>=239)&(yy<288)&(xx>249)&(xx<296))|((yy>315)&(yy<355)&(xx>188)&(xx<246)))
        hands=binary_dilation(hands)
        mask|=hands
        # The shaft crosses the skirt. Follow its pale ink instead of taking a
        # rectangular sample of the robe with the articulated staff.
        for y in range(275,449):
            if 318<=y<=352: continue
            center=np.interp(y,[275,315,355,399,445],[256.5,236,209.5,187,162])
            line=np.abs(xx[0]-center)<10.5
            bright=np.max(np.abs(rgb[y,:,:3]-[224,222,239]),axis=1)<11
            within=line&bright
            ids=np.flatnonzero(within)
            if len(ids)>4:
                mask[y]=((xx[0]>=ids[0]-1)&(xx[0]<=ids[-1]+1))|hands[y]
        overlap_rows=(yy>=258)&(yy<496)
        mantle=curve(h,[(0,0),(256,255),(261,267),(276,279),(315,288),(348,280),(367,271),(412,303),(444,311),(465,275),(475,252),(480,193),(488,150),(500,135)])
        feet=[(100,141,462),(197,246,467)]
        hem=curve(w,[(74,467),(104,473),(140,470),(160,479),(190,483),(216,471),(244,479),(267,470)])
    else:
        left=curve(h,[(0,224),(101,230),(109,228),(123,232),(136,234),(149,260),(173,265),
           (210,264),(250,273),(276,278),(284,304),(292,297),(302,296),(312,297),
           (318,307),(329,304),(347,289),(364,289),(380,303),(401,307),(418,299),
           (442,296),(459,298),(467,302),(479,306),(510,314),(520,318)])
        right=np.full(h,w)
        # Below the gilded sphere the exposed purple silk loops turn back
        # behind the staff. Trace its left edge to keep all of the filigree.
        mask=(xx>=left[:,None])&(xx<=right[:,None])&(yy<513)
        overlap_rows=(yy>280)&(yy<489)
        mantle=curve(h,[(260,235),(285,277),(293,299),(309,299),(324,302),(346,290),
                        (367,277),(388,279),(420,293),(440,309),(465,325),(478,335),(483,315),(490,285)])
        feet=[(128,174,466),(198,256,470)]
        hem=curve(w,[(35,493),(90,497),(128,488),(174,485),(201,485),(244,480),(270,482),(306,482)])
    staff=raw.copy();staff[~mask,3]=0
    body=raw.copy();body[mask,3]=0
    # Reconstruct only where original folds continue behind the pole/grips.
    for y in np.flatnonzero(overlap_rows[:,0]):
        cols=np.flatnonzero(mask[y]&(raw[y,:,3]>2)&(xx[0] <= mantle[y]))
        if len(cols)==0:continue
        start,end=cols[0],cols[-1]
        for x in cols:
            # In the small region between the mage's crystal foot and her left
            # boot, the gap must stay transparent below the existing cape.
            if unit=='frost_mage' and y>=480 and x>=139: continue
            # Independent neighbouring fold beneath the hand, or the cape seam.
            a=raw[y,max(0,start-3)].astype(float)
            b=raw[y,min(w-1,end+3)].astype(float)
            if unit=='archmage':
                if a[3]<120:continue
                body[y,x]=a
            elif y>=468 and 138<=x<=164 and a[3]>150:
                body[y,x]=a
            elif a[3]>120 or b[3]>120:
                if min(a[3],b[3])<120:
                    # One cloth edge, one alpha side: end that panel at its boundary.
                    body[y,x]=a if a[3]>120 else b
                else:
                    blend=np.clip((x-start)/max(1,end-start),0,1)
                    # Soft edges with an actual pigment on either side of the seam.
                    blend=np.clip((blend-0.39)/0.22,0,1)
                    body[y,x]=a*(1-blend)+b*blend
    out=path/'animation';out.mkdir(exist_ok=True)
    Image.fromarray(body).save(out/'robe.png')
    Image.fromarray(staff).save(out/'held_staff.png')
    # Trace the boot soles and the visible fabric between shoe and hem. Paint
    # a short extension from the boot's own cuff under the overlapping robe.
    coat=body.copy()
    for idx,(xl,xr,y0) in enumerate(feet):
        foot=np.zeros_like(body)
        for y in range(y0,h):
            for x in range(xl,xr+1):
                if unit=='frost_mage' and idx==0:
                    inside = x >= np.interp(y,[462,473,487,501],[111,111,109,98]) and x <= np.interp(y,[462,474,491,508],[139,139,139,139])
                elif unit=='frost_mage':
                    inside = x >= np.interp(y,[467,492,506],[198,197,197]) and x<=np.interp(y,[467,481,491,503],[233,233,234,246])
                elif idx==0:
                    inside = x >= np.interp(y,[466,477,493,502],[142,138,130,127]) and x<=np.interp(y,[466,479,500],[175,173,170])
                else:
                    inside = x >= np.interp(y,[470,499],[202,200]) and x<=np.interp(y,[470,477,487,499],[231,240,249,256])
                if not inside:continue
                if y<float(hem[x]) and unit=='frost_mage' and body[y,x,0]<145: continue
                foot[y,x]=body[y,x]
                if y<hem[x] and body[y,x,3]>0:
                    donor=body[min(y,472),169 if unit=='frost_mage' else 190].copy()
                    coat[y,x]=donor
                else: coat[y,x,3]=0
        for x in range(xl,xr+1):
            ids=np.flatnonzero(foot[:,x,3]>200)
            if len(ids)>15 and ids[0]<y0+9:
                foot[max(0,ids[0]-17):ids[0],x]=foot[ids[0]+5,x]
        Image.fromarray(foot).save(out/(('far','near')[idx]+'_boot.png'))
    Image.fromarray(coat).save(out/'walking_robe.png')


def effects():
    img=Image.open(ROOT/'art_sources/vfx/arcane_schools/ice_and_astrolabe.png').convert('RGBA')
    names=[('rime_lance',260),('rime_splinters',210),('rime_brooch',152),('rime_current',232),
           ('sidereal_comet',280),('sidereal_tempest',312),('sidereal_ward',244),('sidereal_star',180)]
    out=ART/'vfx/arcane_schools'
    out.mkdir(parents=True,exist_ok=True)
    w,h=img.size
    for index,(name,size) in enumerate(names):
        c,r=index%4,index//4
        patch=img.crop((round(w*c/4),round(h*r/2),round(w*(c+1)/4),round(h*(r+1)/2)))
        box=patch.getchannel('A').point(lambda a:255 if a>4 else 0).getbbox()
        patch=patch.crop(box);patch.thumbnail((size,size),Image.Resampling.LANCZOS)
        final=Image.new('RGBA',(patch.width+8,patch.height+8));final.paste(patch,(4,4))
        final.save(out/(name+'.png'))


if __name__=='__main__':
    for name in ('frost_mage','archmage'):
        split(name)
    effects()
