"""Register the actual formal near/far wings and body, with covered shoulder bleed.

Only the hidden 8-pixel underlap is extended, from the closest visible wing
pigment. The full sheets and their team-specific textile colours remain intact.
Run from the repository root with Pillow, NumPy and SciPy installed.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

OUT = Path("assets/art/animation/magic_wings")
# Polygons follow the visible occluding edge of the cheek, collar and body,
# not the feather tips. The outside of each island always uses original alpha.
WINGS = {
    "griffin": [
        [(333,0),(521,0),(521,247),(366,247),(359,231),(350,225),(343,214),
         (346,205),(360,206),(366,194),(382,195),(390,183),(389,168),(382,157),
         (374,153),(369,147),(367,134),(358,117),(343,103),(330,96)],
        [(0,0),(222,0),(219,117),(211,126),(211,138),(214,150),(220,162),
         (231,168),(239,178),(235,185),(247,192),(232,196),(237,200),(232,206),
         (236,211),(230,219),(224,223),(218,232),(211,240),(197,248),
         (179,250),(168,254),(153,256),(137,259),(118,252),(107,239),
         (78,231),(0,230)]],
    "fire_spirit": [
        [(428,251),(449,248),(465,244),(492,247),(520,265),(520,355),(448,351),
         (444,332),(439,325),(434,319),(425,314),(416,312),(408,313),
         (401,316),(397,311),(392,305),(401,302),(405,297),(405,290),
         (402,283),(401,279),(409,274),(419,264)],
        [(0,149),(170,149),(203,156),(224,165),(233,176),(233,186),(229,196),(233,210),
         (241,234),(253,249),(267,259),(282,267),(287,272),(278,281),
         (276,292),(262,297),(241,304),(226,306),(213,313),(194,321),
         (184,334),(155,337),(0,287)]],
}


def isolate(unit, team):
    image = Image.open(Path("assets/art/units") / unit / team).convert("RGBA")
    w, h = image.size
    src = np.asarray(image)
    remaining = np.ones((h, w), dtype=bool)
    layers = []
    for outline in WINGS[unit]:
        mask = Image.new("1", image.size)
        ImageDraw.Draw(mask).polygon(outline, fill=1)
        region = np.asarray(mask) & remaining
        y, x = np.ogrid[:h, :w]
        r, g, b = (src[:,:,i].astype(int) for i in range(3))
        if unit == "griffin":
            # The white cheek tufts overlap both ochre wings.
            region &= ~((x > 211) & (x < 382) & (y > 100) & (y < 239) & (r-g < 24) & (r>195))
            region &= ~((x > 335) & (x < 391) & (y > 150) & (y < 208) & (r > 206) & (b < 139))
            region &= ~((y > 210) & (x > 137) & (x < 386) & ((b>r) | ((r>130) & (g<.63*r))))
        else:
            region &= ~(b > r)  # scarf across the membrane
        part = np.array(src)
        part[~region] = 0
        ink = region & (src[:, :, 3] > 100)
        distance, nearest = distance_transform_edt(~ink, return_indices=True)
        # Only behind original opaque body; never extrude along the transparent
        # sky-facing silhouette, which would change the tips' cutout.
        bleed = (~region) & (src[:, :, 3] > 200) & (distance < 8)
        part[bleed] = src[nearest[0][bleed], nearest[1][bleed]]
        remaining &= ~region
        layers.append(Image.fromarray(part))
    body = np.array(src)
    body[~remaining] = 0
    layers.append(Image.fromarray(body))
    atlas = Image.new("RGBA", (3*w, h))
    for i, layer in enumerate(layers):
        atlas.paste(layer, (w*i, 0))
    ending = "_red" if team == "formal_red.png" else ""
    atlas.save(OUT / f"{unit}{ending}.png", optimize=True)


def prepare_effects():
    master = Image.open("art_sources/vfx/magic_wings/wing_contact_master.png")
    destination = Path("assets/art/effects/magic_wings")
    destination.mkdir(parents=True, exist_ok=True)
    # Crop the source's painted tail flame for the status silhouette. Its
    # narrow attachment is feathered out instead of showing severed tail skin.
    whole = Image.open("assets/art/units/fire_spirit/formal.png").convert("RGBA")
    flame = whole.crop((4,362,113,445))
    matte = Image.new("L", flame.size, 0)
    contour = [(0,0),(109,0),(109,52),(99,52),(92,49),(84,45),(79,42),
               (78,45),(80,50),(86,58),(95,66),(106,71),(109,83),(0,83)]
    ImageDraw.Draw(matte).polygon(contour,fill=255)
    rgba = np.array(flame)
    local_x = np.arange(flame.width)[None, :]
    root_fade = np.clip((107-local_x)/20, 0, 1)
    rgba[:,:,3] = np.rint(rgba[:,:,3]*(np.array(matte)/255)*root_fade)
    flame = Image.fromarray(rgba).rotate(-80,Image.Resampling.BICUBIC,expand=True)
    flame = flame.crop(flame.getchannel("A").getbbox())
    flame.save(destination/"status_flame.png",optimize=True)
    cells = [
        ("breath", (5,7,985,426), (400,188)),
        ("bloom", (992,0,1752,467), (288,181)),
        ("pinion", (45,428,872,887), (276,155)),
        ("ember", (1050,474,1594,870), (156,114)),
    ]
    for name, box, size in cells:
        rgba = master.crop(box)
        rgba.thumbnail(size, Image.Resampling.LANCZOS)
        rgba.save(destination / (name+".png"), optimize=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    isolate("griffin", "formal.png")
    isolate("griffin", "formal_red.png")
    isolate("fire_spirit", "formal.png")
    prepare_effects()
