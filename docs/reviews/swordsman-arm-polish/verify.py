"""Compare the two full-resolution walk sheets with the accepted Git revision.

Run with Python, NumPy, Pillow and SciPy from anywhere in the working tree.
Distances are texture pixels (not screen pixels). The shoulder and glove marks
are estimates from the painted colours; inspect the game recording as well.
"""
import io
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter


ROOT = Path(__file__).resolve().parents[3]
BASE = "ff56b98686d3f28bb37c743278e40cca6b58d63d"
ART = Path("assets/art/units/swordsman/painted_motion")
Y, X = np.ogrid[:222, :222]


def load_sheet(path, reference):
    if reference:
        data = subprocess.check_output(["git", "show", f"{BASE}:{path.as_posix()}"], cwd=ROOT)
        return Image.open(io.BytesIO(data)).convert("RGBA")
    return Image.open(ROOT / path).convert("RGBA")


def frames(sheet):
    assert sheet.size == (1792, 896)
    for index in range(32):
        x, y = (index % 8) * 224 + 1, (index // 8) * 224 + 1
        yield np.asarray(sheet.crop((x, y, x + 222, y + 222)))


def centre(mass):
    return np.array([(X * mass).sum(), (Y * mass).sum()]) / mass.sum()


def landmarks(frame):
    red, green, blue, alpha = frame.astype(np.float32).transpose(2, 0, 1)
    plate = ((X > 78) & (X < 119) & (Y > 101) & (Y < 125) & (alpha > 225)
             & (red > 150) & (red < 230) & (red-green > 5) & (red-green < 27)
             & (blue-green > 0) & (blue-green < 20))

    def glove(colour, tolerance, search):
        distance = (red-colour[0])**2 + (green-colour[1])**2 + (blue-colour[2])**2
        leather = np.exp(-distance / tolerance) * (alpha > 190)
        peak = (gaussian_filter(leather, 3.5) * search).argmax()
        y, x = np.unravel_index(peak, leather.shape)
        weight = np.exp(-((X-x)**2 + (Y-y)**2) / 128.0)
        return centre(leather * weight * search)

    free = glove((114, 79, 71), 100, (X > 54) & (X < 130) & (Y > 127) & (Y < 164))
    armed = glove((106, 74, 66), 230, (X > 150) & (X < 177) & (Y > 112) & (Y < 150))
    return centre(plate), free, armed


def print_motion(label, sheet):
    plate, free, armed = np.asarray([landmarks(frame) for frame in frames(sheet)]).transpose(1, 0, 2)
    metrics = []
    for name, points in (("near glove/near shoulder", free - plate), ("far glove in cel", armed)):
        steps = np.linalg.norm(np.roll(points, -1, axis=0) - points, axis=1)
        span = np.ptp(points, axis=0)
        metrics.append((span[0], steps.max(), steps[-1]))
        print(f"{label} {name}: X/Y span {span.round(2)}, "
              f"largest step {steps.max():.2f}, seam (31→0) {steps[-1]:.2f}")
    return metrics


def compare(side):
    path = ART / f"stride_{side}.png"
    before, after = load_sheet(path, True), load_sheet(path, False)
    old_free, _ = print_motion(f"{side} before", before)
    free, armed = print_motion(f"{side} after ", after)
    # A pass requires real counter-swing, a gentler reversal inside the clip
    # and a smooth return to the first exposure. Both gloves must still move.
    assert 6.0 < free[0] < 0.85 * old_free[0], "free hand travel"
    assert free[1] < old_free[1] / 2 and free[2] < old_free[2] / 4, "free hand jumps"
    assert 0.6 < armed[0] < free[0], "sword-hand travel"
    # Each specimen covers the same local coordinates on every cel. These are
    # protected, visible regions (including all pixels below the tunic).
    specimens = {"head": (0, 0, 222, 99), "legs and feet": (0, 170, 222, 222),
                 "scarf tail": (14, 110, 47, 141)}
    for name, (x0, y0, x1, y1) in specimens.items():
        changed = 0
        for old, new in zip(frames(before), frames(after)):
            different = old[y0:y1, x0:x1] != new[y0:y1, x0:x1]
            changed += np.any(different, axis=2).sum()
        print(f"{side} {name}: {changed} changed RGBA pixels over 32 phases")
        assert changed == 0, name
    # The baseline raised glove covers the crest on phases 28–31. Earlier
    # phases keep their original chest; once uncovered the crest should have
    # a comparable amount of gold to its unobstructed painted neighbours.
    for index, (old, new) in enumerate(zip(frames(before), frames(after))):
        if index < 28:
            assert np.array_equal(old[118:129, 122:132], new[118:129, 122:132]), "exposed chest"
        else:
            r, g, b = new[115:135, 118:139, :3].astype(int).transpose(2, 0, 1)
            gold = (r > 178) & (g > 127) & (g-b > 23) & (r-g > 16)
            assert gold.sum() >= 40, f"uncovered crest at phase {index}"
    for part in ("body", "blade"):
        asset = ART / f"{part}_{side}.png"
        old = subprocess.check_output(["git", "show", f"{BASE}:{asset.as_posix()}"], cwd=ROOT)
        assert old == (ROOT / asset).read_bytes(), asset


if __name__ == "__main__":
    for team in ("blue", "red"):
        compare(team)
