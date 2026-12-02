"""Check the sources of both-sided pilot footage and summarize uncaptured draw timing."""
import argparse
import json
import statistics
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

NAMES = {"swordsman": "剑士", "mage": "魔法师", "wyvern": "苍穹翼龙"}
FONT = ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", 17)


def summarize_profile(path):
    d = json.loads(path.read_text())
    times = sorted(t / 1000 for t in d["frame_interval_us"])
    percentile = lambda f: times[round((len(times) - 1) * f)]
    return {
        "sample_frames": len(times),
        "mean_ms": round(statistics.mean(times), 2),
        "median_ms": round(statistics.median(times), 2),
        "p95_ms": round(percentile(.95), 2),
        "p99_ms": round(percentile(.99), 2),
        "slowest_ms": round(times[-1], 2),
        "over_33ms": sum(t > 1000 / 30 for t in times),
        "draw_calls_minmax": [min(d["draw_calls"]), max(d["draw_calls"])],
        "alive_minmax": [min(d["models_alive"]), max(d["models_alive"])],
        "adapter": d["adapter"],
    }


def gait_board(root, output):
    sheet = Image.new("RGB", (10 * 112, 2 * 160 + 8), "#1c2630")
    draw = ImageDraw.Draw(sheet)
    for idx, id in enumerate(("swordsman", "mage")):
        src = root / "detail-after" / id
        log = json.loads((src / "trace.json").read_text())
        first = []
        for tick, phase in log["gait_samples"]:
            if first and phase < first[-1][1]:
                break
            first.append((tick, phase))
        top = 160 * idx
        draw.text((7, top), NAMES[id] + "  ·  连续步态首周期 / 上方身体和双脚均来自同一真实画面",
                  font=FONT, fill="white")
        for phase_index in range(10):
            tick, fraction = min(first, key=lambda f: abs(f[1] - (phase_index + 0.5)/10))
            x = 112 * phase_index
            with Image.open(src / f"{tick:04d}.jpg") as view:
                sheet.paste(view.crop((134, 91, 246, 202)), (x, top + 26))
            draw.text((x+3, top+134), f"{tick} · {fraction:.2f}", font=FONT, fill="#cbd7e2")
    sheet.save(output / "ground-gait.webp", "WEBP", quality=97, method=6)


def verify(root, output):
    checks = {}
    facing = Image.new("RGB", (920, 3 * 229 + 48), "#1c2630")
    draw = ImageDraw.Draw(facing)
    draw.text((12, 6), "蓝方 · 正常朝向", fill="white", font=FONT)
    draw.text((472, 6), "红方 · 镜像朝向", fill="white", font=FONT)
    for side, feed in enumerate(("detail", "red")):
        for n, (id, title) in enumerate(NAMES.items()):
            parts = [root / (feed + "-" + d) / id for d in ("before", "after")]
            log, cur = [json.loads((p / "trace.json").read_text()) for p in parts]
            events = cur["events"]
            frames = cur["frames"]
            freq = cur["simulation_hz"]
            release = next(e[0] for e in events if e[1] == "release")
            strike = next(e[0] for e in events if e[1] == "impact" and e[2][1])
            actual = next(e[0] for e in events if e[1] == "enemy_damage" and e[2][0] > 0)
            gone = [e for e in events if e[1] == "death"]
            checks[f"{feed}-{id}"] = {
                "sim_and_anchor_match": all(log[k] == cur[k] for k in ("frames", "events")),
                "unique_death": len(gone) == 1,
                "stationary_preparation": any(r[0] > 44 and not r[3] and not r[4] and r[0] < 120 for r in frames),
                "movement": any(r[3] for r in frames),
                "windup_precedes_release": next(e[0] for e in events if e[1] == "windup") < release,
                "release_hit_and_damage_same_tick": strike == actual == release,
                "actual_hurt_on_camera": any(e[1] == "hurt" and e[2][0] > 0 for e in events),
                "full_death_tail": frames[-1][0] - gone[0][0] >= .85 * freq,
            }
            t = (strike + 2) // 2 * 2
            # Two directions of the same production actor. Preserve native color and geometry.
            # Crop toward each actor, keeping opposing forward-facing space symmetric.
            x = 0 if side == 0 else 30
            top = 46 + 229 * n
            with Image.open(parts[1] / f"{t:04d}.jpg") as im:
                facing.paste(im.crop((x, 28, x+460, 226)), (460 * side, top + 26))
            draw.text((460*side + 12, top), f"{title}   第 {t} tick  ·  命中后",
                      font=FONT, fill="#cbd7e2")
    if not all(v for entries in checks.values() for v in entries.values()):
        raise ValueError(checks)
    facing.save(output / "team-facing.webp", "WEBP", quality=96, method=6)
    gait_board(root, output)
    profiles = {p.parent.name: summarize_profile(p) for p in sorted(root.glob("profile-*/profile.json"))}
    (output / "capture-checks.json").write_text(json.dumps({"checks":checks, "profile":profiles},
                                               ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    verify(args.source, args.destination)
