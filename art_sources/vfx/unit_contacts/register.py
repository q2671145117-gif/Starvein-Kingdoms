"""Prepare the painted effect stages. Run this file with Python, NumPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt


SOURCE = Path(__file__).resolve().parent
OUTPUT = SOURCE.parents[2] / "assets/art/vfx"
CELL = (192, 144)


def finish_edges(image, gutter, fade):
    """Remove neighbouring cel bleed and preserve the source's interior soft alpha."""
    pixels = np.array(image)
    h, w = pixels.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    distance = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y))
    weight = np.clip((distance - gutter) / fade, 0, 1)
    pixels[:, :, 3] = np.rint(pixels[:, :, 3] * weight**2 * (3 - 2*weight))
    return Image.fromarray(pixels)


def row(sheet, y_bounds, output, anchors, pivot=(.44, .54)):
    """Use one scale for all four stages, preserving the drawn expansion."""
    image = Image.open(SOURCE / sheet).convert("RGBA")
    if sheet == "phoenix-mantle.png":
        # The original solar sheet has a diffuse white matte reaching the sheet
        # margins. Feather the halo by distance from the paint before packing;
        # otherwise pale rectangular edges can be seen on dark battlefield art.
        rgba = np.array(image)
        rgb = rgba[:, :, :3].astype(float)
        chroma = rgb.max(axis=2) - rgb.min(axis=2)
        core = ((chroma > 23) & (rgba[:,:,3] > 178)) | (rgba[:,:,3] >= 249)
        distance = distance_transform_edt(~core)
        halo = np.clip((19-distance)/14, 0, 1)
        rgba[:,:,3] = np.rint(rgba[:,:,3] * halo**2 * (3-2*halo))
        image = Image.fromarray(rgba)
    point = (round(CELL[0]*pivot[0]), round(CELL[1]*pivot[1]))
    scale = 1.
    material = []
    for index, anchor in enumerate(anchors):
        left, right = (round(i*image.width/4) for i in (index,index+1))
        top, bottom = y_bounds
        paint = finish_edges(image.crop((left, top, right, bottom)), 2, 17)
        x, y = anchor[0] - left, anchor[1] - top
        bbox = paint.getchannel("A").getbbox()
        scale = min(scale, (point[0]-3)/max(1, x-bbox[0]), (point[1]-3)/max(1, y-bbox[1]),
                    (CELL[0]-point[0]-3)/max(1, bbox[2]-x), (CELL[1]-point[1]-3)/max(1, bbox[3]-y))
        material.append((paint, x, y))
    atlas = Image.new("RGBA", (CELL[0]*4, CELL[1]))
    for index, (paint, x, y) in enumerate(material):
        paint = paint.resize((round(paint.width*scale), round(paint.height*scale)), Image.Resampling.LANCZOS)
        cell = Image.new("RGBA", CELL)
        cell.paste(paint, (round(point[0]-x*scale), round(point[1]-y*scale)))
        atlas.paste(cell, (index*CELL[0], 0))
    target = OUTPUT / output
    target.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(target, optimize=True)


def lightning():
    """Register both drawn electrical contact knots at (12,74) and (180,74)."""
    image = Image.open(SOURCE / "claw-storm-holy.png").convert("RGBA")
    atlas = Image.new("RGBA", (CELL[0]*4, CELL[1]))
    knots = ((49, 333), (408, 700), (772, 1073), (1142, 1438))
    for index, (left, right) in enumerate(knots):
        ratio = 168 / (right-left)
        transform = (1/ratio, 0, left-12/ratio, 0, 1/ratio, 416-74/ratio)
        cel = image.transform(CELL, Image.Transform.AFFINE, transform, Image.Resampling.BICUBIC)
        atlas.paste(finish_edges(cel, 0, 12), (CELL[0]*index, 0))
    atlas.save(OUTPUT / "celestial_contact/thunder.png", optimize=True)


s='steel-earth-ice.png'
row(s,(0,274),'knight_contact/steel.png',[(204,160),(560,157),(871,158),(1236,158)])
row(s,(276,513),'knight_contact/stone.png',[(202,420),(524,431),(832,460),(1204,436)],(.44,.71))
row(s,(516,812),'elemental_contact/ice.png',[(205,681),(548,684),(832,686),(1230,682)])
row(s,(815,1086),'elemental_contact/hexblade.png',[(221,950),(588,951),(894,971),(1213,970)])
s='flame-life-solar.png'
row(s,(0,247),'elemental_contact/dragonfire.png',[(22,156),(376,151),(740,153),(1109,153)],(.05,.54))
row(s,(254,527),'elemental_contact/orchid.png',[(169,451),(495,483),(837,492),(1164,480)],(.37,.74))
row(s,(529,791),'celestial_contact/sunfeathers.png',[(80,711),(386,710),(732,710),(1114,710)],(.12,.63))
row(s,(795,1086),'celestial_contact/starprism.png',[(179,931),(486,935),(864,934),(1164,947)])
s='claw-storm-holy.png'
row(s,(0,259),'elemental_contact/talon.png',[(160,163),(536,158),(900,156),(1269,153)])
row(s,(541,787),'celestial_contact/holyblade.png',[(159,697),(526,711),(882,710),(1260,693)])
row(s,(789,1067),'celestial_contact/holylance.png',[(291,924),(655,924),(998,924),(1306,925)],(.65,.52))
s='phoenix-mantle.png'
row(s,(0,354),'celestial_contact/phoenix_rebirth.png',[(271,183),(811,184),(1357,232),(1895,229)],(.50,.58))
row(s,(357,724),'celestial_contact/holy_mantle.png',[(271,593),(810,562),(1357,535),(1900,541)],(.5,.54))
lightning()
