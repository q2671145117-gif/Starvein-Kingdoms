"""Register the full-body field archer and hero archer paintings on a common sole line.

The eye landmarks are read from each drawing, including the offset in each source
cell. All poses of a given scale are resized uniformly; bow proportions are kept.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from separate_guard_swords import recolor_hidden

ROOT = Path(__file__).resolve().parents[2]
CELL = (236, 216)
GROUND = 202
CONFIG = {
    "archer": {
        "near_support": ([309, 286, 284, 278], .288),
        "far_support": ([308] * 4, .288),
        "rest_and_reaction": ([242, 242, 242, 241, 242, 242, 242, 242], .455),
        "eye_at_rest": 118,
    },
    "sharpshooter": {
        "near_support": ([299, 299, 298, 299], .313),
        "far_support": ([300, 300, 298, 299], .313),
        "rest_and_reaction": ([238, 238, 238, 239, 238, 239, 239, 239], .455),
        "eye_at_rest": 127,
    },
}


def extract(sheet, rows, eyes, scale, eye_at_rest):
    rgba = np.asarray(sheet.convert("RGBA"))
    objects, _ = ndimage.label(rgba[:, :, 3] > 100)
    areas = np.bincount(objects.ravel())
    slices = ndimage.find_objects(objects)
    actors = [(index, box) for index, box in enumerate(slices, 1) if areas[index] > 12000]
    # Sort into the actual source rows; knees and lowered heads differ in height.
    actors.sort(key=lambda entry: (round(entry[1][0].start / (sheet.height / rows)),
                                   entry[1][1].start))
    if len(actors) != 4 * rows:
        raise ValueError(f"Expected {4 * rows} isolated figures, found {len(actors)}")
    cells = []
    for i, (label, (y, x)) in enumerate(actors):
        left, top = max(0, x.start - 5), max(0, y.start - 5)
        right, bottom = min(sheet.width, x.stop + 5), min(sheet.height, y.stop + 5)
        window = np.s_[top:bottom, left:right]
        part = rgba[window].copy()
        connected = ndimage.binary_dilation(objects[window] == label, iterations=4)
        part[~connected] = 0
        image = Image.fromarray(part)
        image = image.resize((round(image.width * scale), round(image.height * scale)),
                             Image.Resampling.LANCZOS)
        eye_x = eyes[i] + (i % 4) * sheet.width // 4
        origin = (eye_at_rest - round((eye_x - left) * scale),
                  GROUND - round((y.stop - top) * scale))
        if min(origin) < 0 or origin[0] + image.width > CELL[0] or origin[1] + image.height > CELL[1]:
            raise ValueError(f"Drawing touches registered canvas at frame {i}: {origin}")
        cell = Image.new("RGBA", CELL)
        cell.alpha_composite(image, origin)
        cells.append(cell)
    return cells


def output(unit, action, drawings, originals):
    out = ROOT / "assets/art/units" / unit / "field_poses"
    out.mkdir(exist_ok=True)
    cols = min(4, len(drawings))
    for red in (False, True):
        atlas = Image.new("RGBA", (cols * CELL[0], (1 + (len(drawings) - 1) // cols) * CELL[1]))
        for i, frame in enumerate(drawings):
            if red:
                frame = Image.fromarray(recolor_hidden(np.asarray(frame), *originals))
            atlas.paste(frame, (i % cols * CELL[0], i // cols * CELL[1]))
        atlas.save(out / (action + ("_red" if red else "") + ".png"), optimize=True)


def main():
    for unit, config in CONFIG.items():
        folder = ROOT / "art_sources" / unit / "field_poses"
        base = ROOT / "assets/art/units" / unit
        originals = [np.asarray(Image.open(base / name).convert("RGBA"))
                     for name in ("formal.png", "formal_red.png")]
        near, far, rest = [
            extract(Image.open(folder / (name + ".webp")), rows, *config[name], config["eye_at_rest"])
            for name, rows in (("near_support", 1), ("far_support", 1), ("rest_and_reaction", 2))]
        output(unit, "walk", near + far, originals)
        output(unit, "idle", rest[:4], originals)
        output(unit, "hit", [rest[4], rest[5]], originals)
        output(unit, "die", [rest[4], rest[6], rest[7]], originals)


if __name__ == "__main__":
    main()
