"""Register eight selected shield knight paintings without changing their anatomy."""

import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image
from scipy import ndimage


SOURCE = Path(__file__).resolve().parent
GAME = SOURCE.parents[2]
OUTPUT = GAME / "assets/art/units/knight/walk"
sys.path.insert(0, str(GAME / "tools/art"))
from separate_guard_swords import recolor_hidden

CELL = (252, 258)
ANCHOR = (116, 238)
# source cell, its original size/grid, index, belt x in the whole source, one
# isotropic scale per source family, and the supporting leg in the painting.
DRAWINGS = (
    ("near_steps.webp", (4, 2), 0, 230, 0.55, "near heel / far toe"),
    ("near_steps.webp", (4, 2), 1, 613, 0.55, "near flat"),
    ("near_steps.webp", (4, 2), 2, 997, 0.55, "near flat / far passing"),
    ("far_transfer.webp", (1, 1), 0, 290, 0.4059, "near toe / far foot reaching"),
    ("far_steps.webp", (2, 2), 0, 443, 0.48, "far heel / near toe"),
    ("far_steps.webp", (2, 2), 1, 1144, 0.48, "far flat"),
    ("near_transfer.webp", (1, 1), 0, 290, 0.39481, "far support / near knee passing"),
    ("near_reach.webp", (1, 1), 0, 293, 0.3972, "far toe / near foot reaching"),
)


def matte(image):
    rgb = np.asarray(image.convert("RGB"), dtype=np.int16)
    red, green, blue = rgb.transpose(2, 0, 1)
    excess = np.minimum(red, blue) - green
    solid = excess <= 50
    distance, nearest = ndimage.distance_transform_edt(~solid, return_indices=True)
    coverage = np.clip((180 - excess) / 130, 0, 1) * (distance < 2.8)
    # Undo pink matte spill only on the original antialias fringe, keeping
    # every painted interior pixel. Tiny cast shadows on the matte disappear.
    paint = rgb.copy()
    fringe = (coverage > 0) & ~solid
    paint[fringe] = rgb[nearest[0][fringe], nearest[1][fringe]]
    return Image.fromarray(np.dstack((paint, np.rint(255 * coverage))).astype(np.uint8))


def register(name, grid, index, belt_x, scale):
    sheet = Image.open(SOURCE / name)
    width, height = sheet.width // grid[0], sheet.height // grid[1]
    x = index % grid[0] * width
    y = index // grid[0] * height
    cell = sheet.crop((x, y, x + width, y + height))
    if name in {"far_transfer.webp", "near_transfer.webp", "near_reach.webp"}:
        art = cell.convert("RGBA")
    else:
        art = matte(cell)
    bounds = art.getchannel("A").point(lambda p: 255 if p >= 150 else 0).getbbox()
    if not bounds:
        raise ValueError(f"Empty drawing {name}:{index}")
    floor = bounds[3] - 1
    art = art.resize((round(width * scale), round(height * scale)), Image.Resampling.LANCZOS)
    offset = (round(ANCHOR[0] + 17 - (belt_x - x) * scale), ANCHOR[1] - round(floor * scale))
    cell = Image.new("RGBA", CELL)
    cell.alpha_composite(art, offset)
    extent = cell.getchannel("A").getbbox()
    if not extent or min(extent[0], extent[1], CELL[0] - extent[2], CELL[1] - extent[3]) < 4:
        raise ValueError(f"Drawing {name}:{index} crosses its safe canvas")
    return np.asarray(cell), floor, offset


def main():
    blue = np.asarray(Image.open(OUTPUT.parent / "formal.png").convert("RGBA"))
    red = np.asarray(Image.open(OUTPUT.parent / "formal_red.png").convert("RGBA"))
    strips = [[], []]
    entries = []
    for name, grid, index, belt_x, scale, stance in DRAWINGS:
        art, floor, offset = register(name, grid, index, belt_x, scale)
        strips[0].append(art)
        strips[1].append(recolor_hidden(art, blue, red))
        entries.append({"source": name, "cell": index, "belt_x": belt_x, "floor_y": floor,
                        "scale": scale, "registered_offset": offset, "stance": stance})
    for suffix, cells in zip(("", "_red"), strips):
        Image.fromarray(np.hstack(cells)).save(OUTPUT / f"painted_walk{suffix}.png", optimize=True)
    (SOURCE / "registration.json").write_text(json.dumps({"cell": CELL, "anchor": ANCHOR, "poses": entries}, indent=2) + "\n")


if __name__ == "__main__":
    main()
