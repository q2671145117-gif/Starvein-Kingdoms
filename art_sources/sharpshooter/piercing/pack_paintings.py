"""Place the four alpha-cleaned paintings on their registered VFX canvases."""

import sys
from pathlib import Path

from PIL import Image


def texture(source: Path, canvas: tuple[int, int], height: int) -> Image.Image:
    image = Image.open(source).convert("RGBA")
    cropped = image.crop(image.getbbox())
    scale = min((canvas[0] - 20) / cropped.width, height / cropped.height)
    resized = cropped.resize(
        (round(cropped.width * scale), round(cropped.height * scale)),
        Image.Resampling.LANCZOS,
    )
    output = Image.new("RGBA", canvas)
    output.paste(resized, (round((output.width - resized.width) / 2),
                           round((output.height - resized.height) / 2)))
    return output


if __name__ == "__main__":
    frames = Path(sys.argv[1])
    source_dir = Path(__file__).resolve().parent
    output_dir = source_dir.parents[2] / "assets/art/vfx/sharpshooter_piercing"
    arrow = texture(frames / "sheet-1.png", (352, 104), 90)
    arrow.save(output_dir / "star_arrow.png", optimize=True)
    cell = (192, 128)
    ink = Image.new("RGBA", (cell[0], 3 * cell[1]))
    for index, height in enumerate((88, 94, 95)):
        panel = texture(frames / f"sheet-{index + 2}.png", cell, height)
        ink.paste(panel, (0, index * cell[1]))
    ink.save(source_dir / "registered_ink.png", optimize=True)
