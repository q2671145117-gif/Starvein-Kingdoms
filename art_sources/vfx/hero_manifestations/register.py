"""Register painted effect exposures on one common square canvas per effect."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

SOURCE = Path(__file__).resolve().parent
DEST = SOURCE.parents[2] / "assets/art/vfx/hero_manifestations"
# Guides were marked on a 650px-wide proof. The long horizontal god-arrow needs
# more width than its preceding wind seed. The printed sheet is not a uniform grid.
ROWS = {
    "royal_and_arcane_master.png": [
        ("royal_standard", 0, 171, (0, 129, 288, 484, 650)),
        ("arrow_tempest", 171, 313, (0, 109, 257, 537, 650)),
        ("orrery", 313, 464, (0, 107, 282, 510, 650)),
        ("magnolia", 464, 643, (0, 104, 245, 495, 650)),
    ],
    "ordinary_contacts_master.png": [
        ("feather_contact", 0, 120, (0,151,313,487,650)),
        ("arcane_contact", 120, 234, (0,152,313,492,650)),
        ("thorn_contact", 236, 356, (0,155,315,492,650)),
        ("gravity_contact", 357, 488, (0,156,311,491,650)),
    ],
    "mythic_master.png": [
        ("dragon_apparition", 0, 158, (0, 149, 302, 494, 650)),
        ("jade_procession", 158, 325, (0, 137, 293, 494, 650)),
        ("star_canopy", 325, 474, (0, 154, 312, 493, 650)),
        ("dragon_burst", 474, 650, (0, 133, 296, 489, 650)),
    ],
}

def isolate(source, box):
    frame = source.crop(box)
    alpha = np.asarray(frame.getchannel("A")).copy()
    # The generator's transparent field contains a few alpha levels of uniform
    # haze. Roll out only that field before registration to avoid visible rectangles.
    coverage = np.clip((alpha.astype(float)-3)/21, 0, 1)
    alpha = np.rint(alpha*coverage*coverage*(3-2*coverage)).astype(np.uint8)
    labels, _ = ndimage.label(alpha > 5)
    for label, region in enumerate(ndimage.find_objects(labels), 1):
        y, x = region
        # Stray slivers of a neighboring subject at the edge of a hand-drawn gutter.
        touches = x.start <= 2 or y.start <= 2 or x.stop >= frame.width-2 or y.stop >= frame.height-2
        if touches and min(x.stop-x.start, y.stop-y.start) < 14:
            alpha[labels == label] = 0
    y, x = np.indices(alpha.shape)
    distance = np.minimum(np.minimum(x, frame.width-1-x), np.minimum(y, frame.height-1-y))
    edge = np.clip(distance/6, 0, 1)
    frame.putalpha(Image.fromarray(np.rint(alpha*edge*edge*(3-2*edge)).astype(np.uint8)))
    return frame.crop(frame.getchannel("A").point(lambda a: a if a > 3 else 0).getbbox())

def main():
    DEST.mkdir(exist_ok=True, parents=True)
    for name, rows in ROWS.items():
        source = Image.open(SOURCE/name).convert("RGBA")
        if name == "royal_and_arcane_master.png":
            # Upper-left mint butterfly on the flowering bough, an individual
            # accent for living/restored patients. Feather its wing attachment.
            from PIL import ImageDraw, ImageFilter
            scale = source.width / 650
            points = [(299,476),(307,472),(321,480),(328,490),(341,473),(350,473),(347,494),
                      (339,504),(329,512),(322,512),(314,504),(305,500)]
            mask = Image.new("L", source.size)
            ImageDraw.Draw(mask).polygon([(round(x*scale),round(y*scale)) for x,y in points],fill=255)
            wing = source.copy()
            wing.putalpha(Image.fromarray(np.minimum(np.asarray(source.getchannel("A")),
                np.asarray(mask.filter(ImageFilter.GaussianBlur(1.3))))))
            wing = wing.crop(mask.getbbox())
            wing.thumbnail((96,96),Image.Resampling.LANCZOS)
            wing.save(DEST/"butterfly.png")
        scale = source.width/650
        for effect, top, bottom, edges in rows:
            frames = [isolate(source, tuple(round(v*scale) for v in (left,top,right,bottom)))
                      for left,right in zip(edges,edges[1:])]
            factor = 246 / max(max(frame.size) for frame in frames)
            strip = Image.new("RGBA", (1024,256))
            for i,frame in enumerate(frames):
                size = tuple(round(s*factor) for s in frame.size)
                frame = frame.resize(size, Image.Resampling.LANCZOS)
                strip.paste(frame,(i*256+(256-size[0])//2,(256-size[1])//2))
            strip.save(DEST/(effect+".png"), optimize=True)

if __name__ == "__main__":
    main()
