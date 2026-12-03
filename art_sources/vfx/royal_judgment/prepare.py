"""Separate the original white-gold painting into registered, soft-alpha plates."""

from argparse import ArgumentParser
from pathlib import Path

from PIL import Image, ImageChops, ImageOps


PLATES = {
    "crescent": (55, 58, 605, 577),
    "ground": (628, 195, 1220, 465),
    "contact": (73, 651, 607, 1169),
    "standard": (626, 792, 1202, 1075),
    "blade_glint": (293, 707, 330, 1037),
}


def isolate(sheet: Image.Image, bounds: tuple[int, int, int, int]) -> Image.Image:
    painting = sheet.crop(bounds)
    # Suppress the nearly transparent speckle in the raw generated plate while
    # retaining intermediate alpha and all edges of the painted highlights.
    alpha = painting.getchannel("A").point(lambda value: max(0, round(255 * ((max(0, value - 6)) / 249) ** 1.12)))
    horizontal = Image.new("L", (painting.width, 1))
    horizontal.putdata([min(255, 255 * min(x, painting.width - 1 - x) // 9) for x in range(painting.width)])
    vertical = Image.new("L", (1, painting.height))
    vertical.putdata([min(255, 255 * min(y, painting.height - 1 - y) // 9) for y in range(painting.height)])
    alpha = ImageChops.multiply(alpha, horizontal.resize(painting.size))
    alpha = ImageChops.multiply(alpha, vertical.resize(painting.size))
    painting.putalpha(alpha)
    box = alpha.getbbox()
    if box is None:
        raise ValueError(f"Empty source plate {bounds}")
    return painting.crop(box)


def register(painting: Image.Image, canvas: tuple[int, int], padding: int) -> Image.Image:
    width, height = canvas
    scaled = ImageOps.contain(painting.convert("RGBa"), (width - padding * 2, height - padding * 2), Image.Resampling.LANCZOS)
    frame = Image.new("RGBA", canvas)
    frame.paste(scaled.convert("RGBA"), ((width - scaled.width) // 2, (height - scaled.height) // 2))
    return frame


def main() -> None:
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    sheet = Image.open(Path(__file__).with_name("painted_source.png")).convert("RGBA")
    args.output.mkdir(parents=True, exist_ok=True)
    for name, box in PLATES.items():
        painting = isolate(sheet, box)
        if name == "blade_glint":
            image = register(painting.transpose(Image.Transpose.ROTATE_270), (128, 22), 4)
        elif name == "standard":
            image = register(painting, (224, 112), 8)
        else:
            image = register(painting, (160, 160), 10)
        image.save(args.output / f"{name}.png")


if __name__ == "__main__":
    main()
