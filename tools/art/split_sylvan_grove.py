"""Register the two approved elf portraits and export the painted forest VFX.

Masks select existing artwork. Nearby pixels of the robe fill material hidden behind
the staff; no character artwork is synthesized. Run from any directory with Pillow,
NumPy and SciPy. The separate VFX master is archived in art_sources/vfx/sylvan_grove.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def polygon(size, points):
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return np.array(mask) != 0


def cropped_layer(pixels, mask):
    image = pixels.copy()
    image[~mask] = 0
    return image


def priest():
    root = ROOT / "assets/art/units/priest"
    source = np.array(Image.open(root / "formal.png").convert("RGBA"))
    height, width = source.shape[:2]
    y, x = np.indices((height, width))
    size = width, height
    # Upper curled fork is silhouetted against open air. Its leftmost leaf approaches the ear.
    crown = polygon(size, [(287,2),(459,0),(459,246),(344,245),(314,235),(304,209),
                           (312,187),(304,162),(306,148),(300,143),(306,129),(313,119),
                           (303,106),(306,91),(308,82),(291,69),(286,61)])
    # The stem runs from the twig below the crystal to the gold ferrule beneath both hands.
    rod = (abs(x-(438-0.487*y)) < 22) & (y>=212) & (y<446)
    ferrules = polygon(size, [(205,443),(212,441),(227,448),(225,457),(219,465),(210,462),(201,459),(198,453)])
    lower_wood = polygon(size, [(205,455),(222,461),(216,475),(211,480),(193,473)])
    cap = polygon(size, [(191,470),(199,468),(214,477),(216,489),(194,504),(189,504),(186,478)])
    # Pixel-color limits at the ferrules avoid carrying a square of pale skirt or boot into the air.
    rgb=source[...,:3].astype(int)
    gold=(rgb[...,0] > rgb[...,1]+13)&(rgb[...,1] > rgb[...,2]+8)
    wood=(rgb[...,0]>rgb[...,1]+15)&(rgb[...,1]<159)&(rgb[...,2]<133)
    hands=polygon(size,[(283,252),(313,250),(323,258),(324,281),(312,297),(289,294),(281,284)])|polygon(size,[(243,313),(266,311),(283,323),(287,337),(276,356),(258,363),(237,352),(230,342)])
    skin=(rgb[...,0]>215)&(rgb[...,0]>rgb[...,1]+22)&(rgb[...,1]>rgb[...,2]+8)&(rgb[...,1]<rgb[...,2]+29)
    hand_layer = hands & skin
    staff = crown | (rod & wood) | ((ferrules | cap) & gold) | (lower_wood & wood) | hand_layer
    staff &= source[...,3]>0
    part=cropped_layer(source,staff)
    garment=source.copy()
    garment[staff]=0
    # Across the robe and wrist the staff conceals an unpainted strip. Copy the nearest
    # cloth/flesh on either side in that local region. The top of the staff is entirely airborne.
    local=staff&(y>=254)&(y<471)&(x < 318)
    empty = source[...,3] < 12
    valid = ~staff & ~empty
    _,nearest=distance_transform_edt(~valid,return_indices=True)
    values=source[nearest[0],nearest[1]]
    left=source[y,np.clip(x-14,0,width-1),3]
    right=source[y,np.clip(x+14,0,width-1),3]
    fill=local & (left>100)&(right>100)
    garment[fill]=values[fill]
    # In the skirt the brown rod covers two different panels. Continue the same row
    # of each adjacent cloth up to their seam rather than reusing a dark rod-edge pixel.
    belt=(y>=354)&(y<=445)&(np.abs(x-(438-0.487*y)) < 15)&staff
    donor=(x+np.where(x<(438-0.487*y),-25,25)).clip(0,width-1)
    garment[belt]=source[y,donor][belt]
    # Below the hem the shoe is visible only on the right-hand side of the ferrule.
    lower=staff&(y>468)
    garment[lower]=0
    inside_boot=lower&(x>214)&(y>477)
    garment[inside_boot]=source[y,np.clip(x+15,0,width-1)][inside_boot]
    Image.fromarray(garment).save(root/'motion/vestment.png',optimize=True)
    Image.fromarray(part).save(root/'motion/branch_and_grips.png',optimize=True)


def queen():
    root=ROOT/'assets/art/units/elf_queen'
    source=np.array(Image.open(root/'formal.png').convert('RGBA'))
    height,width=source.shape[:2]
    y,x=np.indices((height,width))
    # Registered floating seed and its associated glints sit above the raised palm.
    area=polygon((width,height),[(390,93),(513,82),(513,228),(462,229),(444,224),
                 (430,231),(424,228),(408,225),(389,209),(384,185),(386,164),(394,146)])
    # The exposed skin at the top of the fingers belongs to the arm mesh.
    rgb=source[...,:3].astype(int)
    skin=(y>211)&(rgb[...,0] > rgb[...,1]+13)&(rgb[...,0] > rgb[...,2]+18)
    area &= ~skin
    body=source.copy()
    body[area]=0
    Image.fromarray(body).save(root/'motion/court_gown.png',optimize=True)
    Image.fromarray(cropped_layer(source,area)).crop((384,82,514,234)).save(root/'motion/palm_seed.png',optimize=True)


def spells():
    master=Image.open(ROOT/'art_sources/vfx/sylvan_grove/master.png').convert('RGBA')
    w,h=master.size
    frames={'restorative_anemone':(0,0,w//2,h//2),'leafward':(w//2,0,w,h//2),
            'seed_comet':(0,h//2,w//2,h),'germination':(w//2,h//2,w,h)}
    for name,box in frames.items():
        part=master.crop(box)
        extent=part.getchannel('A').point(lambda a: 255 if a>2 else 0).getbbox()
        l,t,r,b=extent
        part=part.crop((max(0,l-5),max(0,t-5),min(part.width,r+5),min(part.height,b+5)))
        part.thumbnail((256,256),Image.Resampling.LANCZOS)
        part.save(ROOT/f'assets/art/vfx/sylvan_grove/{name}.png',optimize=True)


if __name__=='__main__':
    priest()
    queen()
    spells()
