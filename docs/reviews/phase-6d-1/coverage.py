"""Measure static body ink visibility in the saved production depth order at tick 25."""
import argparse
import json
from pathlib import Path
from statistics import median

import numpy as np
from PIL import Image


def measure(project: Path, geometry: Path):
    rows = json.loads(geometry.read_text())
    covered = np.zeros((1080, 1920), dtype=bool)
    ratios = []
    shown = 0
    total = 0
    for serial, side, kind, x, y, w, h, mirror, resource in reversed(rows):
        x0, x1 = round(x), round(x + w)
        y0, y1 = round(y), round(y + h)
        assert 0 <= x0 < x1 <= 1920 and 0 <= y0 < y1 <= 1080, (serial, side, kind)
        with Image.open(project / resource.removeprefix("res://")) as sprite:
            alpha = sprite.convert("RGBA").getchannel("A").resize((x1-x0, y1-y0), Image.Resampling.BILINEAR)
        mask = np.array(alpha) >= 128
        if mirror:
            mask = np.fliplr(mask)
        occupied = covered[y0:y1, x0:x1]
        visible = int((mask & ~occupied).sum())
        body = int(mask.sum())
        shown += visible
        total += body
        ratios.append(visible / body)
        occupied |= mask
    print(f"{len(ratios)} bodies, area-weighted visible {shown/total:.2%}, "
          f"median {median(ratios):.2%}, half-visible {sum(value >= .5 for value in ratios)}/{len(ratios)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("geometry", type=Path)
    args = parser.parse_args()
    measure(args.project, args.geometry)
