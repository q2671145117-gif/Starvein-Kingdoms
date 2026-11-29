"""Package native captures into fixed-view battle movies and six-step review sheets."""
import argparse
import csv
from pathlib import Path
import shutil
import subprocess
import os

from PIL import Image, ImageDraw, ImageFont


SCENES = {
    "templar": ("圣谕骑士", ("idle","stride","hold","impact","shield","shield-trail")),
    "frost_giant": ("永冻泰坦", ("idle","stride","hold","frost","impact-trail","recovery")),
    "wyvern": ("苍穹翼龙", ("idle","stride","charged","hold","dive-hit","dive-hit-trail")),
    "sky_warrior": ("神谕天卫", ("idle","stride","hold","anti-air","impact-trail","recovery")),
    "thunder_giant": ("雷霆泰坦", ("idle","stride","hold","two-hops","chain-trail","recovery")),
    "phoenix": ("曜日神凰", ("stride","impact","hurt","new-life-trail","reborn-hit","final-departure")),
    "star_cannon": ("天穹裁决者", ("idle","stride","hold","gate","siege","siege-trail")),
    "dragon_king": ("太古龙神", ("idle","stride","breath","breath-trail","impact","recovery")),
    "star_queen": ("永恒星神", ("idle","blessing","heal-trail","stride","impact","recovery")),
    "dragon_breath": ("扇形龙息", ("idle","three-victims","breath-trail","hold","impact","recovery")),
    "mixed": ("两军传奇会战", ("idle","breath-trail","heal-trail","impact-trail","melee","late-engagement")),
}
CAPTION = {
    "idle":"待机","stride":"行进","hold":"蓄力","impact":"普通攻击命中","impact-trail":"命中余势",
    "hurt":"受击","recovery":"收势","shield":"自护盾生效","shield-trail":"屏障余辉",
    "frost":"冻击生效","charged":"完成俯冲距离","dive-hit":"俯冲命中","dive-hit-trail":"气流余迹",
    "anti-air":"对空命中","two-hops":"依次跳至两敌","chain-trail":"分支雷光","new-life-trail":"涅槃重生",
    "reborn-hit":"新生后再次命中","final-departure":"最终退场","gate":"普通攻城","siege":"攻城蓄能命中",
    "siege-trail":"攻城余光","breath":"释放龙息","breath-trail":"龙息余光","blessing":"星辰祝福",
    "heal-trail":"友军恢复及护盾","three-victims":"扇形命中三敌","melee":"军团交战","late-engagement":"持续作战",
}
PAIRED = {"impact","frost","impact-trail","anti-air","breath","breath-trail","two-hops","chain-trail","dive-hit",
          "dive-hit-trail","gate","siege","siege-trail","heal-trail","blessing","reborn-hit","three-victims"}


def crop_region(scene, row, unit, moment):
    if unit == "mixed":
        return scene.crop((615, 278, 1315, 605))
    x,y = float(row["subject_x"]),float(row["subject_y"])
    tx,ty = float(row["target_x"]),float(row["target_y"])
    wide = unit in ("dragon_king","dragon_breath","phoenix","wyvern","star_cannon")
    margin = 145 if wide else 92
    if moment in PAIRED:
        left,right = min(x,tx) - margin,max(x,tx) + margin
        top,bottom = min(y,ty) - 173,max(y,ty) + 34
        if unit == "star_queen":
            bottom += 45
    else:
        left,right,top,bottom = x - (150 if wide else 112),x + (150 if wide else 112),y - 186,y + 35
    return scene.crop(tuple(round(v) for v in (left,top,right,bottom)))


def encode(src, out, expected):
    subprocess.run(["ffmpeg","-v","error","-y","-framerate","30","-i",str(src),
                    "-c:v","libx264","-crf","16","-preset","medium","-threads","2",
                    "-pix_fmt","yuv420p","-movflags","+faststart",str(out)],check=True)
    validate(out, expected)


def validate(out, expected):
    frames = subprocess.check_output(["ffprobe","-v","error","-count_frames","-select_streams","v:0",
                                     "-show_entries","stream=nb_read_frames","-of","csv=p=0",str(out)],text=True)
    if int(frames.strip()) != expected:
        raise ValueError(f"{out}: expected {expected}, decoded {frames.strip()}")


