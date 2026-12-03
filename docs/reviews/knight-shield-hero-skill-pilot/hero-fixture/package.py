#!/usr/bin/env python3
"""Compare engine logs and encode clips from actual Godot captures."""
from __future__ import annotations

import argparse
import array
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import subprocess
import tempfile
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.signal import butter, fftconvolve, sosfilt

FONT_PATH = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
HEROES = {"captain": ("皇家骑士长", "王者裁决", "royal_judgment"),
          "sharpshooter": ("神射手", "贯星神箭", "piercing")}
SIDES = {"blue": ("蓝方", "#9dd9ff"), "red": ("红方", "#ffb9ab")}
CROP = (1080, 464)
HEADER = 80
FPS = 30
AUDIO_RATE = 44100
CUE_FILES = {"captain": "royal_judgment.ogg", "sharpshooter": "star_piercing.ogg"}


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def write(path: Path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def cue_onsets(wav: Path, cue: Path, audio: dict, ticks: list[int]):
    """Locate the beginning of the existing cue in the real recorded mix."""
    decoded = subprocess.check_output(["ffmpeg", "-v", "error", "-i", str(cue),
        "-f", "f32le", "-ac", "1", "-ar", str(AUDIO_RATE), "-"])
    filter_hp = butter(3, 700, fs=AUDIO_RATE, btype="high", output="sos")
    template = sosfilt(filter_hp, np.frombuffer(decoded, np.float32)[:round(AUDIO_RATE * 0.30)])
    with wave.open(str(wav), "rb") as stream:
        assert (stream.getnchannels(), stream.getsampwidth(), stream.getframerate()) == (2, 2, AUDIO_RATE)
        samples = np.frombuffer(stream.readframes(stream.getnframes()), np.int16).reshape(-1, 2).mean(axis=1)
    filtered = sosfilt(filter_hp, samples)
    matches = {}
    for tick in ticks:
        mark = float(audio["marks"][str(tick)])
        start = round(max(0.0, mark - 0.18) * AUDIO_RATE)
        end = min(len(filtered), round((mark + 0.24) * AUDIO_RATE) + len(template))
        search = filtered[start:end]
        correlation = fftconvolve(search, template[::-1], mode="valid")
        energy = fftconvolve(search ** 2, np.ones_like(template), mode="valid")
        normalized = correlation / (np.sqrt(np.maximum(1e-8, energy)) * np.linalg.norm(template))
        found = int(np.argmax(normalized))
        assert normalized[found] > 0.20, (wav, cue, tick, normalized[found])
        matches[tick] = {"sample": start + found, "correlation": round(float(normalized[found]), 3)}
    return matches


def check_run(reference: Path, candidate: Path, sound: Path | None, assets: Path | None = None):
    base = read(reference / "trace.json")
    final = read(candidate / "trace.json")
    for key in ("id", "side", "states", "events", "attacks", "casts"):
        assert base[key] == final[key], (candidate, key)
    grouped = defaultdict(list)
    for tick, event, details in final["events"]:
        grouped[tick].append((event, details))
    assert len(final["casts"]) == 3 and final["attacks"], candidate
    _, _, skill = HEROES[final["id"]]
    summary = []
    for tick, action, targets in final["presentation"]:
        assert action == skill and tick in final["casts"], (candidate, tick, action)
        serials = [t[0] for t in targets]
        assert len(serials) == len(set(serials)) and len(serials) <= (3 if skill == "royal_judgment" else 4)
        assert all(t[1] != final["side"] for t in targets), (candidate, tick, targets)
        damage = [d for e, d in grouped[tick] if e == "damage" and d[4] == "hero_skill"]
        assert set(serials) == {d[0] for d in damage}, (candidate, tick, serials, damage)
        summary.append({"tick": tick, "targets": targets, "damage": damage,
                        "proof": [x for x in grouped[tick] if x[0] != "damage"]})
    assert len(summary) == 3, (candidate, final["presentation"])
    details = {"unit": final["id"], "side": final["side"], "state_steps": len(final["states"]),
               "event_count": len(final["events"]), "ordinary_hits": final["attacks"],
               "casts": summary,
               "max_absorb_shield_hp": max(float(unit[-1]) for row in final["states"] for unit in row[2:]),
               "identical_state_sha256": hashlib.sha256(
                   json.dumps(final["states"], separators=(",", ":")).encode()).hexdigest()}
    if sound:
        merged = read(sound / "trace.json")
        assert merged == final, ("live mix replay diverged", candidate)
        audio = read(sound / "audio.json")
        listened = [a for a in audio["started"] if a[1] == skill]
        assert [a[0] for a in listened] == final["casts"], (candidate, listened)
        details["audio_events_started"] = listened
        details["pcm_seconds"] = audio["seconds"]
        details["audio_segment_marks"] = audio["marks"]
        if assets:
            details["audio_cue_onsets"] = cue_onsets(sound / "battle-mix.wav", assets / CUE_FILES[final["id"]],
                                                     audio, final["casts"])
    return details


def heading(id: str, side: str, kind: str, tick: int, speed: int, count: int):
    actor, skill, _ = HEROES[id]
    team, color = SIDES[side]
    header = Image.new("RGB", (CROP[0], HEADER), "#102131")
    draw = ImageDraw.Draw(header)
    draw.rectangle((0, HEADER - 3, CROP[0], HEADER - 2), fill=color)
    title_font = ImageFont.truetype(FONT_PATH, 31, index=2)
    note_font = ImageFont.truetype(FONT_PATH, 20, index=2)
    label = "普通攻击" if kind == "normal" else f"{skill}  {kind[-1]}/3"
    value = f"实际命中 {count} 个" if kind != "normal" else "普通命中"
    draw.text((21, 10), f"{team}　{actor} · {label}", font=title_font, fill=color)
    draw.text((26, 50), f"实战{('原速' if speed == 1 else '半速')}　／　{value}　／　第 {tick} 步结算",
              font=note_font, fill="#e9edf2")
    return header


def pcm_for_segments(sound_root: Path, hero_id: str, clips, speed: int, info: dict, into: Path):
    with wave.open(str(into), "wb") as output:
        output.setparams((2, 2, AUDIO_RATE, 0, "NONE", "not compressed"))
        for side, window in clips:
            start, end, kind, hit_tick = window
            directory = sound_root / hero_id / side
            metadata = read(directory / "audio.json")
            start_ps = max(0, math.floor(metadata["marks"][str(start)] * AUDIO_RATE))
            if kind != "normal" and "audio_cue_onsets" in info[side]:
                onset = info[side]["audio_cue_onsets"][hit_tick]["sample"]
                start_ps = onset - round((hit_tick - start) * AUDIO_RATE / 60.0)
            target_count = round(len(range(start, end + 1, 2 if speed == 1 else 1)) * AUDIO_RATE / FPS / speed)
            with wave.open(str(directory / "battle-mix.wav"), "rb") as source:
                assert (source.getnchannels(), source.getsampwidth(), source.getframerate()) == (2, 2, AUDIO_RATE)
                source.setpos(start_ps)
                samples = array.array("h", source.readframes(target_count))
            assert len(samples) >= (target_count - AUDIO_RATE / 10) * 2, (directory, start_ps, target_count, len(samples))
            samples.extend([0] * (target_count * 2 - len(samples)))
            fade = math.ceil(AUDIO_RATE * 0.03)
            for index in range(fade):
                left = index * 2
                right = (target_count - 1 - index) * 2
                gain = index / fade
                for ch in range(2):
                    samples[left + ch] = int(samples[left + ch] * gain)
                    samples[right + ch] = int(samples[right + ch] * gain)
            output.writeframes(samples.tobytes())


def encode(root: Path, hero: str, info: dict, speed: int, output: Path, sound_root: Path | None):
    shots = [(side, w) for side in SIDES for w in read(root / hero / side / "windows.json")["segments"]]
    with tempfile.TemporaryDirectory(prefix="sv-hero-video-") as temp:
        aac = []
        if sound_root:
            wave_tmp = Path(temp) / "mix.wav"
            pcm_for_segments(sound_root, hero, shots, speed, info, wave_tmp)
            aac = ["-i", str(wave_tmp), "-af", f"atempo={1 / speed},apad", "-c:a", "aac", "-b:a", "144k", "-shortest"]
        process = subprocess.Popen(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "rawvideo", "-pixel_format", "rgb24", "-video_size", f"{CROP[0]}x{CROP[1] + HEADER}",
            "-framerate", str(FPS), "-i", "pipe:0", *aac,
            "-c:v", "libx264", "-threads", "2", "-preset", "fast", "-crf", "19",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(output)], stdin=subprocess.PIPE)
        try:
            for side, (first, last, kind, hit_tick) in shots:
                count = next((len(c["targets"]) for c in info[side]["casts"] if c["tick"] == hit_tick), 0)
                card = Image.new("RGB", (CROP[0], CROP[1] + HEADER))
                card.paste(heading(hero, side, kind, hit_tick, speed, count), (0, 0))
                for tick in range(first, last + 1, 2 if speed == 1 else 1):
                    with Image.open(root / hero / side / f"{tick:04d}.jpg") as frame:
                        assert frame.size == CROP
                        card.paste(frame, (0, HEADER))
                        process.stdin.write(card.tobytes())
        finally:
            process.stdin.close()
        assert process.wait() == 0, output
        subprocess.run(["ffmpeg", "-v", "error", "-threads", "2", "-i", str(output), "-f", "null", "-"], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--audio", type=Path)
    parser.add_argument("--audio-assets", type=Path, help="Directory containing shipped skill recordings")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    evidence = {}
    for hero in HEROES:
        evidence[hero] = {}
        for side in SIDES:
            evidence[hero][side] = check_run(args.baseline / hero / side, args.candidate / hero / side,
                                            args.audio / hero / side if args.audio else None, args.audio_assets)
        for speed in (1, 2):
            suffix = "original" if speed == 1 else "half-speed"
            encode(args.candidate, hero, evidence[hero], speed, args.output / f"{hero}-{suffix}.mp4", args.audio)
    write(args.output / "hero-combat-events.json", evidence)
    print("EXACT", sum(y["state_steps"] for x in evidence.values() for y in x.values()), "steps",
          sum(y["event_count"] for x in evidence.values() for y in x.values()), "events")


if __name__ == "__main__":
    main()
