"""Compare real viewport recordings from capture.gd. No sprite rendering is done here."""
import argparse
import json
import subprocess
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

UNITS = {"swordsman": "剑士", "mage": "魔法师", "wyvern": "苍穹翼龙"}
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
FACE = ImageFont.truetype(FONT, 20)
SMALL = ImageFont.truetype(FONT, 15)
CREAM, MUTED, BG = "#f4f3ed", "#bfd0df", "#1c2630"


def pair(before, after, target, inspection=False, only=None):
    target.mkdir(parents=True, exist_ok=True)
    traces = {}
    for unit, title in UNITS.items():
        if only and only != unit:
            continue
        dirs = [before / unit, after / unit]
        suffix = "-inspection" if inspection else "-comparison"
        viewport = "隔离审查机位 · 隐藏对手身体" if inspection else "正常战场视角"
        logs = [json.loads((d / "trace.json").read_text()) for d in dirs]
        same = all(logs[0][field] == logs[1][field] for field in ("events", "frames", "death_tick"))
        if not same:
            raise ValueError(f"{unit}: simulation/camera traces did not match")
        log = logs[0]

        def first(event, n=0):
            return [t for t, k, v in log["events"] if k == event][n]

        release = first("release")
        windup = first("windup")
        hurt = first("hurt", 1 if unit == "swordsman" else 0)
        death = first("death")
        move = next(row[0] for row in log["frames"] if row[3])
        sections = [
            ("待机", 44, move - 4, 82),
            ("移动", move + 2, windup - 6, move + 24),
            ("起手与命中", windup - 6, release + 26, (windup + release) // 2),
            ("命中特效", release - 4, release + 32, release + 5),
            ("受击", hurt - 8, hurt + 26, hurt + 3),
            ("死亡与退场", death - 12, death + 50, death + 11),
        ]
        command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo",
                   "-s", "984x352", "-pix_fmt", "rgb24", "-r", "30", "-i", "-", "-an",
                   "-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "medium", "-crf", "17",
                   "-movflags", "+faststart", "-threads", "2", str(target / (unit + suffix + ".mp4"))]
        with subprocess.Popen(command, stdin=subprocess.PIPE) as enc:
            for name, start, end, key in sections:
                for tick in range((start + 1) // 2 * 2, end + 1, 2):
                    pic = Image.new("RGB", (984, 352), BG)
                    draw = ImageDraw.Draw(pic)
                    draw.text((12, 2), title + "  ·  " + name, font=FACE, fill=CREAM)
                    draw.text((12, 34), "修改前", font=SMALL, fill=MUTED)
                    draw.text((506, 34), "候选版本", font=SMALL, fill=MUTED)
                    for j, path in enumerate(dirs):
                        with Image.open(path / f"{tick:04d}.jpg") as view:
                            pic.paste(view, (j * 494, 59))
                    draw.text((12, 326), f"{viewport}  ·  原生像素局部  ·  模拟时刻 {tick / 60:.2f} 秒",
                              font=SMALL, fill=MUTED)
                    enc.stdin.write(pic.tobytes())
            enc.stdin.close()
            if enc.wait():
                raise RuntimeError("Video encoding failed")

        # Provide matching stills for inspecting silhouettes without video-codec blur.
        board = Image.new("RGB", (984, 6 * 218 + 58), BG)
        draw = ImageDraw.Draw(board)
        draw.text((15, 8), title + "    修改前", font=FACE, fill=CREAM)
        draw.text((503, 8), "候选版本", font=FACE, fill=CREAM)
        for i, (name, start, end, key) in enumerate(sections):
            tick = (key + 1) // 2 * 2
            top = 54 + 218 * i
            for j, path in enumerate(dirs):
                with Image.open(path / f"{tick:04d}.jpg") as view:
                    board.paste(view.crop((0, 43, 490, 231)), (j * 494, top + 23))
                draw.text((10 + 494 * j, top), f"{name}  ·  {tick / 60:.2f} 秒", font=SMALL, fill=MUTED)
        board.save(target / (unit + ("-inspection-frames" if inspection else "-keyframes") + ".webp"), "WEBP", quality=95, method=6)
        traces[unit] = {"before_after_match": same, "events": log["events"],
                       "death_tick": death, "sections": sections, "sim_hz": 60,
                       "first_move": move, "rendered_frames_per_revision": len(log["frames"])}
    trace_name = ("inspection-events.json" if inspection else "combat-events.json")
    if only:
        trace_name = only + "-" + trace_name
    (target / trace_name).write_text(json.dumps(traces, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--inspection", action="store_true", help="Label recordings from the one-side rendering camera.")
    parser.add_argument("--unit", choices=UNITS, help="Select one pilot for an interim review.")
    options = parser.parse_args()
    pair(options.baseline, options.candidate, options.destination, options.inspection, options.unit)
