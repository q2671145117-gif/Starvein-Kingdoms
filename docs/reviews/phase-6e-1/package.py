"""Package screenshots and the fixed viewport movie. All illustrations come from Godot."""
import argparse
import csv
import os
from pathlib import Path
import shutil
import subprocess

from PIL import Image, ImageDraw, ImageFont


UNITS = {
    "knight": ("盾骑士", ("stride-a", "stride-b", "hold", "impact", "hurt", "recovery")),
    "archer": ("弓箭手", ("idle", "stride-b", "windup", "hold", "impact", "recovery")),
    "spearman": ("长枪兵", ("idle", "stride-b", "hold", "impact", "after-impact", "recovery")),
    "light_cavalry": ("轻骑兵", ("stride-a", "stride-b", "charge-ready", "hold", "charge-hit", "recovery")),
    "crossbowman": ("重弩手", ("idle", "stride-b", "windup", "hold", "impact", "recovery")),
    "catapult": ("投石车", ("stride-a", "stride-b", "windup", "hold", "gate-impact", "recovery")),
    "captain": ("皇家骑士长", ("idle", "stride-b", "aura-contact", "hold", "impact", "recovery")),
    "sharpshooter": ("神射手", ("idle", "stride-b", "hold", "impact", "piercing", "skill-trail")),
}
CAPTIONS = {
    "stride-a": "行进 A", "stride-b": "行进 B", "idle": "待机", "windup": "开始前摇",
    "hold": "蓄力", "impact": "命中", "after-impact": "随势", "recovery": "收势",
    "hurt": "承受攻击", "aura-contact": "身边友军受护", "gate-impact": "敌堡受击",
    "charge-ready": "积满冲锋距离", "charge-hit": "冲锋命中",
    "piercing": "穿透箭命中三敌", "skill-trail": "穿透余迹",
}


def detail_crop(scene, sample, key, event):
    x, y = (float(event[n]) for n in ("subject_x", "subject_y"))
    tx, ty = (float(event[n]) for n in ("target_x", "target_y"))
    w, h = (255, 174) if sample in ("light_cavalry", "catapult") else (178, 149)
    mid_x, mid_y = x + 5, y - 50
    if key in ("gate-impact", "piercing", "skill-trail"):
        if key == "gate-impact":
            mid_x, mid_y, w, h = (x + tx) / 2, min(y, ty) - 33, 530, 248
        else:
            # Include the two reinforcements beyond the primary victim.
            mid_x, mid_y, w, h = (x + tx) / 2 + 45, min(y, ty) - 70, 342, 214
    elif key in ("impact", "charge-hit", "after-impact", "aura-contact"):
        mid_x, mid_y = (x + tx) / 2, (y + ty) / 2 - 63
        w = max(w, abs(tx - x) + 150)
        h = max(h, abs(ty - y) + 145)
    left = round(mid_x - w / 2)
    top = round(mid_y - h / 2)
    return scene.crop((left, top, left + round(w), top + round(h)))


def package_unit(source, out, unit, title, moments, font):
    root = source / unit
    with (root / "keyframes.tsv").open(encoding="utf8") as fh:
        events = {r["label"]: r for r in csv.DictReader(fh, delimiter="\t")}
    target = out / (unit + ".mp4")
    subprocess.run([
        "ffmpeg", "-loglevel", "error", "-hide_banner", "-y", "-framerate", "30",
        "-i", str(root / "%04d.jpg"), "-c:v", "libx264", "-preset", "medium",
        "-crf", "16", "-pix_fmt", "yuv420p", "-threads", "2", "-movflags", "+faststart", str(target),
    ], check=True)
    # Detect partial MP4s now, rather than relying on container metadata.
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(target), "-f", "null", "-"], check=True)
    cell_w, cell_h, band = 374, 242, 36
    sheet = Image.new("RGB", (cell_w * 3, (cell_h + band) * 2), "#e9e7df")
    draw = ImageDraw.Draw(sheet)
    for i, key in enumerate(moments):
        event = events[key]
        step = int(event["step"])
        with Image.open(root / f"{step:04d}-{key}.webp") as scene:
            if scene.size != (1920, 1080):
                raise ValueError(f"Unexpected viewport {scene.size}")
            if key in ("aura-contact", "gate-impact"):
                scene.save(out / f"{unit}-full.webp", quality=94, method=4)
            region = detail_crop(scene, unit, key, event).convert("RGB")
        multiple = min(cell_w / region.width, cell_h / region.height)
        crop = region.resize((round(region.width * multiple), round(region.height * multiple)), Image.Resampling.LANCZOS)
        x, y = i % 3 * cell_w, i // 3 * (cell_h + band)
        sheet.paste(crop, (x + (cell_w - crop.width) // 2, y + (cell_h - crop.height) // 2))
        draw.text((x + 9, y + cell_h + 2), f"{title} · {CAPTIONS[key]}  /  {step}", fill="#22344a", font=font)
    sheet.save(out / (unit + "-frames.webp"), lossless=True, method=4)
    for name in ("events", "keyframes"):
        shutil.copyfile(root / (name + ".tsv"), out / (unit + "-" + name + ".tsv"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("units", nargs="*")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype(os.environ.get("CJK_FONT", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"), 18)
    for unit in args.units or UNITS:
        package_unit(args.source, args.output, unit, *UNITS[unit], font)
