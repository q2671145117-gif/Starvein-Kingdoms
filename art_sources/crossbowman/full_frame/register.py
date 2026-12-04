"""Register the approved intact crossbow drawings against the current idle soles."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

SOURCE = Path(__file__).resolve().parent
PROJECT = SOURCE.parents[2]
sys.path.insert(0, str(PROJECT / "tools/art"))
from separate_guard_swords import recolor_hidden


# Source index and translation on the 320 x 244 idle canvas. The reload
# study in cell 4 changes which hand operates the rail and was rejected.
POSES = [(0, 14, 18), (1, 21, 18), (2, 12, 18), (3, 15, 11), (5, 20, 11)]


def main():
    directory = PROJECT / "assets/art/units/crossbowman"
    sheet = Image.open(SOURCE / "shot_study.webp").convert("RGBA")
    blue, red = [np.asarray(Image.open(directory / name).convert("RGBA"))
                 for name in ("formal.png", "formal_red.png")]
    for suffix in ("", "_red"):
        atlas = Image.new("RGBA", (960, 488))
        for index, (source, x, y) in enumerate(POSES):
            left, top = source % 3 * 512, source // 3 * 512
            art = sheet.crop((left, top, left + 512, top + 512))
            if suffix:
                art = Image.fromarray(recolor_hidden(np.asarray(art), blue, red))
            drawing = art.resize((238, 238), Image.Resampling.LANCZOS)
            atlas.paste(drawing, (320 * (index % 3) + x, 244 * (index // 3) + y))
        atlas.save(directory / "painted" / f"attack{suffix}.png")


if __name__ == "__main__":
    main()
