"""Encode the real 60 Hz Godot frames and verify matching combat. Inputs are capture.gd outputs."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
BASE_TEXT = ImageFont.truetype(FONT, 24)
SMALL_TEXT = ImageFont.truetype(FONT, 19)
SKY = "#EBF2F6"
DARK = "#152735"
GOLD = "#ECD197"
PANEL = (640, 380)
IDS = ("swordsman", "mage", "wyvern")
TITLES = {"swordsman": "剑士", "mage": "魔法师", "wyvern": "苍穹翼龙"}


def table(path: Path) -> dict:
    return json.loads((path / "trace.json").read_text())


def gait_readings(path: Path) -> dict:
    """Observe brown hair in *rendered* frames relative to the projected locomotion anchor.

    Grass is green; within the head region the hair is the only warm dark mass.
    Horizontal differences measure sudden head displacement independent of camera translation.
    """
    rows = table(path)["frames"]
    samples = []
    for row in rows[84:202]:
        tick, x, y = row[:3]
        if row[9] != "walk":
            continue
        with Image.open(path / f"{tick:04d}.jpg") as image:
            patch = np.asarray(image.crop((x-50, y-113, x+49, y-60))).astype(np.int16)
        r, g, b = patch.transpose(2, 0, 1)
        mask = (r > 65) & (r < 156) & (g < 100) & (r-g > 22) & (r-b > 21) & (g-b < 25)
        yy, xx = np.where(mask)
        if len(xx) < 450:
            raise ValueError(f"hair colour sample insufficient at tick {tick}: {len(xx)} pixels")
        samples.append([tick, round(float(xx.mean()-50), 3), round(float(yy.mean()-113), 3), len(xx)])
    differences = np.diff(np.asarray(samples)[:, 1])
    world_dx = np.diff(np.array([rows[r[0]][1] + r[1] for r in samples]))
    return {"max_abs_local_dx_px":round(float(max(abs(differences))),3),
            "p95_abs_local_dx_px":round(float(np.percentile(abs(differences),95)),3),
            "world_backsteps_over_1px":int((world_dx < -1).sum()),
            "worst_local_pair":samples[int(np.argmax(abs(differences)))][0],
            "signed_world_min_dx_px":round(float(min(world_dx)),3),
            "samples_tick_local_x_local_y_count":samples}


def encoder(path: Path, size: tuple[int,int], hz=60):
    return subprocess.Popen(["ffmpeg","-hide_banner","-loglevel","error","-y","-f","rawvideo",
        "-s",f"{size[0]}x{size[1]}","-pix_fmt","rgb24","-framerate",str(hz),"-i","-",
        "-c:v","libx264","-preset","veryfast","-crf","19","-pix_fmt","yuv420p",
        "-threads","2","-movflags","+faststart","-an",str(path)], stdin=subprocess.PIPE)


def picture(path:Path,tick:int, trace:dict, view:str) -> Image.Image:
    row=trace["frames"][tick]
    x,y=row[1:3]
    with Image.open(path / f"{tick:04d}.jpg") as full:
        if view=="field":
            return full.resize((640,360),Image.Resampling.LANCZOS)
        offset=(-102 if trace["side"]==0 else -213) if view=="spell" else -160
        left=max(0,min(1920-320,x+offset))
        top=min(1080-190,max(0,y-147))
        return full.crop((left,top,left+320,top+190)).resize(PANEL,Image.Resampling.LANCZOS)


def comparison(path:Path, dirs:list[Path], traces:list[dict], segments, labels:list[str], view="body", caption=""):
    size=(1280,510)
    ff=encoder(path,size)
    try:
        for title, first, last, duplicate in segments:
            for tick in range(first,last+1):
                out=Image.new("RGB",size,DARK)
                draw=ImageDraw.Draw(out)
                draw.text((16,8),title,font=BASE_TEXT,fill=GOLD)
                draw.text((16,48),labels[0],font=SMALL_TEXT,fill=SKY)
                draw.text((656,48),labels[1],font=SMALL_TEXT,fill=SKY)
                for i,d in enumerate(dirs):
                    out.paste(picture(d,tick,traces[i],view),(640*i,87))
                draw.text((16,471),f"t = {tick/60:.2f} s   ·   {tick} / 60 Hz      {caption}",
                          font=SMALL_TEXT,fill=SKY)
                buffer=out.tobytes()
                for _ in range(duplicate):
                    ff.stdin.write(buffer)
    finally:
        ff.stdin.close()
    if ff.wait():
        raise RuntimeError(f"Encoding failed: {path}")


def contact_sheet(unit: str,path:Path,trace:dict,dst:Path,second=False):
    hits=[e[0] for e in trace["events"] if e[1]=="enemy_damage"]
    actual=hits[1 if second else 0]
    ticks=[actual+d for d in (-12,-6,-2,0,2,5,10,17,24)]
    out=Image.new("RGB",(3*320,3*213),DARK)
    draw=ImageDraw.Draw(out)
    for i,tick in enumerate(ticks):
        left,top=(i%3)*320,(i//3)*213
        snap=picture(path,tick,trace,"spell").resize((320,190),Image.Resampling.LANCZOS)
        out.paste(snap,(left,top))
        draw.text((left+6,top+189),f"{tick}   ·   {(tick-actual)/60:+.2f} s",font=SMALL_TEXT,fill=GOLD if tick==actual else SKY)
    out.save(dst,"WEBP",quality=94,method=5)


def full_clip(path:Path,directory:Path,first:int,last:int):
    subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-y","-framerate","60",
        "-start_number",str(first),"-i",str(directory/"%04d.jpg"),"-frames:v",str(last-first+1),
        "-c:v","libx264","-preset","veryfast","-crf","21","-threads","2","-pix_fmt","yuv420p",
        "-movflags","+faststart","-an",str(path)],check=True)


def event_tick(q, name, n=0):
    return [r[0] for r in q["events"] if r[1]==name][n]


def stable_footage(q):
    return [[r[i] for i in (0,3,4,5,6,7,8,11,12,13,14)] for r in q["frames"]]


def bench(roots:list[Path]) -> dict:
    sets=[json.loads((r/"profile.json").read_text()) for r in roots]
    assert all(s['window']==[1920,1080] and s['initially_deployed']==18 and
               s['warmup_frames']==90 and len(s['frame_interval_us'])==180 for s in sets)
    assert all(sets[0]['models_alive']==s['models_alive'] for s in sets)
    def metrics(ordered):
        v=np.concatenate([sets[i]['frame_interval_us'] for i in ordered])/1000
        return {"mean_ms":round(float(np.mean(v)),2), "median_ms":round(float(np.median(v)),2),
                "p95_ms":round(float(np.percentile(v,95)),2),"p99_ms":round(float(np.percentile(v,99)),2),
                "max_ms":round(float(max(v)),2),"frames_over_33_33_ms":int((v>1000/30).sum())}
    return {"runs":sets,"order":["base","candidate","candidate","base"],
            "baseline":metrics([0,3]),"candidate":metrics([1,2]),"each":[metrics([i]) for i in range(4)]}


def produce(work:Path,out:Path,units):
    for unit in units:
        b,a,r=[work/variant/unit for variant in ("before","after","red")]
        qt,qa,qr=map(table,[b,a,r])
        assert qt['events']==qa['events'] and stable_footage(qt)==stable_footage(qa), f"{unit}: model differs"
        base_red=table(work/"before-red"/unit)
        assert base_red["events"]==qr["events"] and stable_footage(base_red)==stable_footage(qr), f"{unit}: red model differs"
        first=event_tick(qa,"windup")
        hit=event_tick(qa,"enemy_damage")
        if unit=="swordsman":
            # Run the complete uninterrupted approach through its last full cycle.
            walks=[v for v in qa["frames"] if v[0]<first and v[3]]
            low,high=walks[0][0],walks[-1][0]
            complete=sum(v[10]>w[10]+0.5 for v,w in zip(walks, walks[1:]))
            assert complete>=3,complete
            plan=[(f"剑士连续步行  ·  原速 1×",low,high,1),
                  (f"同一段步行  ·  慢放 0.5×",low,high,2)]
            comparison(out/"swordsman-gait.mp4",[b,a],[qt,qa],plan,
                       ["此前候选","本轮候选"],caption=f"本轮连续完成 {complete} 个步态周期")
            comparison(out/"swordsman-fight.mp4",[b,a],[qt,qa],
                       [("剑士  ·  行走、停步、出剑与收势  ·  原速",max(21,first-80),len(qa["frames"])-1,1)],
                       ["此前候选","本轮候选"],caption="真实对战 · 连续镜头")
            left,right=gait_readings(b),gait_readings(a)
            (out/"gait-measurements.json").write_text(json.dumps(
                {"unbroken_ticks":[low,high],"completed_cycles":complete,"baseline":left,"candidate":right},
                indent=2)+"\n")
        else:
            last_hit=event_tick(qa,"enemy_damage",1 if unit=="wyvern" else 0)
            name="月辉施法" if unit=="mage" else "苍风吐息"
            contact_sheet(unit,a,qa,out/(unit+"-contact.webp"))
            if unit=="wyvern":
                contact_sheet(unit,a,qa,out/"wyvern-ordinary-contact.webp",second=True)
            plan=[(f"{TITLES[unit]}  ·  {name}  ·  原速",first-20,min(last_hit+50,len(qa["frames"])-1),1),
                  (f"第一次释放及命中  ·  同帧慢放 0.5×",hit-22,hit+25,2)]
            comparison(out/(unit+"-attack.mp4"),[a,r],[qa,qr],plan,
                       ["蓝方镜头","红方镜头"],"spell","红蓝独立实录 · 双侧敌人均可见")
        full_clip(out/(unit+"-field.mp4"),a,max(21,first-(145 if unit=="swordsman" else 35)),len(qa["frames"])-1)
        red_checks={"hits":[e for e in qr["events"] if e[1] in ("impact","enemy_damage")]}
        red_checks["successful_impacts"]=sum(e[1]=="impact" and e[2][1] for e in qr["events"])
        (out/(unit+"-events.json")).write_text(json.dumps({"columns":qa["columns"],
            "baseline_matches_candidate":{"all_combat_events":True,"position_facing_hp_attack_and_movement_each_tick":True,
                                          "blue_compared_ticks":len(qa["frames"]),"red_compared_ticks":len(qr["frames"])},"blue":qa['events'],
            "red":qr['events'],"red_summary":red_checks},indent=2)+"\n")

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("scratch",type=Path)
    ap.add_argument("output",type=Path)
    ap.add_argument("--unit",choices=IDS)
    ap.add_argument("--profile",action="store_true")
    a=ap.parse_args()
    a.output.mkdir(parents=True,exist_ok=True)
    if a.profile:
        data=bench([a.scratch/("run"+str(i+1)) for i in range(4)])
        (a.output/"battle-profile.json").write_text(json.dumps(data,separators=(",",":"))+"\n")
    else:
        produce(a.scratch,a.output,[a.unit] if a.unit else IDS)
