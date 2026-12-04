"""Rebuild both shield-knight walk atlases from the original paintings."""
import argparse
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


SOURCE = Path(__file__).resolve().parent


def near_cells():
    pixels = np.array(Image.open(SOURCE / "shield-near-draft.png").convert("RGBA"))
    labels, _ = ndimage.label(pixels[..., 3] > 16)
    area = np.bincount(labels.ravel())
    rectangles = ndimage.find_objects(labels)
    drawings = [rect for i, rect in enumerate(rectangles, 1) if area[i] > 15000]
    rows = sorted(drawings, key=lambda rect: (rect[0].start + rect[0].stop) / 2)
    assert len(rows) == 12
    cells = {}
    for row in range(3):
        for col, (y, x) in enumerate(sorted(rows[row * 4:row * 4 + 4], key=lambda rect: rect[1].start)):
            cell = pixels[max(0, y.start - 5):y.stop + 5, max(0, x.start - 5):x.stop + 5].copy()
            opacity = cell[..., 3]
            distance = ndimage.distance_transform_edt(opacity < 16)
            opacity[(opacity < 16) & (distance > 2.2)] = 0
            cells[f"near-{row * 4 + col:02}"] = Image.fromarray(cell)
    return cells


def far_cells(registrar):
    image = Image.open(SOURCE / "shield-far-draft.png")
    width, height = image.width // 2, image.height // 2
    cells = {}
    for index in range(4):
        left, top = index % 2 * width, index // 2 * height
        painted = registrar.matte(image.crop((left, top, left + width, top + height)))
        x0, y0, x1, y1 = painted.getchannel("A").point(lambda value: 255 if value > 16 else 0).getbbox()
        cells[f"far-{index:02}"] = painted.crop((max(0, x0 - 4), max(0, y0 - 4),
                                               min(width, x1 + 4), min(height, y1 + 4)))
    return cells


def passing_cell():
    pixels = np.array(Image.open(SOURCE / "shield-passing-draft.png").convert("RGBA"))
    opacity = pixels[..., 3]
    labels, _ = ndimage.label(opacity > 16)
    area = np.bincount(labels.ravel())
    area[0] = 0
    opacity[ndimage.distance_transform_edt(labels != area.argmax()) > 2.4] = 0
    return Image.fromarray(pixels)


def build(project, output):
    previous_register = project / "art_sources/knight/painted_walk/register.py"
    spec = importlib.util.spec_from_file_location("register", previous_register)
    registrar = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(registrar)
    art = project / "assets/art/units/knight"
    official = [np.asarray(Image.open(art / name).convert("RGBA")) for name in ("formal.png", "formal_red.png")]
    frames = near_cells() | far_cells(registrar) | {"passing-00": passing_cell()}
    for name in ("old-02", "old-03"):
        frames[name] = Image.open(SOURCE / f"{name}.png").convert("RGBA")
    layout = json.loads((SOURCE / "registration.json").read_text())
    size = tuple(layout["cell"])
    canvas_size = (size[0] * len(layout["poses"]), size[1])
    blue, red = Image.new("RGBA", canvas_size), Image.new("RGBA", canvas_size)
    for pose in layout["poses"]:
        cropped = frames[pose["source"]]
        if pose["scale"] != 1:
            adjusted = tuple(round(side * pose["scale"]) for side in cropped.size)
            cropped = cropped.resize(adjusted, Image.Resampling.LANCZOS)
        part = Image.new("RGBA", size)
        part.alpha_composite(cropped, tuple(pose["offset"]))
        placement = (pose["index"] * size[0], 0)
        blue.paste(part, placement)
        red.paste(Image.fromarray(registrar.recolor_hidden(np.asarray(part), *official)), placement)
    output.mkdir(parents=True, exist_ok=True)
    blue.save(output / "painted_walk.png", optimize=True)
    red.save(output / "painted_walk_red.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="Godot project directory")
    parser.add_argument("output", type=Path, help="Output directory for the atlas pair")
    args = parser.parse_args()
    build(args.project, args.output)
