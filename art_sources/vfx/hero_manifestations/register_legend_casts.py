"""Register the dragon's jaw and riderless flight center, and the sword artist's levitation seal."""
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[3]
# Measured on independent 650px-long-edge color proofs. Floaters do not touch
# the ground: register the virtual foot / seal rather than chasing a wingtip.
CASTS={
    'dragon_king': ('divine_breath_poses',650,(310,200),[(144,181),(481,183),(146,399),(475,401)],
                    [(212,67),(605,78),(250,303),(549,273)], (416,319), (202,292), 1.13, 131),
    'wuji_sword_immortal': ('myriad_swords_poses',594,(294,316),[(145,278),(447,278),(143,606),(448,607)],
                    [], (354,350), (177,308), 1.0, 97)
}
for unit,(name,guidesize,cut,feet,mouths,cell,pivot,scale,height) in CASTS.items():
    master=Image.open(ROOT/'art_sources'/unit/(name+'.png')).convert('RGBA')
    ratio=master.width/guidesize
    cutx,cuty=(round(t*ratio) for t in cut)
    atlas=Image.new('RGBA',(4*cell[0],cell[1]))
    sockets=[]
    for i,foot in enumerate(feet):
        x0,x1=(cutx,master.width) if i%2 else (0,cutx)
        y0,y1=(cuty,master.height) if i//2 else (0,cuty)
        frame=master.crop((x0,y0,x1,y1))
        alpha=np.asarray(frame.getchannel('A')).astype(float)
        v=np.clip((alpha-3)/17,0,1)
        frame.putalpha(Image.fromarray(np.rint(alpha*v*v*(3-2*v)).astype('uint8')))
        frame=frame.resize((round(frame.width*scale/ratio),round(frame.height*scale/ratio)),Image.Resampling.LANCZOS)
        anchor=np.array(pivot)+(np.array((x0,y0))/ratio-foot)*scale
        tile=Image.new('RGBA',cell)
        tile.paste(frame,tuple(np.rint(anchor).astype(int)))
        atlas.paste(tile,(i*cell[0],0))
        if mouths:sockets.append((np.array(pivot)+(np.array(mouths[i])-foot)*scale)/cell)
    dest=ROOT/'assets/art/units'/unit/'hero_cast'
    dest.mkdir(exist_ok=True)
    atlas.save(dest/(name+'.png'),optimize=True)
    uv=lambda a:', '.join(f'{v:.7f}' for v in a)
    sheet=f'''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://scripts/visuals/registered_pose_sheet.gd" id="Key"]
[ext_resource type="Texture2D" path="res://assets/art/units/{unit}/hero_cast/{name}.png" id="Art"]

[resource]
script = ExtResource("Key")
texture = ExtResource("Art")
columns = 4
frame_count = 4
foot_uv = Vector2({uv(np.array(pivot)/cell)})
display_height = {height:.1f}
duration = {0.55 if mouths else 1.8}
'''
    if sockets:sheet+='release_uvs = PackedVector2Array('+uv(np.array(sockets).ravel())+')\n'
    (ROOT/f'resources/visuals/hero_presentation/{unit}_cast.tres').write_text(sheet)
