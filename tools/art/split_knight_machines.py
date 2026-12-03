"""Register and extract moving details from the shipped RGBA images, in original pixel coordinates.

Usage: python tools/art/split_knight_machines.py from the project root (numpy, scipy, Pillow).
Masks below only select original painted pixels. Donor regions for occluded wood, cloth,
the bowl inside and the bottom of the stone come from that same character.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt

ROOT = Path(__file__).resolve().parents[2] / "assets/art/units"


def poly(size, xy):
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).polygon(xy, fill=255)
    return np.asarray(mask) > 0


def layer(pixels, mask):
    part = pixels.copy()
    part[..., 3][~mask] = 0
    part[part[..., 3] == 0] = 0
    return part


def write(path, image, box=None):
    img = Image.fromarray(image)
    if box:
        img = img.crop(box)
    img.save(path, optimize=True)


def catapult(pixels, out, side):
    h, w = pixels.shape[:2]
    yy, xx = np.indices((h, w))
    # Keep both metal axle caps and the banner on the stationary chassis.
    thrower = poly((w,h), [(0,0),(178,0),(174,102),(246,140),(245,146),(237,156),
              (234,171),(235,178),(226,198),(165,176),(151,172),(144,176),
              (131,172),(119,163),(94,160),(0,160)])
    cable = poly((w,h), [(142,161),(161,165),(130,231),(111,225)])
    banner = poly((w,h), [(362,43),(485,40),(485,147),(421,147),(399,133),(374,125),(362,124)])
    # Semi-elliptical crop follows the stone/bowl seam. The image mask preserves the painted edge.
    edge = [(25,65),(29,72),(40,79),(58,85),(78,90),(103,94),(122,94),(137,91),(145,86),(148,75)]
    stone = poly((w,h), [(22,0),(153,0),*reversed(edge),(20,49)]) & thrower
    rgb=pixels[...,:3].astype(float)
    stone &= (rgb[...,0] - rgb[...,2] < 23)
    structure = pixels.copy()
    structure[thrower | cable | banner, 3] = 0
    structure[structure[...,3] == 0] = 0
    write(out/f"chassis{side}.png", structure)
    write(out/f"banner{side}.png",layer(pixels,banner),(360,40,486,147))
    if side:
        return
    metal = (np.square((xx-63.5)/38.6)+np.square((yy-344.2)/41.8)) <= 1
    write(out/'spokes.png', layer(pixels,metal),(24,301,103,388))
    leading_disk = (np.square((xx-284.0)/38.6)+np.square((yy-346.5)/41.8)) <= 1
    write(out/'lead_spokes.png', layer(pixels,leading_disk),(244,303,323,390))
    arm = layer(pixels,thrower & ~stone)
    # The lip in front of the resting rock already exists. Reconstruct the hidden inside of
    # the spoon from the original cup, behind that lip, while it is briefly empty.
    inside = ((xx-84)/68.0)**2 + ((yy - (76.0+(xx-84)*0.13))/20.0)**2 < 1
    sample_y = np.clip((111+(yy-65)*0.18).astype(int),0,h-1)
    sample_x = np.clip((190+(xx-84)*0.25).astype(int),0,w-1)
    well = pixels[sample_y+38,sample_x].copy()
    well[...,:3] = (well[...,:3] * 0.70).astype(np.uint8)
    fill = inside & (arm[...,3] < 5)
    arm[fill] = well[fill]
    # Continue painted wood *under* the steel axle so the lifted arm remains attached.
    axis = 161 + 0.40*(xx-220)
    bridge=(xx>=225)&(xx<=269)&(np.abs(yy-axis)<22)&(arm[...,3]<100)
    wood=pixels[np.clip(yy-18,0,h-1),np.clip(xx-45,0,w-1)]
    arm[bridge]=wood[bridge]
    write(out/'lever.png',arm,(0,47,270,202))
    write(out/'loaded_stone.png',layer(pixels,stone),(20,8,152,96))
    # Opposing facet on the hidden underside uses an inverted swatch of the very same boulder.
    rock = layer(pixels,stone)[8:95,24:148].copy()
    fragment=np.zeros((121,124,4),dtype=np.uint8)
    fragment[:87]=rock
    for row in range(61,121):
        fragment[row] = rock[120-row]
        fragment[row,:,:3] = (fragment[row,:,:3] * (1.0 - (row-60)*0.0023)).astype(np.uint8)
    fragment[fragment[...,3]==0] = 0
    write(out/'boulder.png',fragment)
    facets = [
        [(30,57),(45,34),(75,17),(72,51),(56,65),(43,72)],
        [(69,17),(96,16),(125,37),(94,56),(68,54)],
        [(87,55),(117,44),(139,56),(133,76),(109,88),(83,76)],
    ]
    for index, contour in enumerate(facets):
        swatch = layer(pixels,poly((w,h),contour)&stone)
        crop = Image.fromarray(swatch).getbbox()
        write(out/f'chip_{index}.png',swatch,crop)
    # Long axis of the rope sampled from the original diagonal tether, flattened for UV mapping.
    original = Image.fromarray(pixels)
    rope = original.transform((74,12), Image.Transform.QUAD,
            (120,212,127,215,147,172,140,169), Image.Resampling.BICUBIC)
    rope.save(out/'rope.png',optimize=True)


def crossbow(pixels,out,side):
    h,w=pixels.shape[:2]
    yy,xx=np.indices((h,w))
    # Maintain a clean painted barrel when the held bolt leaves. The source silver band
    # in front of the rail is kept on top of the newly inserted bolt.
    top_string=(xx>=228)&(xx<=343)&(np.abs(yy-(392.5-xx*0.733))<4.5)
    bottom_string=(xx>=313)&(xx<=350)&(np.abs(yy-(14.5+xx*0.82))<4.5)
    body=pixels.copy()
    rgb=pixels[...,:3].astype(float)
    clear=binary_dilation(top_string|bottom_string,iterations=2)
    _,neighbors=distance_transform_edt(clear,return_indices=True)
    body[clear]=pixels[neighbors[0],neighbors[1]][clear]
    rail=np.abs(yy-(238.8-xx*0.076))<5.5
    metal_wrap=(xx>=365)&(xx<=395)&(np.abs(rgb[...,0]-rgb[...,2])<14)&(rgb[...,0]>118)
    shaft=rail & (xx>=229) & (xx<=458) & ~metal_wrap
    tip=poly((w,h),[(452,183),(518,181),(518,238),(459,235),(458,224),(454,219)])
    # Donor lies beyond the thin lacquered shaft, sampled from the actual track.
    rail_center=np.rint(238.8-xx*.076).astype(int)
    above=body[(rail_center-7).clip(0,h-1),xx].astype(float)
    below=body[(rail_center+7).clip(0,h-1),xx].astype(float)
    climb=np.clip((yy-rail_center+5.0)/10.0,0,1)[...,None]
    rail_wood=above+(below-above)*climb
    body[shaft]=rail_wood[shaft].astype(np.uint8)
    # The open span between the scarf and steel nock contains no underlying paint.
    body[clear & top_string & (xx>=292)&(xx<=320),3]=0
    body[tip,3]=0
    body[body[...,3]==0]=0
    # Lift the existing three painted fingers off the stock. The skin
    # boundary follows its original feathering, including the knuckles.
    palm_area=(xx>=254)&(xx<322)&(yy>=252)&(yy<301)
    channels=body[...,:3].astype(float)
    skin=np.clip((channels[...,1]-151)/25,0,1)*palm_area
    skin*=np.clip((channels[...,0]-channels[...,2]-40)/20,0,1)
    hand=body.copy()
    hand[...,3]=np.rint(hand[...,3]*skin).astype(np.uint8)
    hand[hand[...,3]==0]=0
    # Patch only the hand's old cover with uninterrupted paint swatches
    # from the same rail and sleeve. The wood stops at its real lower edge.
    # A few sampled pixels immediately under this line keep the cuff seam.
    rail_y=276.7-0.051*(xx-254)
    rail_x=np.rint(326+(xx-254)*0.32).astype(int).clip(325,349)
    rail_sample=np.rint(yy-0.061*(rail_x-xx)).astype(int).clip(0,h-1)
    stock=body[rail_sample,rail_x]
    cuff_x=np.rint(246+(xx-254)*0.18).astype(int).clip(246,257)
    cuff=body[yy.clip(284,307),cuff_x].copy()
    cuff_edge=np.interp(xx,[254,264,283,301,318,322],[317,317,313,307,295,291])
    cuff[...,3]=np.rint(cuff[...,3]*np.clip(cuff_edge-yy+0.5,0,1)).astype(np.uint8)
    lower_mix=np.clip((yy-rail_y+0.8)/1.6,0,1)[...,None]
    donor=stock*(1-lower_mix)+cuff*lower_mix
    erase=binary_dilation(skin>0.02,iterations=1)[...,None]
    body=np.where(erase,np.rint(donor),body).astype(np.uint8)
    write(out/f'unloaded{side}.png',body)
    if side:return
    write(out/'support_palm.png',hand,(252,251,322,302))
    original=Image.fromarray(pixels)
    clamp=poly((w,h),[(369,198),(375,196),(383,197),(389,200),(392,206),(392,224),(367,224),(367,205)])
    write(out/'rail_clamp.png',layer(pixels,clamp),(366,196,393,225))
    # Preserve the original shaped shaft and two-tone broadhead. The silver rail clamp
    # occludes a few millimetres in the source, so use an adjoining real shaft swatch there.
    bounds=poly((w,h),[(238,216),(448,201),(458,201),(464,187),(515,204),(468,233),(458,223),(457,211),(235,226)])
    arrow=layer(pixels, (shaft | tip | (rail & (xx>=367)&(xx<394))) & bounds)
    # Original rail has a clamp over the shaft. Continue the existing board-colored shaft through it.
    patch=(xx>=367)&(xx<394)&(np.abs(yy-(236.55-xx*.067))<3.7)
    arrow[patch] = pixels[np.clip(yy+3,0,h-1),np.clip(xx-44,0,w-1)][patch]
    write(out/'bolt.png',arrow,(234,185,517,235))
    cord=original.transform((136,6), Image.Transform.QUAD,
           (235,216,238,221,340,146,337,142),Image.Resampling.BICUBIC)
    cord.save(out/'cord.png',optimize=True)


if __name__ == '__main__':
    for kind,split in [('crossbowman',crossbow),('catapult',catapult)]:
        dest=ROOT/kind/'motion'
        dest.mkdir(exist_ok=True)
        for side in ('','_red'):
            image=Image.open(ROOT/kind/f'formal{side}.png').convert('RGBA')
            split(np.array(image),dest,side)
