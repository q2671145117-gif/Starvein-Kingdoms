"""Extract painted planets, cannon fittings and celestial light texture from original RGBA art.
Requires Pillow, NumPy and SciPy. No runtime dependency. Run from any working directory.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve

ROOT = Path(__file__).resolve().parents[2]
VIS = ROOT / 'resources/visuals/legendary_age'


def poly(shape, points):
    im = Image.new('L', (shape[1], shape[0]))
    ImageDraw.Draw(im).polygon(points, fill=255)
    return np.asarray(im) > 0


def ellipse(x, y, center, radius, tilt=0):
    u = x-center[0] - (y-center[1])*tilt
    return (u/radius[0])**2 + ((y-center[1])/radius[1])**2


def underpaint(source, holes):
    """Continue neighbouring painted colours under the small travelling fittings."""
    y, x = np.nonzero(holes)
    if len(x) == 0:
        return source.copy()
    inside = np.full(holes.shape, -1)
    inside[y,x] = np.arange(len(x))
    rhs = np.zeros((len(x), 4))
    ls = sparse.lil_matrix((len(x), len(x)))
    ids = np.arange(len(x))
    ls[ids, ids] = 4
    ink = source.astype(float)/255
    ink[:,:,:3] *= ink[:,:,3,None]
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
        sx = (x+dx).clip(0,holes.shape[1]-1)
        sy = (y+dy).clip(0,holes.shape[0]-1)
        interior = holes[sy,sx]
        ls[ids[interior], inside[sy[interior],sx[interior]]] = -1
        rhs[~interior] += ink[sy[~interior],sx[~interior]]
    pixels = np.clip(spsolve(ls.tocsc(),rhs), 0, 1)
    pixels[:,:3] /= np.maximum(pixels[:,3,None],1/255.)
    restored = source.copy()
    restored[y,x] = np.round(np.clip(pixels,0,1)*255).astype('uint8')
    return restored


def queen(source):
    y,x = np.indices(source.shape[:2])
    shape = y.shape
    # The three golden Saturn rings are tipped at different angles in the approved painting.
    left = ellipse(x,y,(93,131),(22.6,22.8)) < 1
    left |= poly(shape,[(51,146),(55,136),(78,122),(118,115),(129,114),(134,119),(125,130),(105,140),(80,146)])
    right = ellipse(x,y,(482,143),(16,16)) < 1
    right |= poly(shape,[(460,129),(469,128),(489,131),(513,144),(510,152),(498,153),(474,145),(461,136)])
    palm = ellipse(x,y,(407,152),(26,25)) < 1
    palm |= poly(shape,[(367,165),(366,158),(382,147),(408,140),(440,140),(449,146),(443,153),(423,163),(392,173),(372,172)])
    gem = poly(shape,[(135,33),(144,50),(138,70),(129,53)])
    pins = {'west_planet':left,'east_planet':right,'palm_orb':palm,'crown_gem':gem}
    # Visible crescent/constellation strokes of the rear zodiac. Its perimeter is partly
    # hidden by hair and crown. The source below these registration windows remains untouched.
    windows = poly(shape,[(112,119),(119,95),(148,70),(178,54),(208,48),(226,50),(235,54),
                          (221,67),(202,74),(185,85),(163,107),(151,126),(144,135),(131,123)])
    windows |= poly(shape,[(328,54),(349,57),(370,67),(393,84),(408,102),(414,119),(402,123),
                           (384,120),(367,98),(348,85),(333,77)])
    return pins,windows


def cannon(source):
    y,x = np.indices(source.shape[:2])
    shape = y.shape
    rgb = source[:,:,:3].astype(float)
    violet = (rgb[:,:,2] > rgb[:,:,0]+1) & (rgb[:,:,2] > rgb[:,:,1]+3)
    crystal = poly(shape,[(251,81),(266,103),(296,149),(273,190),(260,226),
                          (251,242),(240,224),(220,188),(199,156),(217,123),(234,103)]) & violet
    # The central white-gold brooch lies in front of the crystal.
    r1 = ellipse(x,y,(327,160),(27.5,66),0.026)
    r2 = ellipse(x,y,(367,158),(23.0,52),0.040)
    rings = {'crown_coil':(r1 < 1.08)&(r1>0.37)&(x<354),
             'throat_coil':(r2 < 1.10)&(r2>0.34)&(x<394)}
    tip = poly(shape,[(399,134),(411,127),(430,115),(435,102),(424,84),(444,90),(461,101),
                      (470,118),(476,135),(488,146),(519,152),(514,165),(485,175),(474,183),
                      (466,202),(447,220),(426,227),(436,201),(426,187),(403,177),(390,168),(402,156)])
    tip &= (x>414) | (np.abs(y-157)<21)
    tip &= ~(rings['crown_coil'] | rings['throat_coil'])
    return {'prism':crystal,**rings,'muzzle':tip},None


def zodiac(original, window, step, center=(263,195), axes=(165,148)):
    # Sample ONLY the exposed back ring. Warp UVs along its own elliptical tangent;
    # fade to identity at existing hair/metal boundaries so these never melt into the sky.
    # Periodic phase gives the visible constellations a circulating light while the
    # three freely travelling planets move independently of the moving lace.
    y,x = np.indices(window.shape, dtype=float)
    cx,cy=center
    rx,ry=axes
    theta = np.arctan2((y-cy)/ry,(x-cx)/rx)
    ph = np.pi*2*step/24
    edge = ndimage.distance_transform_edt(window)
    w = np.clip(edge/8,0,1)
    drift = (1-np.cos(ph))*0.039 + np.sin(ph)*0.043
    shift = drift*w
    rr = np.hypot((x-cx)/rx,(y-cy)/ry)
    sx = cx + rx*rr*np.cos(theta+shift)
    sy = cy + ry*rr*np.sin(theta+shift)
    sampled = np.stack([ndimage.map_coordinates(original[:,:,ch],(sy,sx),order=1,mode='nearest') for ch in range(4)],axis=2)
    # Light travels around painted lettering only; the constellations keep their authored shapes.
    light = (np.cos(theta*2.5 - ph)-np.cos(theta*2.5))*6*w
    sampled[:,:,:3] = np.clip(sampled[:,:,:3].astype(float)+light[:,:,None],0,255).astype('uint8')
    sampled[~window] = 0
    return Image.fromarray(sampled)


def gilded_coil(plate, center):
    # Rotate the bevel glint around the real golden ring, preserving its original
    # transparent bore, enamel painting and silhouette in every frame.
    pix=np.array(plate)
    h,w=pix.shape[:2]
    y,x=np.indices((h,w),dtype=float)
    angle=np.arctan2((y-center[1])/(h*0.50),(x-center[0])/(w*0.50))
    atlas=Image.new('RGBA',(6*w,4*h))
    pigment=pix[:,:,:3].astype(float)
    metallic=np.clip((pigment[:,:,0]-pigment[:,:,2]+25)/80,0,1)
    for step in range(24):
        phase=step*2*np.pi/24
        spec=np.maximum(np.cos(angle-phase),0)**6
        rest=np.maximum(np.cos(angle),0)**6
        value=(spec-rest)*metallic
        visible=pix.copy()
        visible[:,:,:3]=np.clip(pigment+value[:,:,None]*np.array([26,37,57]),0,255).astype('uint8')
        atlas.paste(Image.fromarray(visible),((step%6)*w,(step//6)*h))
    return atlas


def export_rig(unit):
    srcdir = ROOT / 'assets/art/units' / unit
    out = srcdir / 'astral'
    out.mkdir(exist_ok=True)
    original = np.array(Image.open(srcdir/'formal.png').convert('RGBA'))
    source = original.copy()
    masks,window = (queen if unit=='star_queen' else cannon)(source)
    layers = {}
    cut = np.zeros(source.shape[:2], dtype=bool)
    for key,mask in masks.items():
        mask &= ~cut & (source[:,:,3]>0)
        cut |= mask
        plate = source.copy()
        plate[~mask] = 0
        im = Image.fromarray(plate)
        rect = im.getchannel('A').getbbox()
        sprite=im.crop(rect)
        sprite.save(out/(key+'.png'),optimize=True)
        if key in ('crown_coil','throat_coil'):
            cx,cy=(327,160) if key=='crown_coil' else (367,158)
            gilded_coil(sprite,(cx-rect[0],cy-rect[1])).save(out/(key+'_turn.png'),optimize=True)
            layers[key+'_turn']=rect[:2]
        layers[key] = rect[:2]
    body = underpaint(source,cut)
    # The cannon muzzle points into clear air. Where it used to silhouette the sky,
    # transparent space belongs behind it, not an elongated copy of the tip.
    if unit=='star_cannon':
        y,x=np.indices(cut.shape)
        body[masks['muzzle'] & ((x>422)|((x>403)&(np.abs(y-157)>45)))]=0
    Image.fromarray(body).save(out/'body.png',optimize=True)
    layers['body'] = (0,0)
    if window is not None:
        y,x=np.indices(window.shape)
        foot_ring=(ellipse(x,y,(281,369),(143,16)) < 1.05)&(ellipse(x,y,(281,369),(109,8))>0.79)&(y>=360)
        foot_ring &= ~poly(window.shape,[(266,352),(284,344),(306,362),(302,384),(280,388),(261,378)])
        for key,clip,center,axes in [('zodiac',window,(263,195),(165,148)),('foot_ring',foot_ring,(281,369),(143,16))]:
            rect=Image.fromarray(clip).getbbox()
            w,h=rect[2]-rect[0],rect[3]-rect[1]
            atlas=Image.new('RGBA',(6*w,4*h))
            for step in range(24):
                atlas.paste(zodiac(source,clip,step,center,axes).crop(rect),((step%6)*w,(step//6)*h))
            atlas.save(out/(key+'.png'),optimize=True)
            layers[key]=rect[:2]
    base=unit.removeprefix('star_')
    resources=['[gd_resource type="Resource" format=3]','',
        '[ext_resource type="Script" path="res://scripts/visuals/legendary_age/astral_rig.gd" id="Rig"]']
    for key in layers:
        resources.append(f'[ext_resource type="Texture2D" path="res://assets/art/units/{unit}/astral/{key}.png" id="{key}"]')
    resources.extend(['','[resource]','script = ExtResource("Rig")',f'source_size = Vector2({original.shape[1]}, {original.shape[0]})',
                      'plates = Dictionary[StringName, Texture2D]({'+', '.join(f'&"{k}": ExtResource("{k}")' for k in layers)+'})',
                      'origins = Dictionary[StringName, Vector2]({'+', '.join(f'&"{k}": Vector2({p[0]}, {p[1]})' for k,p in layers.items())+'})'])
    (VIS/('astral_'+base+'.tres')).write_text('\n'.join(resources)+'\n')


def spells():
    im=Image.open(ROOT/'art_sources/vfx/astral_court/celestial_prints.png').convert('RGBA')
    w,h=im.size
    # The hand-painted tails do not stop at the geometric quadrant dividers.
    assert (w,h)==(1536,1024), 'verify the painted landmark boxes for a new master'
    frames={'galaxy':(0,0,786,620),'corona':(790,0,w,565),
            'lance':(0,640,870,916),'prism_impact':(876,565,w,h)}
    for name,box in frames.items():
        part=im.crop(box)
        edge=part.getchannel('A').point(lambda a: 255 if a>6 else 0).getbbox()
        l,t,r,b=edge
        part=part.crop((max(0,l-4),max(0,t-4),min(part.width,r+4),min(part.height,b+4)))
        part.thumbnail((416,300) if name=='lance' else (284,284),Image.Resampling.LANCZOS)
        part.save(ROOT/f'assets/art/vfx/astral_court/{name}.png',optimize=True)


if __name__ == '__main__':
    export_rig('star_queen')
    export_rig('star_cannon')
    spells()
