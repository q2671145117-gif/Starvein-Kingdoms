"""Pack registered native silhouettes; reserve transparent bleed around each part.
Native illustration, same right-facing pose and pixel coordinates throughout.
Only concealed wing roots get eight pixels of their nearest actual pigment.
"""
from pathlib import Path
from math import ceil

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

OUT = Path("assets/art/animation/legendary_sky")
DATA = Path("resources/visuals/legendary_age")
LANDMARKS = {
    "wyvern": dict(near_root=(291,187), far_root=(357,186), near_tip=(8,102), far_tip=(506,152),
                   neck=(331,181), mouth=(391,126), tail_root=(243,221), tail_tip=(15,252),
                   near_throw=(44,97), far_throw=(-15,59), period=.68),
    "phoenix": dict(near_root=(297,176), far_root=(377,174), near_tip=(79,24), far_tip=(509,39),
                    neck=(345,164), mouth=(386,115), tail_root=(291,213), tail_tip=(12,280),
                    near_throw=(24,76), far_throw=(-23,77), period=1.36),
    "dragon_king": dict(near_root=(309,198), far_root=(384,194), near_tip=(7,112), far_tip=(508,169),
                        neck=(343,200), mouth=(401,114), tail_root=(272,236), tail_tip=(13,332),
                        near_throw=(33,68), far_throw=(-12,46), period=1.63),
}
WINGS = {
    "wyvern": [
        [(368,142),(380,124),(405,102),(405,82),(404,58),(518,42),(520,238),
         (367,239),(348,216),(343,208),(348,197),(353,190),(352,173),(351,159)],
        [(0,0),(245,0),(249,57),(236,71),(235,96),(243,121),(243,142),(261,151),
         (275,160),(287,170),(301,177),(308,185),(296,187),(285,193),(273,196),
         (256,193),(244,185),(236,181),(225,181),(217,185),(208,188),(200,194),
         (192,209),(143,203),(80,200),(0,186)]],
    "phoenix": [
        [(377,163),(386,157),(392,149),(398,132),(409,119),(428,111),(444,98),
         (461,77),(510,28),(520,30),(520,235),(389,232),(376,227),(374,214),
         (373,204),(368,195),(373,183)],
        [(0,7),(153,5),(165,30),(201,67),(212,81),(224,98),(236,104),(245,123),
         (253,145),(261,151),(274,155),(287,162),(298,165),(308,175),
         (302,181),(301,192),(296,198),(292,202),(281,208),(265,214),
         (243,217),(230,213),(214,213),(198,217),(168,211),(157,207),(134,202),
         (117,192),(74,186),(35,155)]],
    "dragon_king": [
        [(382,173),(402,156),(408,137),(407,122),(412,99),(428,86),(450,69),
         (520,54),(520,252),(448,261),(419,264),(404,249),(399,236),(395,220),
         (391,212),(388,198),(381,188)],
        [(0,0),(176,1),(202,23),(228,50),(234,74),(236,97),(238,122),
         (246,141),(262,152),(278,165),(291,175),(306,185),(311,195),
         (302,204),(291,210),(276,214),(262,218),(248,222),(239,222),
         (228,214),(215,212),(201,214),(187,219),(174,229),(159,238),
         (140,244),(116,247),(85,236),(63,232),(0,224)]],
}
# Five actual feather ribbons. Weighted colour seeds retain each curving shape
# and cream eye while the bordering bands touch. The outline stops at the rump.
TAIL = [(0,185),(27,183),(64,184),(99,184),(128,193),(141,202),
        (170,215),(191,217),(214,218),(243,213),(259,205),(279,199),
        (282,204),(279,215),(274,225),(275,237),(274,252),(277,274),
        (273,297),(261,319),(249,333),(239,356),(0,356)]
RIBS = [
    [(37,211),(82,207),(125,216),(177,236),(217,241),(249,226),(274,210)],
    [(12,276),(57,276),(100,242),(144,235),(192,246),(222,247),(252,231),(274,215)],
    [(55,308),(94,307),(121,270),(155,262),(202,260),(229,250),(260,229)],
    [(110,334),(147,327),(173,290),(200,280),(223,273),(249,245),(267,230)],
    [(172,344),(214,332),(239,298),(245,280),(259,253),(266,237)],
]
RAY = {
    "phoenix": [(218,35),(263,9),(414,0),(445,81),(443,122),(402,139),(385,143),
                (396,124),(390,112),(396,101),(404,92),(400,83),(393,80),(382,84),
                (374,65),(352,53),(332,45),(309,47),(300,60),(292,70),(290,90),
                (279,95),(268,112),(262,134),(252,143),(239,136),(234,102),(218,85)],
    "dragon_king": [(242,17),(285,0),(394,0),(433,29),(429,78),(441,84),(433,96),
                    (413,103),(408,117),(392,131),(384,133),(399,119),(399,103),
                    (388,95),(385,79),(369,66),(347,53),(326,52),(305,61),
                    (291,80),(282,95),(279,113),(285,129),(298,136),(298,147),
                    (282,152),(257,144),(247,132),(247,106),(239,98),(224,94),
                    (227,82),(248,76),(247,57)],
}


