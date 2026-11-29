"""Measure the native RGBA layers exported by pose_boards.gd, without repainting pixels.

Usage: python team_registration.py /path/to/SV_IDENTITY_RAW /path/to/team-registration.tsv
Requires numpy and Pillow. Flip the red render around the original sample centre.
"""
import csv
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def compare(blue_file, red_file):
    blue = np.asarray(Image.open(blue_file).convert("RGBA"), dtype=np.int16)
    red = np.asarray(Image.open(red_file).convert("RGBA"), dtype=np.int16)[:, ::-1]
    if blue.shape != red.shape:
        raise ValueError(f"Different viewport sizes in {blue_file} and {red_file}")
    # Alpha-weighted edge sampling varies at mirrored texel boundaries. Use
    # opaque interiors for measuring colours and a lower cut for the silhouette.
    blue_body = blue[:, :, 3] > 76
    red_body = red[:, :, 3] > 76
    silhouette = np.count_nonzero(blue_body & red_body) / np.count_nonzero(blue_body | red_body)
    common = (blue[:, :, 3] > 230) & (red[:, :, 3] > 230)
    b, r = blue[common, :3], red[common, :3]
    delta = np.max(np.abs(b - r), axis=1)
    # Meaningful blue-to-red team marks. Magenta, outlines and neutral metal
    # highlights are excluded. The rest of the colours stay comparable.
    changed = delta > 24
    marks = changed & (b[:, 2] - b[:, 0] > 18) & (r[:, 0] - r[:, 2] > 18)
    return [round(silhouette, 5), len(b), int(np.count_nonzero(marks)),
            round(100 * np.count_nonzero(changed) / len(b), 3), float(np.median(delta))]


def main():
    source, target = map(Path, sys.argv[1:])
    ids = sorted(p.name.removesuffix("-blue-still.png") for p in source.glob("*-blue-still.png"))
    if len(ids) != 8:
        raise ValueError(f"Expected eight paired original renders, found {ids}")
    failures = []
    with target.open("w", newline="") as f:
        out = csv.writer(f, delimiter="\t", lineterminator="\n")
        out.writerow(["unit", "state", "mirrored_silhouette_iou", "paired_opaque_pixels",
                      "blue_to_red_pixels", "pct_pixels_over_24_RGB", "median_max_RGB_delta"])
        for unit_id in ids:
            for state in ("still", "contact"):
                metrics = compare(source / f"{unit_id}-blue-{state}.png", source / f"{unit_id}-red-{state}.png")
                out.writerow([unit_id, state, *metrics])
                # A common pose must mirror with its silhouette intact. At least
                # one team-colour mark must survive and most material pixels must
                # keep their colour. Allow a two-level GPU sampling difference.
                if metrics[0] < 0.98 or metrics[2] == 0 or metrics[4] > 2:
                    failures.append((unit_id, state, metrics))
    if failures:
        raise ValueError(f"Check native team alignment or colour: {failures}")


if __name__ == "__main__":
    main()
