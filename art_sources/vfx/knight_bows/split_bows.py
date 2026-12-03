"""Isolate each original painted bow and its front hand for independent rigging.

The source artwork remains intact. The split follows negative space around the
limbs and passes through the solid painted sleeve just behind the grip.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, label

ROOT = Path(__file__).resolve().parents[3]
WRISTS = {"archer": (390, 230, 275), "sharpshooter": (394, 220, 273)}
CUTS = {
    "archer": [(0, 324), (76, 324), (106, 355), (180, 365), (221, 390),
               (275, 390), (310, 367), (375, 332), (396, 327), (424, 329), (430, 520)],
    "sharpshooter": [(0, 333), (60, 338), (87, 376), (182, 377), (216, 394),
                     (273, 394), (360, 345), (380, 330), (431, 330), (443, 520)],
}


def split(root, id):
    marks = np.asarray(CUTS[id])
    wrist, cuff_top, cuff_bottom = WRISTS[id]
    for suffix in ("", "_red"):
        for prefix in ("body", "walking_body"):
            source = Image.open(root / f"{prefix}{suffix}.png").convert("RGBA")
            rgba = np.array(source)
            x = np.arange(source.width)[None, :]
            y = np.arange(source.height)[:, None]
            cut = np.interp(y[:, 0], marks[:, 0], marks[:, 1])[:, None]
            bow = x >= cut
            # Retain a slim painted overlap at the sleeve, where the two
            # independently transformed meshes meet over an opaque wrist.
            overlap = (y >= cuff_top) & (y < cuff_bottom) & (x < wrist + 5)
            torso = np.array(rgba)
            torso[bow & ~overlap] = 0
            # Clean detached remnants of the old painted string only in
            # the space between the torso and the extracted bow limb.
            yy = np.broadcast_to(y, bow.shape)
            xx = np.broadcast_to(x, bow.shape)
            debris = (xx > 320) & ((yy < 218) | ((yy > 293) & (yy < 423)))
            body_components, count = label(torso[..., 3] > 28)
            core = body_components == body_components[190, 245]
            if count and body_components[190, 245]:
                torso[debris & ~binary_dilation(core, iterations=2)] = 0
            Image.fromarray(torso).save(root / f"{prefix}_core{suffix}.png", optimize=True)
            if prefix == "body":
                rgba[~bow] = 0
                limbs, _ = label(rgba[..., 3] > 28)
                body_of_bow = limbs == limbs[244, wrist + 19]
                if limbs[244, wrist + 19]:
                    rgba[~binary_dilation(body_of_bow, iterations=2)] = 0
                Image.fromarray(rgba).save(root / f"bow_gripped{suffix}.png", optimize=True)


if __name__ == "__main__":
    for unit in WRISTS:
        split(ROOT / "assets" / "art" / "units" / unit / "animation", unit)