def stencil(image, polygon):
    mask = Image.new("1",image.size)
    ImageDraw.Draw(mask).polygon(polygon,fill=1)
    return np.asarray(mask).copy()


def pack(name):
    src = Image.open(Path("assets/art/units")/name/"formal.png").convert("RGBA")
    rgba = np.asarray(src)
    h, w = rgba.shape[:2]
    y, x = np.ogrid[:h,:w]
    r, g, b = (rgba[:,:,i].astype(float) for i in range(3))
    occupied = np.zeros((h,w),dtype=bool)
    layers = []

    def add(label,region,bleed=0):
        region &= ~occupied
        occupied[:] |= region
        result = np.array(rgba)
        result[~region] = 0
        if bleed:
            d, near = ndimage.distance_transform_edt(~(region & (rgba[:,:,3]>132)),return_indices=True)
            back = (~region) & (rgba[:,:,3]>202) & (d<bleed)
            result[back] = rgba[near[0][back],near[1][back]]
        im = Image.fromarray(result)
        # Outlying near-invisible antialias specks may be far from the figure.
        # Include the entire alpha silhouette; pack exact native pixel bounds.
        box=im.getchannel("A").getbbox()
        layers.append((label,box,im.crop(box)))

    if name in RAY:
        # Ring, sun points and clouds are primarily ochre/cream; keep the red
        # phoenix crest or the purple dragon brow fixed to the head.
        ray = stencil(src,RAY[name])
        if name=="phoenix":
            # Include the white centre of each cloud and sun point, not just
            # yellow pixels. At the inner lower rim the red crest is in front.
            ray &= ((y<73)&((x<295)|(x>367)|(y<42))) | ((g>110)&(r>160)&(g>.63*r)&(b<.91*r))
        else:
            # White enamel sun/moon inlays are part of the actual gold halo.
            ray &= (y<44)|((x<276)&(y>57)&(y<140))|((x>391)&(y<130))|((g>100)&(r>144)&(g>.66*r)&(b<.86*r))
        add("halo",ray)
    for i,outline in enumerate(WINGS[name]):
        reg=stencil(src,outline)
        # Protect the beak/neck on the right wing's occluding edge.
        if name=="wyvern" and i==0:
            reg &= ~((y<141)&(x<398))
        if name=="wyvern" and i==1:
            # The upright spike on the membrane joins it above the shoulder.
            reg |= stencil(src,[(213,105),(246,101),(249,114),(246,140),(260,151),(245,153),(216,143)])
        if name=="phoenix" and i==0:
            reg &= ~((x<390)&(y>164)&(b>g))
        if name=="dragon_king" and i==0:
            reg &= ~((x<405)&(y<147)&(r>b+9))
        add("far" if i==0 else "near",reg,7)
    if name=="phoenix":
        reg=stencil(src,TAIL)&~occupied
        # Keep free-floating gold sparkles on their own registration.
        lab, num=ndimage.label(reg & (rgba[:,:,3]>95))
        if num:
            counts=np.bincount(lab.ravel());counts[0]=0
            large=np.isin(lab,np.flatnonzero(counts>150))
            reg &= ndimage.binary_dilation(large,iterations=3)
        costs=[]
        for i,line in enumerate(RIBS):
            line_mask=Image.new("1",src.size)
            ImageDraw.Draw(line_mask).line(line,fill=1,width=2)
            d=ndimage.distance_transform_edt(~np.asarray(line_mask))
            chroma = [((r-g)>48)&(g<170), ((r-g)>27)&(g>b+37)&(g>162),
                      (g>r+10)&(g>b-2), (b>r+12)&(b>g+4), (r>g+8)&(b>g+6)][i]
            # An eye is ivory inside the coloured band; use distance to local
            # coloured pigment as well as the centerline when inferring ownership.
            seeds=reg & chroma & (rgba[:,:,3]>172) & (d<29)
            colour_distance=ndimage.distance_transform_edt(~seeds)
            costs.append(d*.49+colour_distance*.82)
        assignment=np.argmin(np.stack(costs,axis=0),axis=0)
        for i in range(4,-1,-1):
            add("tail"+str(i), reg & (assignment==i),3)
    add("body",~occupied)
    pad=5; maximum=1000
    x0=y0=row=0
    entry=[]
    for label,box,piece in layers:
        if x0+piece.width+2*pad>maximum:
            x0=0;y0+=row;row=0
        entry.append((label,box,x0+pad,y0+pad,piece))
        x0+=piece.width+2*pad
        row=max(row,piece.height+2*pad)
    final_w=max(dx+piece.width+pad for _,_,dx,dy,piece in entry)
    out=Image.new("RGBA",(final_w,y0+row))
    bounds=[];atlas_origins=[];labels=[]
    for label,box,dx,dy,piece in entry:
        out.paste(piece,(dx,dy))
        bounds.extend([box[0],box[1],piece.width,piece.height])
        atlas_origins.extend([dx,dy])
        labels.append(label)
    out.save(OUT/(name+".png"),optimize=True)
    conf=LANDMARKS[name]
    def values(v): return ",".join(map(str,v))
    doc='''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://scripts/visuals/legendary_age/sky_rig.gd" id="Rig"]
[ext_resource type="Texture2D" path="res://assets/art/animation/legendary_sky/'''+name+'''.png" id="Paint"]

[resource]
script = ExtResource("Rig")
'''
    doc+=f'unit_id = &"{name}"\ncanvas_size = Vector2({w},{h})\natlas = ExtResource("Paint")\n'
    doc+='parts = PackedStringArray('+','.join('"'+s+'"' for s in labels)+')\n'
    doc+=f'source_rects = PackedInt32Array({values(bounds)})\nuv_origins = PackedVector2Array({values(atlas_origins)})\n'
    for k,v in conf.items():doc+=f'{k} = '+(f'Vector2({values(v)})' if isinstance(v,tuple) else str(v))+'\n'
    doc+=crowd_fields([(label,piece) for label,_,_,_,piece in entry])
    (DATA/("sky_"+name+".tres")).write_text(doc)


