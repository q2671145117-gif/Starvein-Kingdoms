"""Extract Wuji's painted ornaments from the project-owned illustration.

Requires Pillow, NumPy and SciPy. Use --output DIR to reproduce into a separate
directory. Selection mattes only
isolate original pixels. The golden charge overlay also remaps their palette.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, map_coordinates

REPO = Path(__file__).resolve().parents[2]
STANDING = REPO / "assets/art/units/wuji_sword_immortal/formal.png"
SOURCE = REPO / "art_sources/wuji_sword_immortal/phase6b_original.png"
REFERENCE_SIZE = (600, 750)

# Freehand matte in a 4x close-up of the right blade; includes its tassel and lotus hilt.
BLADE_MATTE = [
    (708, 100), (604, 74), (328, 88), (324, 71), (308, 55),
    (285, 52), (266, 57), (254, 69), (250, 87), (260, 95),
    (249, 109), (239, 115), (176, 118), (159, 113), (142, 115),
    (132, 126), (130, 143), (135, 155), (141, 159), (134, 182),
    (106, 219), (70, 251), (111, 277), (135, 254), (146, 227),
    (152, 193), (152, 164), (161, 164), (175, 158), (181, 154),
    (237, 151), (246, 148), (254, 158), (261, 159), (263, 178),
    (277, 188), (300, 194), (319, 186), (330, 175), (334, 156),
    (327, 149), (599, 140),
]

# Freehand matte in 600 x 750 coordinates around the crest at twelve o'clock.
CREST_MATTE = [
    (300, 30), (310, 53), (305, 62), (308, 65), (321, 70),
    (321, 77), (310, 81), (308, 86), (313, 92), (309, 98),
    (306, 128), (301, 153), (296, 133), (294, 100), (288, 95),
    (294, 85), (290, 78), (279, 77), (279, 70), (291, 66),
    (295, 62), (293, 53),
]


def matte_cut(image, matte):
    rgba = np.asarray(image).copy()
    alpha = rgba[:, :, 3].astype("float32") * matte / 255
    rgba[:, :, 3] = alpha.round().astype("uint8")
    return Image.fromarray(rgba)


def trace_cut(image, points):
    scale_x = image.width * 2 / REFERENCE_SIZE[0]
    scale_y = image.height * 2 / REFERENCE_SIZE[1]
    matte = Image.new("L", (image.width * 2, image.height * 2))
    contour = [(round(x * scale_x), round(y * scale_y)) for x, y in points]
    ImageDraw.Draw(matte).polygon(contour, fill=255)
    return matte_cut(image, np.asarray(matte.resize(image.size, Image.Resampling.LANCZOS)))


def save_crop(image, destination, padding, max_size):
    left, top, right, bottom = image.getchannel("A").point(lambda a: 255 if a >= 5 else 0).getbbox()
    image = image.crop((left - padding, top - padding, right + padding, bottom + padding))
    image.thumbnail(max_size, Image.Resampling.LANCZOS)
    image.save(destination)


def save_pixels(normalized, destination):
    pixels = np.uint8(np.clip(normalized, 0, 1) * 255 + 0.5)
    Image.fromarray(pixels).save(destination)


def extract_foot_seal(image, output):
    # The high-res alpha separates the sole, the two cloud halves and the lowest
    # rune. Assign soft edge pixels to their nearest opaque component so none
    # of the original foot or costume finds its way into the world effect.
    rgba = np.asarray(image)
    alpha = rgba[1150:, :, 3]
    labels, count = label(alpha > 70)
    nearest = distance_transform_edt(labels == 0, return_distances=False, return_indices=True)
    families = labels[tuple(nearest)]
    areas = np.bincount(labels.ravel())
    ranked = sorted(range(1, count + 1), key=lambda index: areas[index], reverse=True)
    left, right, _boot, bottom = ranked[:4]
    stamps = [
        ([left, right, bottom], "cloud_seal.png", (560, 210)),
        ([left], "cloud_scroll.png", (290, 180)),
        ([right], "cloud_ribbon.png", (290, 180)),
    ]
    for selected, name, dimensions in stamps:
        matte = np.zeros(rgba.shape[:2], dtype=np.uint8)
        matte[1150:] = 255 * np.isin(families, selected)
        save_crop(matte_cut(image, matte), output / name, 3, dimensions)


def extract_engraving(image, output):
    # Copy a clear sector of the artist's original circular engraving. Reflect
    # adjoining samples so the irregular curves of both edges meet continuously.
    size = 384
    y, x = np.mgrid[:size, :size]
    centre = (size - 1) / 2
    theta = np.arctan2(y - centre, x - centre)
    radius = np.hypot(y - centre, x - centre)
    span = np.pi / 6
    sector = np.mod(theta + np.pi / 2, 2 * span) / span
    reflected = np.where(sector <= 1, sector, 2 - sector)
    source_angle = np.deg2rad(-83 + 28 * reflected)
    source_radius = radius / (size / 2 - 6) * 209
    source_x = (300 + source_radius * np.cos(source_angle)) * image.width / 600 - 0.5
    source_y = (282 + source_radius * np.sin(source_angle)) * image.height / 750 - 0.5
    rgba = np.asarray(image, dtype=float) / 255
    coordinates = [source_y, source_x]
    sampled = np.stack([
        map_coordinates(rgba[:, :, channel], coordinates, order=1, mode="nearest")
        for channel in range(4)
    ], axis=-1)
    sampled[:, :, 3] *= np.clip((source_radius - 150) / 4, 0, 1) * np.clip((213 - source_radius) / 3, 0, 1)
    save_pixels(sampled, output / "seal_engraving.png")


def charge_inlays(image, output):
    # Hilt/tip pairs are in the gameplay painting's unmirrored 418 x 520 space.
    pairs = [
        ((94, 124), (37, 84)), ((323, 124), (381, 84)),
        ((78, 195), (5, 194)), ((340, 200), (412, 196)),
        ((73, 260), (17, 287)), ((332, 260), (397, 291)),
    ]
    source = np.asarray(image, dtype=float) / 255
    y, x = np.mgrid[:image.height, :image.width]
    combined = np.zeros_like(source)
    light = np.clip((source[:, :, :3] @ [0.299, 0.587, 0.114] - 0.36) / 0.63, 0, 1)
    gold = np.stack([0.42 + 0.58 * light, 0.27 + 0.66 * light, 0.11 + 0.45 * light**1.6], axis=2)
    rim_color = np.array([0.54, 0.84, 0.78])
    for (hx, hy), (tx, ty) in pairs:
        axis = np.array([tx - hx, ty - hy], dtype=float)
        length = np.linalg.norm(axis)
        dx, dy = axis / length
        along = (x - hx) * dx + (y - hy) * dy
        across = abs((y - hy) * dx - (x - hx) * dy)
        width = np.interp(
            along, [-10, -6, -1, 5, 9, 13, length * 0.80, length],
            [0, 6.5, 9, 8, 4.8, 4.6, 4.9, 0.5],
        )
        selection = np.clip(width + 0.6 - across, 0, 1)
        selection *= np.clip(along + 10, 0, 1) * np.clip(length + 1 - along, 0, 1)
        core = selection * source[:, :, 3]
        rim = gaussian_filter(core, 1.65) * 0.70
        alpha = core + rim * (1 - core)
        rgb = (gold * core[:, :, None] + rim_color * rim[:, :, None] * (1 - core[:, :, None]))
        rgb /= np.maximum(alpha[:, :, None], 1e-6)
        stronger = alpha > combined[:, :, 3]
        combined[stronger, :3] = rgb[stronger]
        combined[stronger, 3] = alpha[stronger]
    save_pixels(combined, output / "intent_inlays.png")


def main():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--output", type=Path, default=STANDING.parent / "pilot")
    output = arguments.parse_args().output
    output.mkdir(parents=True, exist_ok=True)
    source = Image.open(SOURCE).convert("RGBA")
    standing = Image.open(STANDING).convert("RGBA")
    sword = [(420 + x / 4, 256 + y / 4) for x, y in BLADE_MATTE]
    save_crop(trace_cut(source, sword), output / "jade_sword.png", 5, (310, 150))
    save_crop(trace_cut(source, CREST_MATTE), output / "jade_rune.png", 2, (85, 240))
    extract_foot_seal(source, output)
    extract_engraving(source, output)
    charge_inlays(standing, output)


if __name__ == "__main__":
    main()
