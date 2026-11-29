"""Package native Godot screenshots into H.264 movies and labeled contact sheets.

Usage: python package_capture.py PATH_TO_CAPTURE OUTPUT_DIRECTORY
The Python code only crops captured viewport pixels and labels the margins.
Dependencies: Pillow, ffmpeg, and a CJK font (Noto Sans CJK by default).
"""
import argparse
import csv
import os
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SAMPLES = {
    "swordsman": ("剑士", [
        ("idle", "待机"), ("advance", "前进 A"), ("stride-b", "前进 B"),
        ("charge", "挥剑前摇"), ("impact", "命中盾骑士"), ("recovery", "收势"),
        ("hurt", "受击"), ("departure", "退场"),
    ]),
    "mage": ("魔法师", [
        ("idle", "待机"), ("windup", "起手"), ("charge", "蓄能"),
        ("impact", "范围命中"), ("recovery", "收势"), ("hurt", "受击"),
    ]),
    "wuji_sword_immortal": ("无极剑仙", [
        ("idle", "悬浮待机"), ("flight-0", "普通飞剑在途"), ("three-hits", "三次普通飞剑命中"),
        ("flight-1", "第一轮飞剑"), ("flight-2", "第二轮飞剑"), ("flight-3", "第三轮飞剑"),
    ]),
}

def crop_for(unit, key, row):
    x, y = (float(row[s]) for s in ("subject_foot_x", "subject_foot_y"))
    ex, ey = (float(row[s]) for s in ("enemy_foot_x", "enemy_foot_y"))
    if unit == "swordsman":
        w, h = 220, 158
        cx, cy = x+12, y-57
    elif unit == "mage":
        w, h = 296, 198
        cx, cy = (x+ex)/2, (y+ey)/2-52
        if key == "idle":
            cx, cy = x+15, y-70
    else:
        w, h = 384, 220
        if key.startswith("flight-") and key != "flight-0":
            w, h = 440, 258
        if key == "idle":
            cx, cy = x+6, y-78
        else:
            cx, cy = (x+ex)/2, (y+ey)/2-64
    return tuple(round(v) for v in (cx-w/2, cy-h/2, cx+w/2, cy+h/2))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--sample", choices=SAMPLES, help="Package just one sample after retaking its recording.")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    font_path = os.environ.get("CJK_FONT", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
    font = ImageFont.truetype(font_path, 19)
    for unit, (name, labels) in SAMPLES.items():
        if args.sample and args.sample != unit:
            continue
        src = args.input / unit
        with (src / "keyframes.tsv").open(encoding="utf-8") as fh:
            keys = {r["label"]: r for r in csv.DictReader(fh, delimiter="\t")}
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
                        "-framerate", "20", "-i", str(src / "%04d.jpg"),
                        "-c:v", "libx264", "-preset", "slow", "-crf", "16",
                        "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2", "-pix_fmt", "yuv420p",
                        "-threads", "2", "-movflags", "+faststart", str(args.output / (unit+".mp4"))], check=True)
        cols = len(labels)//2
        cells = []
        for key, title in labels:
            row = keys[key]
            step = int(row["step"])
            screenshot = src / f"{step:04d}-{key}.webp"
            native = Image.open(screenshot).convert("RGB")
            if native.size != (1920, 1080):
                raise ValueError(f"Expected native 1080p, got {native.size}")
            if key == ("array" if unit == "wuji_sword_immortal" else "impact"):
                shutil.copyfile(screenshot, args.output / (unit+"-full.webp"))
            cells.append((title, step, native.crop(crop_for(unit, key, row))))
        if unit == "wuji_sword_immortal":
            shutil.copyfile(src / f'{int(keys["array"]["step"]):04d}-array.webp', args.output / (unit+"-full.webp"))
        cell_w, cell_h = 418, 247
        sheet = Image.new("RGB", (cell_w*cols, (cell_h+33)*2), "#f4f1eb")
        label_draw = ImageDraw.Draw(sheet)
        for i, (title, step, crop) in enumerate(cells):
            x, y = i%cols*cell_w, i//cols*(cell_h+33)
            ratio = min(cell_w/crop.width,cell_h/crop.height)
            preview = crop.resize((round(ratio*crop.width),round(ratio*crop.height)), Image.Resampling.LANCZOS)
            sheet.paste(preview, (x+(cell_w-preview.width)//2,y+(cell_h-preview.height)//2))
            label_draw.text((x+10,y+cell_h), f"{name} · {title}   /   第 {step} 步", font=font, fill="#253348")
        sheet.save(args.output / (unit+"-frames.webp"), lossless=True, method=5)
        shutil.copyfile(src/"events.tsv", args.output/(unit+"-events.tsv"))
        shutil.copyfile(src/"keyframes.tsv", args.output/(unit+"-keyframes.tsv"))

if __name__ == "__main__":
    main()
