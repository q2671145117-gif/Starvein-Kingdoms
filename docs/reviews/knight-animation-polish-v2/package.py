"""Package matching captures from the stage's Godot fixture. Requires Pillow and FFmpeg."""
import argparse
import json
import shutil
import statistics
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


KINDS = {
    "knight": "盾骑士", "spearman": "长枪兵", "light_cavalry": "轻骑兵", "captain": "皇家骑士长",
    "archer": "弓箭手", "sharpshooter": "神射手", "crossbowman": "重弩手", "catapult": "投石车",
}
MOVIES = {
    "01-front-line": ("knight", "spearman"),
    "02-cavalry-and-captain": ("light_cavalry", "captain"),
    "03-bow-and-piercing": ("archer", "sharpshooter"),
    "04-machines": ("crossbowman", "catapult"),
}
MELEE = set(KINDS) - {"archer", "sharpshooter", "crossbowman", "catapult"}
SIDES = {"blue": "蓝方", "red": "红方"}
W, H = 1200, 412
CELL_W, CELL_H = 574, 298
INK, WHITE, GOLD, SILVER = "#17232f", "#faf6e9", "#ffdba1", "#d4e1ec"


def read(path):
    return json.loads(path.read_text())


def phases(trace):
    events = trace["events"]
    hit = trace["first_contact"]
    windup = next(tick for tick, label, _ in events if label == "windup" and tick <= hit)
    return windup, hit, trace["first_recovery"], trace["pierced_at"]


def fixture_paths(base, candidate, side, kind):
    folders = [base / side / kind, candidate / side / kind]
    traces = [read(folder / "trace.json") for folder in folders]
    for field in ("unit", "side", "window", "hz", "events", "model", "first_contact", "first_recovery", "pierced_at"):
        if traces[0][field] != traces[1][field]:
            raise ValueError(f"{kind} {side}: model difference in {field}")
    return folders, traces


def render_panel(path, box, cel_size):
    with Image.open(path) as src:
        image = src.crop(box) if box else src.copy()
    factor = min(cel_size[0] / image.width, cel_size[1] / image.height)
    return image.resize((round(image.width * factor), round(image.height * factor)), Image.Resampling.LANCZOS)


