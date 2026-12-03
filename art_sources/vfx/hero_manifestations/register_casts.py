"""Keep the illustrated skirt hem / lower orbit fixed throughout each four-key cast."""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
CELL = (352,320)
PIVOT = (178,302)
# Guide points on the 650px-wide art proof, chosen on the same garment/orbit feature.
# Source coordinates are measured, not inferred from the moving hand or hair.
CASTS = {
    "elf_queen": ("life_hymn_poses", 304, 332, [(179,285),(490,285),(175,596),(498,597)], 278),
    "star_queen": ("stellar_blessing_poses", 308, 325, [(166,276),(492,276),(161,605),(493,606)], 277),
}

def main():
    for unit, (file, split_y, split_x, pivots, height) in CASTS.items():
        master = Image.open(ROOT/"art_sources"/unit/(file+".png")).convert("RGBA")
        ratio = master.width/650
        xcut = round(split_x*ratio)
        ycut = round(split_y*ratio)
        atlas = Image.new("RGBA",(4*CELL[0],CELL[1]))
        factor = 280/(height*ratio)
        for i,(px,py) in enumerate(pivots):
            x0,x1 = (xcut,master.width) if i%2 else (0,xcut)
            y0,y1 = (ycut,master.height) if i//2 else (0,ycut)
            frame = master.crop((x0,y0,x1,y1))
            alpha = np.asarray(frame.getchannel('A')).copy()
            # Keep true soft edges, taper only the exported near-zero field.
            v=np.clip((alpha.astype(float)-3)/17,0,1)
            alpha = np.rint(alpha*v*v*(3-2*v)).astype(np.uint8)
            frame.putalpha(Image.fromarray(alpha))
            frame = frame.resize((round(frame.width*factor),round(frame.height*factor)),Image.Resampling.LANCZOS)
            pos = (round(PIVOT[0]-(px*ratio-x0)*factor),round(PIVOT[1]-(py*ratio-y0)*factor))
            canvas = Image.new('RGBA',CELL)
            canvas.paste(frame,pos)
            atlas.paste(canvas,(i*CELL[0],0))
        directory = ROOT/'assets/art/units'/unit/'hero_cast'
        directory.mkdir(parents=True,exist_ok=True)
        atlas.save(directory/(file+'.png'),optimize=True)

if __name__ == '__main__':
    main()
