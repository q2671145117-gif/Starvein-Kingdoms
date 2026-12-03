"""Register original hero keys and their actual weapon sockets. Run from any directory."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/art"))
from separate_guard_swords import recolor_hidden

# Guides on 650px-wide proof. Each row uses its own blank gutter.
CASTS = {
    "captain": ("royal_judgment_poses", (310,343), 304,
        [(143,274),(445,274),(130,568),(477,568)], [(90,87),(490,197),(201,521),(462,475)],
        [(194,5),(640,238),(334,573),(622,465)], 1.16, 108),
    "sharpshooter": ("piercing_poses", (324,319), 311,
        [(148,291),(479,291),(150,626),(478,626)], [(255,155),(594,144),(267,474),(565,540)],
        [(306,146),(641,136),(284,473),(566,541)], 1.05, 91),
}
CELL = np.array((480,400))
PIVOT = np.array((211,364))
COMMON_BLADE = [(472,466),(599,459),(622,465),(597,474),(470,485)]

def mask_field(frame):
    pixels = np.array(frame)
    a = pixels[:,:,3].astype(float)
    v = np.clip((a - 3) / 17, 0, 1)
    pixels[:,:,3] = np.rint(a * v * v * (3 - 2*v)).astype('uint8')
    return Image.fromarray(pixels)

def rigid_blade(master, ratio, guard, direction, foot, scale):
    # Sample the *same* inked sword blade at unit scale in all four painted grips.
    # We never deform the body, gold crossguard or glove. The common steel extends
    # past the shorter original tip and retains the original highlight and ridge.
    alpha = Image.new('L',master.size)
    ImageDraw.Draw(alpha).polygon([(round(x*ratio),round(y*ratio)) for x,y in COMMON_BLADE],fill=255)
    blade = master.copy()
    blade.putalpha(Image.fromarray(np.minimum(np.array(alpha),np.array(master.getchannel('A')))))
    orig = np.array(CASTS["captain"][4][3])
    tip = np.array(CASTS["captain"][5][3])
    def angle(v): return np.arctan2(v[1],v[0])
    turn = angle(direction) - angle(tip-orig)
    # Pillow asks where each destination pixel comes from (inverse rotation).
    rot = np.array([[np.cos(turn),np.sin(turn)],[-np.sin(turn),np.cos(turn)]])
    mat = rot*(ratio/scale)
    offset = orig*ratio - mat@(PIVOT+(guard-foot)*scale)
    coeffs = (mat[0,0],mat[0,1],offset[0],mat[1,0],mat[1,1],offset[1])
    return blade.transform(tuple(CELL),Image.Transform.AFFINE,coeffs,Image.Resampling.BICUBIC)

def pairs(points): return ', '.join(f'{n:.7f}' for uv in points for n in uv)
def main():
    for unit,(name,seams,yseam,feet,hilts,tips,scale,height) in CASTS.items():
        master=mask_field(Image.open(ROOT/'art_sources'/unit/(name+'.png')).convert('RGBA'))
        ratio=master.width/650.0
        atlas=Image.new('RGBA',(CELL[0]*4,CELL[1]))
        hit_uvs=[]
        hilt_uvs=[]
        for i in range(4):
            cx=round(seams[i//2]*ratio)
            cy=round(yseam*ratio)
            x0,x1=(cx,master.width) if i%2 else (0,cx)
            y0,y1=(cy,master.height) if i//2 else (0,cy)
            foot,guard,tip=map(lambda p: np.array(p,dtype=float),(feet[i],hilts[i],tips[i]))
            frame=master.crop((x0,y0,x1,y1))
            dest=Image.new('RGBA',tuple(CELL))
            pixscale=scale/ratio
            frame=frame.resize((round(frame.width*pixscale),round(frame.height*pixscale)),Image.Resampling.LANCZOS)
            dest.paste(frame,tuple(np.rint(PIVOT+(np.array((x0,y0))/ratio-foot)*scale).astype(int)))
            if unit=="captain":
                axis=tip-guard
                dest.alpha_composite(rigid_blade(master,ratio,guard,axis,foot,scale))
                tip=guard+axis/np.linalg.norm(axis)*np.linalg.norm(np.array(tips[-1])-hilts[-1])
            atlas.paste(dest,(CELL[0]*i,0))
            hit_uvs.append((PIVOT+(tip-foot)*scale)/CELL)
            hilt_uvs.append((PIVOT+(guard-foot)*scale)/CELL)
        folder=ROOT/'assets/art/units'/unit/'hero_cast'
        folder.mkdir(exist_ok=True)
        atlas.save(folder/(name+'.png'),optimize=True)
        refs=[np.array(Image.open(ROOT/'assets/art/units'/unit/f'formal{team}.png').convert('RGBA')) for team in ('','_red')]
        Image.fromarray(recolor_hidden(np.asarray(atlas),*refs)).save(folder/(name+'_red.png'),optimize=True)
        filepath=f"res://assets/art/units/{unit}/hero_cast/{name}"
        resource = f'''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://scripts/visuals/registered_pose_sheet.gd" id="Sheet"]
[ext_resource type="Texture2D" path="{filepath}.png" id="Paint"]
[ext_resource type="Texture2D" path="{filepath}_red.png" id="Red"]

[resource]
script = ExtResource("Sheet")
texture = ExtResource("Paint")
red_texture = ExtResource("Red")
columns = 4
frame_count = 4
foot_uv = Vector2({pairs([PIVOT/CELL])})
display_height = {height:.1f}
duration = {0.28 if unit == "captain" else 0.2}
release_uvs = PackedVector2Array({pairs(hit_uvs)})
metadata/hilt_uvs = PackedVector2Array({pairs(hilt_uvs)})
'''
        (ROOT/f'resources/visuals/hero_presentation/{unit}_cast.tres').write_text(resource)
if __name__=='__main__': main()
