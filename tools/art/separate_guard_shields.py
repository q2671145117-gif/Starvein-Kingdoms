"""Repack the approved guard atlas with a rigid original shield and a revealed sleeve.

The dagger/hand registration, both original team palettes and the atlas size are
preserved. The new shield is packed in the transparent region of the sword cell.
The editable plates are private source inputs; the production atlas has two draws'
worth of rigid kit and a skinned body on a single Godot mesh.
"""
from pathlib import Path
import sys
sys.dont_write_bytecode = True

import numpy as np
from PIL import Image
from scipy import ndimage
from prepare_magic_terra import mask, register
from separate_guard_swords import clean_plate, matte, recolor_hidden, separate

ROOT = Path(__file__).resolve().parents[2]
SPECS = {
    "knight": {
        "outline": [(326,218),(328,205),(335,198),(353,188),(378,169),(403,144),(410,136),
                    (425,135),(436,137),(445,143),(463,161),(485,181),(505,198),
                    (512,207),(514,219),(514,246),(512,291),(506,336),(494,379),
                    (480,416),(465,448),(451,473),(446,482),(438,482),(429,473),
                    (411,449),(392,422),(373,393),(357,361),(346,329),(336,297),(330,266)],
        "crop": (321,131,518,487), "slot": (246,106), "bounds": (33,7,405,490)
    },
    "captain": {
        "outline": [(320,222),(325,212),(343,205),(359,195),(375,181),(390,168),(399,166),
                    (407,168),(425,178),(452,194),(467,202),(474,211),(474,243),
                    (474,275),(471,306),(466,333),(457,362),(447,385),(432,409),
                    (424,421),(416,422),(399,407),(383,390),(367,368),(354,345),
                    (344,322),(335,295),(328,269),(323,242)],
        "crop": (315,160,483,429), "slot": (145,40), "bounds": (7,7,406,469)
    }
}


def paintings(unit):
    root = ROOT / "assets/art/units" / unit
    original = Image.open(root / "formal.png").convert("RGBA")
    red = Image.open(root / "formal_red.png").convert("RGBA")
    weapon = matte(unit, original.size)
    blue_repair = clean_plate(unit, np.asarray(original), weapon, original.size)
    red_repair = recolor_hidden(blue_repair, np.asarray(original), np.asarray(red))
    return root, original, red, [(original, blue_repair), (red, red_repair)]


def build(unit):
    spec = SPECS[unit]
    root, blue, red, teams = paintings(unit)
    size = blue.size
    shape = np.asarray(mask(size,spec["outline"]), dtype=float)/255.0
    coverage = ndimage.binary_dilation(shape>0.02,iterations=2)
    # The source of any point outside the removed outline stays the team's paint.
    blend = np.clip(ndimage.distance_transform_edt(coverage)/1.6,0,1)[:,:,None]
    blue_old = np.array(separate(unit, blue, teams[0][1]).crop((0,0,*size)))
    new_plate = Image.open(ROOT / "art_sources" / unit / "guard_polish/under_shield.png").convert("RGBA")
    body = register(blue_old, coverage, new_plate, spec["bounds"])
    red_body = recolor_hidden(body,np.asarray(blue),np.asarray(red))
    for index,(original, sword_repair) in enumerate(teams):
        atlas = separate(unit, original, sword_repair)
        original_body = np.array(atlas.crop((0,0,*size)))
        repaired = np.rint(original_body*(1-blend)+(red_body if index else body)*blend)
        atlas.paste(Image.fromarray(repaired.astype(np.uint8)),(0,0))
        shield = original_body.copy()
        if unit=="captain":
            # The old sword repair crossed the fleur horizontally. Take the continuous
            # heraldic face from the pre-existing shield painting in that whole region.
            # That clean plate is aligned from the five outer shield landmarks.
            plate = Image.open(ROOT / "art_sources/captain/phase6e1/occlusion_plate.png").convert("RGBA")
            box = plate.getchannel("A").point(lambda x:255 if x>64 else 0).getbbox()
            reduced = plate.crop(box).resize((477,462),Image.Resampling.LANCZOS)
            shield_plate = Image.new("RGBA",size)
            shield_plate.paste(reduced,(6,7))
            # Align shield top/hips/tip, recorded in original painting coordinates.
            anchor = np.array([(315,166),(395,167),(474,207),(474,285),(452,363),(417,420),
                               (360,352),(327,255),(369,213),(438,245),(394,295)])
            src = np.array([(317,171),(397,168),(472,210),(471,287),(450,365),(418,421),
                            (362,351),(329,258),(370,215),(439,246),(395,297)])
            from scipy.interpolate import LinearNDInterpolator
            corners=np.array([(0,0),(519,0),(0,476),(519,476)])
            yy,xx=np.indices((size[1],size[0]))
            offset=LinearNDInterpolator(np.vstack((anchor,corners)),np.vstack((src-anchor,np.zeros((4,2)))),fill_value=0)(xx,yy)
            sampled=np.array(shield_plate)
            clean=np.stack([ndimage.map_coordinates(sampled[:,:,c],(yy+offset[:,:,1],xx+offset[:,:,0]),order=1) for c in range(4)],axis=-1)
            if index:clean=recolor_hidden(clean,np.asarray(blue),np.asarray(red))
            # A single contiguous painted panel above the blue/gold bezel seam.
            middle=np.minimum(np.clip((yy-232)/32,0,1),np.clip((394-yy)/29,0,1))
            shield=np.uint8(np.rint(shield*(1-middle[:,:,None])+clean*middle[:,:,None]))
        shield[:,:,3]=np.uint8(np.rint(shield[:,:,3]*shape))
        plate=Image.fromarray(shield).crop(spec["crop"])
        if unit=="captain":plate=plate.transpose(Image.Transpose.ROTATE_270)
        atlas.paste(plate,(size[0]+16+spec["slot"][0],spec["slot"][1]))
        team="red" if index else "blue"
        atlas.save(root / "guard" / ("armour_"+team+".png"),optimize=True)


if __name__=="__main__":
    for unit in SPECS:build(unit)
