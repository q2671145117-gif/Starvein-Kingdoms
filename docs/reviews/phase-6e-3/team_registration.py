"""Audit the nine legacy silhouette, colour and contact pairs from actual Godot renders.

Usage: python team_registration.py /path/to/SV_IDENTITY_RAW /path/to/team-registration.tsv
"""
import csv
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent.parent/'phase-6e-1'))
from team_registration import compare

UNITS=("templar","frost_giant","wyvern","sky_warrior","thunder_giant",
       "phoenix","star_cannon","dragon_king","star_queen")

def contact_sheet(source,target):
    # Arrange two native renders per cell at their *same* registered foot scale.
    # The gameplay pixels themselves are those emitted by the Godot SubViewports.
    labels=("圣谕骑士","永冻泰坦","苍穹翼龙","神谕天卫","雷霆泰坦","曜日神凰",
            "天穹裁决者","太古龙神","永恒星神")
    sheet=Image.new("RGB",(1320,708),"#5b6c62")
    face=ImageFont.truetype(str(Path(__file__).resolve().parents[3]/"assets/fonts/interface.otf"),21)
    small=ImageFont.truetype(str(Path(__file__).resolve().parents[3]/"assets/fonts/interface.otf"),13)
    text=ImageDraw.Draw(sheet)
    for i,(unit,label) in enumerate(zip(UNITS,labels)):
        x,y=(i%3)*440,(i//3)*236
        text.rectangle((x+1,y+1,x+438,y+234),fill="#6d8175")
        for j,(side,pose) in enumerate((("blue","still"),("red","contact"))):
            img=Image.open(source/f"{unit}-{side}-{pose}.png").convert("RGBA")
            box=img.getchannel("A").getbbox()
            # Crop lateral whitespace only; preserve the captured actor baseline.
            sample=img.crop((box[0],0,box[2],img.height))
            # Wide flying wings may exceed a half-cell; keep the entire capture.
            if sample.width>205:
                ratio=205/sample.width
            else:
                ratio=1
            if j==0:
                other=Image.open(source/f"{unit}-red-contact.png").getchannel("A").getbbox()
                common=min(ratio,205/max(1,other[2]-other[0]))
            if common<1:
                sample=sample.resize((round(sample.width*common),round(sample.height*common)),Image.Resampling.LANCZOS)
            left=x+110+j*220-sample.width//2
            sheet.paste(sample,(left,y+14+round((img.height-sample.height)*0.76)),sample)
        text.text((x+11,y+4),label,font=face,fill="#fcf1cd")
        text.text((x+12,y+214),"蓝方设定图",font=small,fill="#e3f2f4")
        text.text((x+233,y+214),"红方出手",font=small,fill="#fff0e4")
    sheet.save(target,lossless=True,method=4)

def main():
    source,target=map(Path,sys.argv[1:3])
    found={p.name.removesuffix("-blue-still.png") for p in source.glob("*-blue-still.png")}
    if found!=set(UNITS):
        raise ValueError(f"Missing or extra original-art renders: {set(UNITS)^found}")
    with target.open("w",newline="") as f:
        out=csv.writer(f,delimiter="\t",lineterminator="\n")
        out.writerow(["unit","pose","source","mirror_iou","common_opaque_pixels",
                      "blue_to_red_pixels","pct_pixels_over_24_RGB","median_max_RGB_delta"])
        for unit in UNITS:
            for state in ("still","contact"):
                metrics=compare(*(source/f"{unit}-{team}-{state}.png" for team in ("blue","red")))
                out.writerow([unit,state,"formal_shared",*metrics])
                overlap,common,_,changed,median=metrics
                if common<1 or overlap<0.98 or median>2:
                    raise ValueError(f"Inspect mirror registration: {unit}, {state}, {metrics}")
                if state=="still" and changed>1:
                    raise ValueError(f"Shared source unexpectedly changed colour for {unit}")
    if len(sys.argv)==4:
        contact_sheet(source,Path(sys.argv[3]))

if __name__=="__main__":
    main()
