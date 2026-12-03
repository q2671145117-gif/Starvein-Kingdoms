"""Combine matched Godot viewport crops and verify the live motion trace."""

import json
from functools import lru_cache
from math import hypot
from pathlib import Path
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont


KIND = ('mage', 'knight')
WINDOW_SIZE = (796, 610)
CHAR_FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
HEAD_FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'


def examine(kind, trace):
    assert trace['window'] == [1920, 1080] and trace['physics_hz'] == 60
    assert trace['kind'] == kind
    samples = trace['samples']
    assert len(samples) == trace['model_ticks']
    sides = []
    for side in (0, 1):
        states = [row[side + 1] for row in samples]
        cycles = sum(b[4] < a[4] for a, b in zip(states, states[1:]))
        covered = sum(hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(states, states[1:]))
        assert cycles >= 3
        assert sorted({row[5] for row in states}) == list(range(8))
        assert all(state[2] == (1 if side == 0 else -1) for state in states)
        assert all(row[3] == 'walk' and row[7] == 0 for row in states)
        assert len({row[6] for row in states}) == 1
        nominal = trace['speed'] * trace['movement_scale']
        measured = covered / ((len(states) - 1) / trace['physics_hz'])
        assert abs(nominal - measured) < .1
        sides.append({'side': side, 'cycle_wraps': cycles, 'path_pixels': round(covered, 3),
                      'movement_units_per_second': round(measured, 3), 'frame_count': len(states)})
    return sides


@lru_cache(maxsize=2)
def title_plate(slow):
    plate = Image.new('RGB', WINDOW_SIZE, '#101b2c')
    draw = ImageDraw.Draw(plate)
    regular = ImageFont.truetype(CHAR_FONT, 16, index=2)
    hint = ImageFont.truetype(CHAR_FONT, 14, index=2)
    bold = ImageFont.truetype(HEAD_FONT, 22, index=2)
    draw.text((18, 12), '骑士时代步行样板', fill='#f5ead5', font=bold)
    draw.text((778, 15), '半速 0.5×' if slow else '原速 1×', fill='#efcf92', font=bold, anchor='rt')
    draw.text((18, 44), '魔法师 · 已验收样板', fill='#d5e5f5', font=regular)
    draw.text((402, 44), '盾骑士 · 八张完整行走姿态', fill='#d5e5f5', font=regular)
    draw.text((18, 74), '蓝方', fill='#9bc3ef', font=hint)
    draw.text((18, 329), '红方', fill='#eeaca2', font=hint)
    draw.text((18, 585), '正式战场实录  ·  同一逻辑步  ·  取景随脚点水平移动', fill='#98acc7', font=hint)
    return plate


def view(source, step, slow):
    plate = title_plate(slow).copy()
    for col, kind in enumerate(KIND):
        for side in (0, 1):
            with Image.open(source / f'{kind}-{side}' / f'{step:03}.jpg') as frame:
                plate.paste(frame, (18 + col * 384, 96 + side * 255))
    return plate


def main(source, destination):
    traces = {kind: json.loads((source / f'{kind}.json').read_text()) for kind in KIND}
    inspections = {kind: examine(kind, trace) for kind, trace in traces.items()}
    counts = {trace['model_ticks'] for trace in traces.values()}
    assert len(counts) == 1
    length = counts.pop()
    target = destination / 'shield-walk-mage-comparison.mp4'
    cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y', '-f', 'rawvideo',
           '-pixel_format', 'rgb24', '-video_size', f'{WINDOW_SIZE[0]}x{WINDOW_SIZE[1]}',
           '-framerate', '30', '-i', 'pipe:0', '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
           '-crf', '18', '-threads', '2', '-movflags', '+faststart', str(target)]
    with subprocess.Popen(cmd, stdin=subprocess.PIPE) as encoder:
        for slow in (False, True):
            for step in range(0, length, 1 if slow else 2):
                encoder.stdin.write(view(source, step, slow).tobytes())
        encoder.stdin.close()
        if encoder.wait() != 0:
            raise RuntimeError('ffmpeg could not encode the true capture')
    view(source, 72, False).save(destination / 'shield-walk-compared-frame.webp', quality=95)
    report = {'statistics': inspections, 'traces': traces,
              'film_1x_frames': len(range(0, length, 2)), 'film_half_speed_frames': length}
    (destination / 'shield-walk-trace.json').write_text(json.dumps(report, separators=(',', ':')) + '\n')
    print(json.dumps(inspections, indent=2))


if __name__ == '__main__':
    main(Path(sys.argv[1]), Path(sys.argv[2]))