def compare_frame(unit, side, tick, speed, traces, folders, label, fonts):
    title, body, small = fonts
    out = Image.new("RGB", (W, H), INK)
    draw = ImageDraw.Draw(out)
    draw.text((16, 9), f"{KINDS[unit]} · {SIDES[side]} · {label}", font=title, fill=WHITE)
    draw.text((1184, 13), speed, anchor="ra", font=body, fill=GOLD)
    narrow = unit in MELEE or label == "释放近景"
    box = ((52, 24, 333, 242) if side == "blue" else (217, 24, 498, 242)) if narrow else None
    for i, folder in enumerate(folders):
        left = 14 + i * 600
        draw.text((left, 50), "64b3281 基线" if i == 0 else "本轮候选", font=body, fill=SILVER if i == 0 else GOLD)
        patch = render_panel(folder / f"{tick:04d}.jpg", box, (CELL_W, CELL_H))
        out.paste(patch, (left + (CELL_W - patch.width) // 2, 77 + (CELL_H - patch.height) // 2))
    windup, hit, recovery, piercing = phases(traces[1])
    dates = f"{tick:03d} / 60 Hz     起手 {windup}    命中 {hit}    收势 {recovery}"
    if piercing >= 0:
        dates += f"    贯穿 {piercing}"
    if unit == "catapult":
        dates += "    候选镜头：322 石弹仍在杯内，323 开始离杯"
    if unit == "crossbowman":
        dates += "    候选镜头：162 弩箭离槽"
    draw.text((16, 381), dates, font=small, fill=SILVER)
    return out


def encode(base, candidate, ids, where, fonts):
    command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo",
               "-s", f"{W}x{H}", "-pix_fmt", "rgb24", "-framerate", "30", "-i", "-", "-an",
               "-c:v", "libx264", "-preset", "veryfast", "-threads", "2", "-crf", "19",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(where)]
    pipe = subprocess.Popen(command, stdin=subprocess.PIPE)
    try:
        for unit in ids:
            for side in SIDES:
                folders, traces = fixture_paths(base, candidate, side, unit)
                windup, hit, recovery, piercing = phases(traces[1])
                segments = (
                    (range(36, recovery + 12, 2), "实战原速", "1×"),
                    (range(max(windup - 6, 21), min(recovery + 10, hit + 36)), "释放近景", "0.5×"),
                )
                if side == "red":
                    segments = ((range(36, min(windup, 135), 2), "行进原速", "1×"), segments[1])
                if piercing >= 0:
                    segments += ((range(piercing - 18, piercing + 22), "实际贯穿箭", "0.5×"),)
                for ticks, label, speed in segments:
                    for tick in ticks:
                        frame = compare_frame(unit, side, tick, speed, traces, folders, label, fonts)
                        assert pipe.stdin
                        pipe.stdin.write(frame.tobytes())
    finally:
        if pipe.stdin:
            pipe.stdin.close()
        if pipe.wait() != 0:
            raise RuntimeError(f"Video encoder failed for {where}")


def record_results(base, candidate, output):
    all_results = {}
    for unit in KINDS:
        for side in SIDES:
            folders, traces = fixture_paths(base, candidate, side, unit)
            trace = traces[1]
            _, hit, recovery, pierce = phases(trace)
            if hit < 0 or recovery < hit:
                raise ValueError(f"Missing release and recovery for {unit} / {side}")
            if not any(row[0] in ("walk", "charge") for row in trace["visual"]):
                raise ValueError(f"Missing walking exposure for {unit} / {side}")
            if unit == "sharpshooter":
                victims = [data for tick, action, data in trace["events"] if tick == pierce and
                           action == "damage" and data[1] != trace["side"] and data[4] == "hero_skill"]
                if len(victims) < 3 or len({v[2] for v in victims}) != len(victims):
                    raise ValueError(f"Required distinct pierce victims for {side}")
            all_results[f"{unit}-{side}"] = dict(
                step_count=len(trace["model"]), event_count=len(trace["events"]),
                first_hit=hit, first_recovery=recovery, piercing_step=pierce,
                events=trace["events"],
            )
            if unit in ("catapult", "captain", "sharpshooter") and side == "blue":
                selected = pierce if unit == "sharpshooter" else hit
                shutil.copyfile(folders[1] / f"wide-{selected:04d}.webp", output / f"{unit}-1080.webp")
    (output / "combat-events.json").write_text(json.dumps(all_results, ensure_ascii=False, indent=2) + "\n")


def percentile(samples, percent):
    ordered = sorted(samples)
    index = round((len(ordered) - 1) * percent)
    return ordered[index]


def summaries(document):
    intervals = document["frame_interval_us"]
    cpu_intervals = document["simulation_and_submit_us"]
    return (
        f'{statistics.mean(intervals) / 1000:.2f}',
        f'{percentile(intervals, .95) / 1000:.2f}',
        f'{percentile(cpu_intervals, .95) / 1000:.2f}',
        f'{statistics.mean(document["draw_calls"]):.0f}',
        f'{document["texture_bytes_at_end"] / (1024 ** 2):.1f}',
        f'{document["buffer_bytes_at_end"] / (1024 ** 2):.1f}',
    )


def report_profile(directory, output):
    order = ("base-1", "candidate-1", "candidate-2", "base-2")
    captures = {name: read(directory / name / "profile.json") for name in order}
    baseline = captures["base-1"]
    for key in ("models_alive", "moving_units", "attack_signals", "skill_signals", "window",
                "sample_frames", "warmup_frames", "population_limit_per_side", "initially_deployed"):
        if any(captures[name][key] != baseline[key] for name in order):
            raise ValueError(f"Profile fixture mismatch for {key}")
    (output / "performance-samples.json").write_text(
        json.dumps(captures, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    print(f'{baseline["initially_deployed"]} deployed, {baseline["attack_signals"]} attacks, '
          f'{baseline["skill_signals"]}, {baseline["adapter"]}')
    for name, result in captures.items():
        print(name, *summaries(result), sep=" | ")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--profile", type=Path)
    parser.add_argument("--only", choices=MOVIES)
    parser.add_argument("--font", default="/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.profile:
        report_profile(args.profile, args.output)
        return
    if args.baseline is None or args.candidate is None:
        parser.error("Specify --baseline and --candidate when packaging footage")
    record_results(args.baseline, args.candidate, args.output)
    fonts = [ImageFont.truetype(args.font, size) for size in (27, 20, 16)]
    for name, ids in MOVIES.items():
        if args.only is None or name == args.only:
            encode(args.baseline, args.candidate, ids, args.output / f"{name}.mp4", fonts)


if __name__ == "__main__":
    main()