def pack(src, out, key, font):
    title,moments = SCENES[key]
    folder = src / key
    encode(folder / "%04d.jpg",out / f"{key}.mp4",len(list(folder.glob("[0-9][0-9][0-9][0-9].jpg"))))
    with (folder / "keyframes.tsv").open(encoding="utf8") as f:
        rows = {row["label"]:row for row in csv.DictReader(f,delimiter="\t")}
    cell_w,cell_h,band = 388,250,37
    board = Image.new("RGB",(3*cell_w,2*(cell_h+band)),"#eeebe4")
    pen = ImageDraw.Draw(board)
    for i,moment in enumerate(moments):
        row = rows[moment]
        step = int(row["step"])
        with Image.open(folder/f"{step:04d}-{moment}.webp") as image:
            if image.size != (1920,1080):
                raise ValueError(f"Non-native capture {image.size}")
            if key == "mixed" and moment == "melee":
                image.save(out/"mixed-full.webp",quality=95,method=4)
            region = crop_region(image,row,key,moment)
        scale=min(cell_w/region.width,cell_h/region.height)
        view=region.resize((round(region.width*scale),round(region.height*scale)),Image.Resampling.LANCZOS)
        x,y=cell_w*(i%3),(cell_h+band)*(i//3)
        board.paste(view,(x+(cell_w-view.width)//2,y+(cell_h-view.height)//2))
        pen.text((x+8,y+cell_h+1),f"{title} · {CAPTION[moment]} / {step}",font=font,fill="#22344a")
    board.save(out/f"{key}-frames.webp",lossless=True,method=4)
    for suffix in ("events","keyframes"):
        shutil.copyfile(folder/f"{suffix}.tsv",out/f"{key}-{suffix}.tsv")


def pack_departures(src,out,font):
    actors=[key for key in SCENES if key not in ["mixed","dragon_breath"]]
    cmd=["ffmpeg","-v","error","-y","-f","rawvideo","-pixel_format","rgb24","-video_size",
         "1080x690","-framerate","30","-i","-","-c:v","libx264","-crf","16","-threads","2",
         "-pix_fmt","yuv420p","-movflags","+faststart",str(out/"red-departures.mp4")]
    proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    for i in range(34):
        sheet=Image.new("RGB",(1080,690),"#eeebe4")
        draw=ImageDraw.Draw(sheet)
        for j,key in enumerate(actors):
            x,y=(j%3)*360,(j//3)*230
            at=int((src/key/"exit-steps.tsv").read_text())-29+i*2
            with Image.open(src/key/f"exit-{i:03d}.jpg") as view:
                if view.size!=(360,190): raise ValueError(view.size)
                sheet.paste(view,(x,y))
            draw.text((x+8,y+193),f"{SCENES[key][0]} · 第 {at} 步",font=font,fill="#22344a")
        proc.stdin.write(sheet.tobytes())
        if i==20: sheet.save(out/"red-departures.webp",lossless=True,method=4)
    proc.stdin.close()
    if proc.wait(): raise RuntimeError("ffmpeg failed")
    validate(out/"red-departures.mp4",34)
    with (out/"red-departures.tsv").open("w",encoding="utf8") as stream:
        stream.write("unit\tstep\ttime_s\tevent\thp_at_observation\tred_castle_hp\n")
        for key in actors:
            for line in (src/key/"exit-events.tsv").read_text().splitlines()[1:]:
                stream.write(key+"\t"+line+"\n")


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("scenes",nargs="*")
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    font=ImageFont.truetype(os.environ.get("CJK_FONT","/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),17)
    for key in args.scenes or SCENES:
        if key == "red-departures": pack_departures(args.source,args.output,font)
        else: pack(args.source,args.output,key,font)

    # Skill-only excerpts keep all intervening frames from their duel in order.
    for unit, first, last, dest in (
        ("star_queen","blessing","impact","star-blessing"),
        ("phoenix","new-life","final-departure","phoenix-rebirth"),
    ):
        if args.scenes and unit not in args.scenes: continue
        with (args.output / (unit + "-keyframes.tsv")).open() as f:
            steps = {r["label"]:int(r["step"]) for r in csv.DictReader(f,delimiter="\t")}
        start = max((steps[first] - 35) // 2,0)
        end = (steps[last] + 40) // 2
        clip = args.output / (dest+".mp4")
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(args.output/(unit+".mp4")),
                        "-vf",f"trim=start_frame={start}:end_frame={end},setpts=PTS-STARTPTS",
                        "-c:v","libx264","-crf","15","-threads","2","-an","-pix_fmt","yuv420p",
                        "-movflags","+faststart",str(clip)],check=True)
        validate(clip,end-start)