def plan_alpha(piece,label):
    # Keep a five-source-pixel apron around all nonzero alpha before choosing
    # triangles, so transparent-edge filtering survives the coarser UV mesh.
    alpha=np.array(piece.getchannel("A"))
    height,width=alpha.shape
    spacing=24 if label=="body" else 25 if label in ("near","far") else 32
    nx,ny=ceil(width/spacing),ceil(height/spacing)
    ys,xs=np.nonzero(ndimage.maximum_filter(alpha, size=11, mode="constant")>0)
    u,v=(xs+0.5)*nx/width,(ys+0.5)*ny/height
    cell=np.floor(u).astype(int)+nx*np.floor(v).astype(int)
    diagonal=(u%1-v%1)
    # A pixel whose square overlaps the diagonal is covered by both sides.
    margin=.5*(nx/width+ny/height)
    mask=np.zeros(nx*ny,dtype=np.uint8)
    np.bitwise_or.at(mask,cell,(diagonal<=margin).astype(np.uint8))
    np.bitwise_or.at(mask,cell,2*(diagonal>=-margin).astype(np.uint8))
    return nx,ny,mask.tolist()

def crowd_fields(entries):
    grids=[];masks=[]
    for label,piece in entries:
        x,y,mask=plan_alpha(piece,label);grids.extend([x,y])
        masks.append("PackedByteArray("+",".join(map(str,mask))+")")
    return 'crowd_grids = PackedVector2Array('+','.join(map(str,grids))+')\n'+'crowd_triangle_masks = Array[PackedByteArray](['+','.join(masks)+'])\n'



def prepare_effects():
    tint_dir = Path("assets/art/effects/legendary_sky")
    rects={
        "solar_feathers_master":[("sun_feather",(70,0,748,503),196),("sun_wheel",(793,0,1517,500),232),
                                 ("feather_cocoon",(92,498,706,1024),224),("sun_bolt",(712,556,1536,957),234)],
        "aerial_breath_master":[("royal_breath",(0,0,951,502),408),("astral_contact",(995,0,1536,495),201),
                                ("slipstream",(0,529,929,1024),305),("sky_claw",(980,530,1536,1024),194)]}
    for sheet,cells in rects.items():
        src=Image.open(Path("art_sources/vfx/legendary_sky")/(sheet+".png")).convert("RGBA")
        for label,box,limit in cells:
            cell=np.array(src.crop(box))
            alpha=cell[:,:,3]/255.0
            # Preserve the fine brushwork against the sunlit battlefield.
            # Fade just the soft outside bleed at the master sheet boundary.
            h,w=alpha.shape
            ys,xs=np.ogrid[:h,:w]
            edge=np.minimum(np.minimum(xs,w-1-xs),np.minimum(ys,h-1-ys))
            alpha=np.power(alpha,.80)*np.minimum(1.0,edge/4.0)
            cell[:,:,3]=np.round(alpha*255)
            q=Image.fromarray(cell)
            q.thumbnail((limit,limit),Image.Resampling.LANCZOS)
            q.save(tint_dir/(label+".png"),optimize=True)


if __name__=="__main__":
    OUT.mkdir(exist_ok=True,parents=True)
    DATA.mkdir(exist_ok=True,parents=True)
    for actor in LANDMARKS: pack(actor)
    prepare_effects()
