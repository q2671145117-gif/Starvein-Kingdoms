"""Repack the approved three mining strips and loaded portraits for Godot. Offline only."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

PROJECT = Path(__file__).resolve().parents[2]
FORGE = PROJECT / ".agents/skills/generate2dsprite/scripts"
SPRITE_GEN = PROJECT / ".agents/sprite-gen/offline.py"
sys.path.insert(0, str(FORGE))
from export_engine import spriteframes_text
from forge_matte import unmix

CELL = 256
FOOT = (112, 234)
CARRY_SIZE = 384
CARRY_FOOT = (192, 357)
# Original-pixel stance centers, fitted to the feet (not the varying weapon/FX extent).
# All strips have eight poses in reading order. Contacts are visual-only, zero-based.
ART = {
    "knight": dict(strip="星晶矿工挥镐动画序列", carry="星晶矿工推车运晶",
                   feet=[131, 394, 660, 930, 1169, 1436, 1740, 2024],
                   y=[546]*8, scale=.54, cuts=[280, 552, 789, 1066, 1345, 1635, 1906],
                   touch=(5, 1544, 453), carry_foot=(647, 1176), shadow=(221, 208, 215)),
    "magic": dict(strip="魔法水晶采集动画序列", carry="精灵法师推车运水晶",
                  feet=[149, 403, 661, 926, 1193, 1474, 1748, 2043],
                  y=[529]*8, scale=.63, cuts=[261, 530, 796, 1038, 1348, 1614, 1885],
                  touch=(5, 1572, 399), carry_foot=(624, 1167), shadow=(213, 194, 208)),
    "legendary": dict(strip="星晶灵兽采矿动画帧序列", carry="星辉晶驮兽角色图标",
                      feet=[158, 424, 693, 961, 1231, 1523, 1794, 2061],
                      y=[506, 506, 505, 505, 505, 506, 506, 506], scale=.64,
                      cuts=[265, 541, 804, 1082, 1371, 1636, 1901],
                      touch=(4, 1321, 469), carry_foot=(625, 1155), shadow=(213, 192, 216)),
}


def erase_painted_shadow(rgb, shade, low_y):
    """Separate the known local pink shadow ramp from boots, wheels, hooves and blue glows."""
    a = rgb[low_y:].astype(np.float32)
    bg = np.array([254, 254, 254], np.float32)
    color = np.asarray(shade, np.float32) - bg
    strength = np.sum((a-bg)*color, axis=2) / np.dot(color, color)
    ramp = bg + np.clip(strength, 0, 1.18)[:, :, None] * color
    residue = np.max(np.abs(a-ramp), axis=2)
    shadow = (residue < 9) & (strength < 1.25)
    # Preserve complex multicolour foreground contours below the shadow horizon.
    interior = nd.binary_fill_holes(nd.binary_closing(~shadow, iterations=1))
    near_foreground = nd.distance_transform_edt(~interior) <= 1.1
    result = rgb.copy()
    result[low_y:][shadow & ~near_foreground] = 254
    return result


# Enclosed paper spaces between tool/arm, basket handles and legs. An unseeded
# threshold would fill these with the same white as genuine fur and metal highlights.
PAPER_GAPS = {
    "knight": ([(463,363),(1261,403),(2093,502)],
               [(304,542),(614,861),(610,1044),(385,1067),(875,1126)]),
    "magic": ([(1529,390),(776,411),(1578,424)],
              [(1094,368),(838,463),(1110,466),(797,482),(1164,525),(795,637),(501,1074)]),
    "legendary": ([(63,334),(47,347),(33,384),(330,343),(603,351),(883,343),
                   (864,355),(1141,351),(1126,366),(1425,348),(1694,349),(1959,346)],
                  [(311,488),(535,505),(651,549),(800,1043),(501,1046),(659,1038)]),
}


def matte(rgb, gaps, bloom_region=None):
    # Seed the silhouette from non-white ink; fill pale enclosed fur, face highlights
    # and fabric, then unmix antialias and disconnected soft magic against paper white.
    deviation = np.maximum(254-rgb.astype(np.int16), 0).max(axis=2)
    seeds = deviation >= 22
    connected = nd.binary_closing(seeds, iterations=1)
    pale_outline = nd.binary_closing(deviation >= 9, iterations=2)
    interior = nd.binary_fill_holes(pale_outline)
    holes, count = nd.label(interior & ~pale_outline)
    centroids = nd.center_of_mass(holes > 0, holes, np.arange(1,count+1))
    for x,y in gaps:
        nearby = [(i+1) for i,(cy,cx) in enumerate(centroids)
                  if np.hypot(cx-x,cy-y) < 3]
        if nearby:
            interior[np.isin(holes,nearby)] = False
    depth = nd.distance_transform_edt(interior)
    outside = nd.distance_transform_edt(~connected)
    local_ink = nd.maximum_filter(deviation, size=7)
    edge = np.clip((deviation.astype(float)-4)/np.maximum(local_ink-4, 22), 0, 1)
    opaque = np.clip((depth-.7)/1.6, 0, 1)
    alpha = np.maximum(edge, opaque)
    alpha[((outside > 6) | (deviation <= 4)) & (depth <= .7)] = 0
    if bloom_region is not None:
        # This comet trail is painted on white paper next to the following pose.
        # Keep saturated crystal facets while removing the paper from its pale tail.
        yy, xx = bloom_region
        bloom = np.clip((deviation[yy,xx].astype(float)-4)/90, 0, 1)
        alpha[yy,xx] = np.minimum(alpha[yy,xx],bloom)
    alpha = np.rint(alpha*255).astype('uint8')
    return Image.fromarray(np.dstack((unmix(rgb, alpha, (254,254,254)), alpha)))


def owners(rgb, spec, age):
    ink = rgb.min(axis=2) < 225
    ids, count = nd.label(ink)
    sizes = np.bincount(ids.ravel())
    boxes = nd.find_objects(ids)
    bodies = sorted(np.flatnonzero(sizes[1:]>13000)+1,
                    key=lambda cid: boxes[cid-1][1].start)
    assert len(bodies) == 8
    lookup = np.zeros(count+1, np.uint8)
    for index, cid in enumerate(bodies):
        lookup[cid] = index+1
    strong = lookup[ids]
    nearest_body = nd.distance_transform_edt(strong==0, return_indices=True)
    distance, (ny, nx) = nearest_body
    for cid, box in enumerate(boxes, 1):
        if lookup[cid] or box is None:
            continue
        yy, xx = np.where(ids[box]==cid)
        yy += box[0].start
        xx += box[1].start
        closest = np.argmin(distance[yy, xx])
        y, x = yy[closest], xx[closest]
        # Four detached ascendant gems are cast by the fifth starbeast.
        if age == "legendary" and 1280 < xx.mean() < 1424 and yy.mean() < 357:
            lookup[cid] = 5
        elif distance[y, x] < 4:
            lookup[cid] = strong[ny[y, x], nx[y, x]]
        else:
            lookup[cid] = 1+np.searchsorted(spec["cuts"], xx.mean())
    iy, ix = nd.distance_transform_edt(~ink, return_distances=False, return_indices=True)
    return lookup[ids[iy, ix]]


def place(image, src_foot, dst_foot, size, scale):
    # Premultiplied filtering keeps the soft alpha border clean when sampled in battle.
    box = image.getbbox()
    nonempty = image.crop(box)
    wh = tuple(round(v*scale) for v in nonempty.size)
    pixels = np.array(nonempty.convert("RGBa").resize(wh, Image.Resampling.LANCZOS).convert("RGBA"))
    pixels[pixels[...,3] == 0] = 0
    scaled = Image.fromarray(pixels)
    at = tuple(round(dst_foot[i]+(box[i]-src_foot[i])*scale) for i in (0,1))
    if min(at)<0 or any(at[i]+wh[i]>size for i in (0,1)):
        raise ValueError(f"Trimmed frame: {at} + {wh}, canvas {size}")
    result = Image.new("RGBA", (size,size))
    result.paste(scaled, at)
    return result


def sprite_gen(operation, *flags):
    subprocess.run([sys.executable, "-I", str(SPRITE_GEN), operation, *map(str,flags)], check=True,
                   stdout=subprocess.DEVNULL)


def export_frames(frames, age, out, review, work):
    strip = Image.new("RGBA", (8*CELL, CELL))
    for i, frame in enumerate(frames):
        strip.paste(frame, (i*CELL, 0))
    src = work/"registered.png"
    strip.save(src)
    run = work/"curation"
    sprite_gen("unpack-atlas","--atlas",src,"--grid","8x1","--states","collect","--out-dir",run)
    for frame in sorted(run.rglob("frame-*.png")):
        shutil.copyfile(frame, frame.with_suffix(".plain.png"))
    (run/"curation.json").write_text(json.dumps({"kind":"sprite-gen-curation","version":1,
                                                  "states":{},"pixel_unfake":False}))
    published = work/"mining.png"
    manifest = work/"manifest.json"
    sprite_gen("compose-atlas","--run-dir",run,"--atlas",published,"--manifest",manifest)
    data = json.loads(manifest.read_text())
    assert data["frame_variant"] == "plain"
    atlas = Image.open(published).convert("RGBA")
    if atlas.size != strip.size or not np.array_equal(np.asarray(atlas),np.asarray(strip)):
        raise ValueError(f"HD atlas pixels differ from curated input: {atlas.size} versus {strip.size}, delta {np.abs(np.asarray(strip).astype(np.int16)-np.asarray(atlas)).max()}")
    atlas.save(out/"mining.png", optimize=True)
    ids = [f"Pose_{i}" for i in range(len(frames))]
    regions = [(node, "Strip", (i*CELL,0,CELL,CELL)) for i,node in enumerate(ids)]
    animation = dict(name="collect", loop=True, speed=8.0,
                     frames=[(f'SubResource("{node}")',1.0) for node in ids])
    tres = spriteframes_text([("Strip", f"res://assets/art/collectors/{age}/mining.png")],
                             regions,[animation])
    (out/"mining.tres").write_text(tres, encoding="utf-8")
    sprite_gen("inspect-motion", "--source", manifest,"--state","collect","--fps",8,
               "--anchor-x",FOOT[0],"--anchor-y",FOOT[1],"--facing","right",
               "--contacts", "0:2,5:7" if age == "legendary" else "0:7",
               "--foot-box", "57,220,43,20" if age == "legendary" else "73,220,36,20",
               "--out",review/f"{age}-motion.json")


def build(age, source, out, review, tmp):
    spec=ART[age]
    src=np.asarray(Image.open(source/(spec["strip"]+".png")).convert("RGB"))
    owner=owners(src, spec, age)
    cleaned=src
    if age == "legendary":
        cleaned=erase_painted_shadow(src,(196,169,201),487)
        # Channel ratios in the shadow change beneath the strong emitted blue light.
        cleaned[:,805:1370]=erase_painted_shadow(src[:,805:1370],(193,173,216),489)
    bloom_region = np.s_[262:349,1352:1425] if age == "legendary" else None
    rgba = np.array(matte(cleaned, PAPER_GAPS[age][0],bloom_region))
    frames=[]
    for i in range(8):
        pixels=rgba.copy()
        pixels[owner!=i+1]=0
        frames.append(place(Image.fromarray(pixels), (spec["feet"][i],spec["y"][i]), FOOT,CELL,spec["scale"]))
    export_frames(frames,age,out,review,tmp)
    portrait=np.asarray(Image.open(source/(spec["carry"]+".png")).convert("RGB"))
    cleaned=erase_painted_shadow(portrait,spec["shadow"],1078)
    cut=matte(cleaned, PAPER_GAPS[age][1])
    carry_foot=spec["carry_foot"]
    x0,y0,x1,y1=cut.getbbox()
    sx=CARRY_FOOT[0]/max(carry_foot[0]-x0,x1-carry_foot[0])
    sy=CARRY_FOOT[1]/(carry_foot[1]-y0)
    carry=place(cut,carry_foot,CARRY_FOOT,CARRY_SIZE,min(sx,sy)*.965)
    carry.save(out/"transport.png", optimize=True)
    # Neutral warm and cool terrain colours reveal white fringe and any surviving ground shadow.
    qa=Image.new("RGB",(4*CELL,2*CELL+192),(108,129,118))
    for i,img in enumerate(frames):
        x=(i%4)*CELL
        y=(i//4)*CELL
        bg=Image.new("RGB",img.size,(108,129,118) if i%2 else (81,90,108))
        bg.paste(img,mask=img.getchannel("A"))
        qa.paste(bg,(x,y))
    small=carry.resize((192,192),Image.Resampling.LANCZOS)
    qa.paste(small,(0,2*CELL),small)
    i,x,y=spec["touch"]
    focus=(FOOT[0]+(x-spec["feet"][i])*spec["scale"],FOOT[1]+(y-spec["y"][i])*spec["scale"])
    ImageDraw.Draw(qa).text((210,2*CELL+72),f"{age} | ground {FOOT} | contact frame {i+1}: {focus[0]:.1f}, {focus[1]:.1f}", fill="white")
    qa.save(review/f"{age}-registered-poses.jpg", quality=94)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source",type=Path,default=PROJECT/"art_sources/collectors/approved_work_and_transport")
    parser.add_argument("--runtime",type=Path,default=PROJECT/"assets/art/collectors")
    parser.add_argument("--review",type=Path,required=True)
    parser.add_argument("--age",choices=ART,action="append")
    args=parser.parse_args()
    args.review.mkdir(parents=True,exist_ok=True)
    for age in args.age or ART:
        output=args.runtime/age
        output.mkdir(parents=True,exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="starvein-approved-poses-") as tmp:
            build(age,args.source,output,args.review,Path(tmp))
