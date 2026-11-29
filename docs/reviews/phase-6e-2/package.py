"""Package native captures into fixed-view battle movies and six-step review sheets."""
import argparse
import csv
from pathlib import Path
import shutil
import subprocess
import os

from PIL import Image, ImageDraw, ImageFont


SCENES = {
    "magic_swordsman": ("魔剑士", ("idle", "stride", "hold", "impact", "cleave", "cleave-trail")),
    "golem": ("岩石巨怪", ("idle", "stride", "hurt", "hold", "siege", "recovery")),
    "frost_mage": ("冰霜术士", ("idle", "stride", "hold", "frost", "impact-trail", "recovery")),
    "griffin": ("狮鹫", ("idle", "stride", "windup", "hold", "impact", "recovery")),
    "priest": ("精灵祭司", ("idle", "stride", "windup", "hold", "heal", "heal-trail")),
    "fire_spirit": ("火焰精灵", ("idle", "stride", "hold", "splash-burn", "impact-trail", "burn-tick")),
    "archmage": ("大魔导师", ("stride", "hold", "impact", "storm-trail", "shield", "barrier-trail")),
    "elf_queen": ("精灵女王", ("stride", "hold", "impact", "ward-trail", "heal", "blessing-trail")),
    "mixed": ("双方法术军团", ("idle", "storm-trail", "ward-trail", "impact-trail", "melee", "late-engagement")),
}
CAPTION = {
    "idle":"待机", "stride":"前进", "hurt":"承伤", "windup":"起手", "hold":"蓄力", "impact":"命中",
    "impact-trail":"命中余势", "recovery":"收势", "cleave":"第四次有效攻击", "cleave-trail":"魔刃横扫",
    "siege":"城门受击", "frost":"冰霜命中", "heal":"生命回复", "heal-trail":"治疗余光",
    "splash-burn":"双目标点燃", "burn-tick":"持续灼烧", "storm-trail":"奥术风暴",
    "melee":"前后排交战", "late-engagement":"持续作战",
    "shield":"奥术屏障", "barrier-trail":"屏障余辉", "ward-trail":"守护减伤", "blessing-trail":"森林祝福",
}
PAIRED = {"impact","frost","impact-trail","cleave","cleave-trail","siege","heal","heal-trail",
          "splash-burn","burn-tick","storm-trail","ward-trail","blessing-trail"}


def crop_region(scene, row, unit, moment):
    if unit == "mixed":
        return scene.crop((615, 278, 1315, 605))
    x,y = float(row["subject_x"]),float(row["subject_y"])
    tx,ty = float(row["target_x"]),float(row["target_y"])
    if moment in PAIRED:
        left,right = min(x,tx) - 84,max(x,tx) + 84
        top,bottom = min(y,ty) - 163,max(y,ty) + 26
        if unit == "elf_queen":
            bottom += 45
    else:
        left,right,top,bottom = x - 93,x + 93,y - 160,y + 27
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
            if key == "mixed" and moment == "ward-trail":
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
    actors=[key for key in SCENES if key != "mixed"]
    cmd=["ffmpeg","-v","error","-y","-f","rawvideo","-pixel_format","rgb24","-video_size",
         "1440x460","-framerate","30","-i","-","-c:v","libx264","-crf","16","-threads","2",
         "-pix_fmt","yuv420p","-movflags","+faststart",str(out/"red-departures.mp4")]
    proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    for i in range(34):
        sheet=Image.new("RGB",(1440,460),"#eeebe4")
        draw=ImageDraw.Draw(sheet)
        for j,key in enumerate(actors):
            x,y=(j%4)*360,(j//4)*230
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
