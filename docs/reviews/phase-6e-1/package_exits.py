"""Make a 4×2 comparison film from eight actual red-side battle windows."""
import argparse
import csv
import os
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw, ImageFont

from package import UNITS


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(os.environ.get("CJK_FONT", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"), 18)
    # Display the same death-relative frame of each independent native simulation.
    sink = subprocess.Popen([
        "ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pixel_format", "rgb24",
        "-video_size", "1440x460", "-framerate", "30", "-i", "-", "-c:v", "libx264",
        "-preset", "medium", "-crf", "15", "-threads", "2", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart", str(args.output / "red-departures.mp4"),
    ], stdin=subprocess.PIPE)
    record = []
    for i in range(34):
        sheet = Image.new("RGB", (1440, 460), "#ece9df")
        d = ImageDraw.Draw(sheet)
        for n, (unit, (title, _)) in enumerate(UNITS.items()):
            folder = args.source / unit
            x, y = n % 4 * 360, n // 4 * 230
            death = int((folder / "exit-steps.tsv").read_text())
            with Image.open(folder / f"exit-{i:03d}.jpg") as frame:
                if frame.size != (360, 190):
                    raise ValueError(f"Unexpected crop in {unit}")
                sheet.paste(frame, (x, y))
            real_step = death - 29 + i * 2
            d.text((x + 7, y + 195), f"{title} · 第 {real_step} 步", fill="#203240", font=font)
            if i == 0:
                record.append((unit, death))
        sink.stdin.write(sheet.tobytes())
        if i == 20:
            sheet.save(args.output / "red-departures.webp", lossless=True, method=4)
    sink.stdin.close()
    if sink.wait():
        raise RuntimeError("ffmpeg did not finish the native montage")
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(args.output / "red-departures.mp4"), "-f", "null", "-"], check=True)
    with (args.output / "red-departures.tsv").open("w", encoding="utf8", newline="") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(["unit", "step", "time_s", "event", "subject_hp", "red_castle_hp", "run_px", "charge_cooldown"])
        for unit, _ in record:
            with (args.source / unit / "exit-events.tsv").open() as inp:
                for row in list(csv.reader(inp, delimiter="\t"))[1:]:
                    w.writerow([unit] + row)


if __name__ == "__main__":
    main()
