"""Separate the shipped mage's painted staff + hand for rigid joint animation.

Run with Python 3, Pillow and NumPy from anywhere. No drawing or generative
model is used here. The tiny sleeve/hem areas hidden by the old staff position
take their texture from the adjacent painted cloth on the same scanline.
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "assets/art/units/mage/pilot"
rgba = np.array(Image.open(DEST.parent / "formal.png").convert("RGBA"))
h, w, _ = rgba.shape
if (w, h) != (429, 520):
    raise ValueError("The authored separation contours require the 429×520 moonstaff painting.")


def contour(points):
    return np.interp(np.arange(h), *zip(*points))


left = contour([(0,260),(119,245),(128,278),(136,280),(153,280),(177,275),
                (273,276),(280,278),(285,279),(290,276),(295,274),
                (300,272),(305,272),(307,279),(315,277),(325,274),
                (340,270),(356,265),(381,257),(389,254),(394,251),
                (396,249),(401,249),(404,250),(407,251),(416,248),
                (425,245),(430,243),(436,238),(444,236),(458,232),
                (477,230),(485,257),(520,257)])
right = contour([(0,435),(306,435),(310,293),(316,290),(328,287),(340,283),
                 (352,279),(359,276),(380,271),(393,268),(410,270),
                 (447,264),(481,275),(486,259),(520,259)])
xs = np.arange(w)[None, :]
in_staff = (xs >= left[:, None]) & (xs <= right[:, None])
# Below the elbow the pendant crosses only empty alpha, except for a
# short overlap with the hem. Collect its antialiased outline completely.
in_staff[360:382] = xs >= contour([(360,258),(373,256),(381,255)])[360:382,None]
in_staff[431:481] = xs >= 232
r, g, b = (rgba[:,:,i].astype(float) for i in range(3))
shaft_edge = (xs >= left[:,None] - 4) & (xs <= right[:,None]+4) & (r > b + 10)
in_staff[382:431] |= shaft_edge[382:431]
staff = rgba.copy()
staff[~in_staff, 3] = 0
body = rgba.copy()
body[in_staff, 3] = 0

# Outer contour of the rolled cuff and a small area of blue cloak concealed by
# the shaft. The upper bound on x prevents extending cloth into empty space.
cuff = contour([(278,264),(282,272),(285,280),(292,288),(298,291),
                (307,293),(316,295),(326,296),(336,295),(346,291),
                (351,288),(356,281),(359,269)])
hem = contour([(382,254),(390,257),(400,260),(407,259),(415,256),
               (423,248),(429,241),(431,232)])
for y in list(range(282, 360)) + list(range(382, 431)):
    lower = y >= 382
    edge = hem[y] if lower else cuff[y]
    for x in np.flatnonzero(in_staff[y] & (xs[0] <= edge)):
        if lower:
            l = int(left[y]) - 3
            if rgba[y, l, 3] < 150:
                continue
            a = rgba[y, l].astype(float)
        else:
            # The crescent's cuff opening hides behind the fist. Sample its
            # two actual lining tones below the grip, then follow the folded lip.
            band = np.interp(y, [282,296,323,345,359], [273,270,264,263,264])
            u = np.clip((x-band)/max(1,edge-band), 0, 1)
            lip = np.clip((u-0.65)/0.25, 0, 1)
            a = rgba[329,266].astype(float) * (1-lip) + rgba[329,292].astype(float) * lip
        a[3] = 255 * np.clip(edge - x + 0.5, 0, 1)
        body[y, x] = a.astype(np.uint8)

DEST.mkdir(parents=True, exist_ok=True)
for image, name in [(body,"garment"), (staff,"moonstaff")]:
    image[image[:,:,3] == 0] = 0
    Image.fromarray(image).save(DEST / (name + ".png"), optimize=True)
