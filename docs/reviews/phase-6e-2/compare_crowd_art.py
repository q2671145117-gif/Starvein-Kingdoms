"""Measure visible coverage and colour of paired transparent Godot captures."""
import argparse
import csv
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_erosion, distance_transform_edt

UNITS = ("magic_swordsman", "golem", "frost_mage", "griffin", "priest",
         "fire_spirit", "archmage", "elf_queen")
ACTIONS = ("walkfly", "windup", "contact", "die")
DETAIL_FIELDS = ("height", "actor", "action", "pass", "covered_pixels", "iou",
                 "mean_rgb_error", "boundary_p95_px", "boundary_p99_px",
                 "boundary_max_px", "ink_max_px")
SUMMARY_FIELDS = ("height", "actor", "minimum_iou", "mean_rgb_error", "boundary_p95_px",
                  "boundary_p99_px", "ink_max_px", "boundary_max_px")


def coverage_and_error(first, second):
    colours = [im[:, :, :3] * (im[:, :, 3:4] / 255.0) for im in (first, second)]
    error = np.abs(colours[0] - colours[1]).mean(axis=2)
    masks = [im[:, :, 3] >= 24 for im in (first, second)]
    for mask in masks:
        if mask.sum() < 100 or mask[[0, -1]].any() or mask[:, [0, -1]].any():
            raise ValueError("Missing artwork or invalid cell bounds.")
    union = masks[0] | masks[1]
    iou = (masks[0] & masks[1]).sum() / union.sum()
    edges = [mask ^ binary_erosion(mask) for mask in masks]

    def symmetric_distance(a, b):
        return np.r_[distance_transform_edt(~b)[a], distance_transform_edt(~a)[b]]

    return union.sum(), iou, error[union], symmetric_distance(*edges), symmetric_distance(*masks)


def measure(directory, units=UNITS):
    rows, summary = [], []
    for height in (1080, 720):
        groups = {actor: ([], [], []) for actor in units}
        cell_width, cell_height = height * 16 // 9 // len(units), height // 4
        for pass_id in range(2):
            sheets = [np.asarray(Image.open(directory / f"{height}-{crowd}-{pass_id}.png")
                                 .convert("RGBA")).astype(float) for crowd in (0, 1)]
            if any(sheet.shape[:2] != (height, height * 16 // 9) for sheet in sheets):
                raise ValueError("Unexpected native viewport size.")
            for col, actor in enumerate(units):
                for row, action in enumerate(ACTIONS):
                    frames = [sheet[row * cell_height:(row + 1) * cell_height,
                                    col * cell_width:(col + 1) * cell_width] for sheet in sheets]
                    pixels, iou, colour, boundary, ink = coverage_and_error(*frames)
                    groups[actor][0].append(colour)
                    groups[actor][1].append(boundary)
                    groups[actor][2].append(ink)
                    p95, p99 = np.percentile(boundary, [95, 99])
                    rows.append((height, actor, action, pass_id, pixels, iou, colour.mean(),
                                 p95, p99, boundary.max(), ink.max()))
        for actor, samples in groups.items():
            colour, boundary, ink = [np.concatenate(parts) for parts in samples]
            min_iou = min(r[5] for r in rows if r[:2] == (height, actor))
            p95, p99 = np.percentile(boundary, [95, 99])
            summary.append((height, actor, round(min_iou, 5), round(colour.mean(), 4),
                            p95, p99, ink.max(), boundary.max()))
    for name, fields, data in (("crowd-art-poses.tsv", DETAIL_FIELDS, rows),
                               ("crowd-art-summary.tsv", SUMMARY_FIELDS, summary)):
        with (directory / name).open("w", newline="") as stream:
            writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
            writer.writerow(fields)
            writer.writerows(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="output of crowd_art_samples.gd")
    parser.add_argument("--units", help="comma-separated units in the same order as the native capture")
    args = parser.parse_args()
    measure(args.directory, tuple(args.units.split(",")) if args.units else UNITS)
