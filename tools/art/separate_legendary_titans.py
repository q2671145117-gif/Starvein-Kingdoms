"""Separate approved source ink for the holy blade and the terrestrial titan arms."""
from pathlib import Path
import sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, distance_transform_edt
from prepare_magic_terra import mask, register

ROOT = Path(__file__).resolve().parents[2]
# Anatomical masks follow the contours on the actual shipped, foot-registered paintings.
CUTS = {
    "templar": [[(130,327),(137,324),(146,323),(155,325),(163,328),(169,336),
                 (169,348),(164,355),(170,359),(181,360),(186,365),(185,375),
                 (175,382),(172,383),(166,376),(153,377),(118,505),(109,517),
                 (99,518),(97,504),(119,375),(111,376),(106,374),(102,368),
                 (105,360),(113,355),(119,354),(125,355),(131,351),(128,344)]],
    "frost_giant": [
        [(4,239),(23,212),(35,210),(54,223),(59,236),(72,228),(85,226),
         (108,234),(119,246),(143,248),(153,266),(157,279),(153,291),(159,312),
         (155,323),(162,337),(170,356),(165,374),(150,391),(149,403),
         (143,414),(122,428),(83,440),(39,427),(8,388),(-1,318)],
        [(372,307),(378,288),(386,279),(400,274),(418,280),(429,280),(453,281),
         (458,261),(472,244),(486,250),(520,285),(521,443),(430,457),(398,436),
         (384,408),(389,389),(383,374),(381,362),(387,345),(379,338)]],
    "thunder_giant": [
        [(-1,189),(19,178),(33,179),(44,194),(49,206),(56,213),(76,216),
         (95,224),(107,238),(115,250),(115,262),(112,279),(119,282),(125,274),
         (130,273),(131,288),(128,301),(123,310),(118,315),(121,323),(118,350),
         (107,368),(91,381),(78,408),(28,412),(-2,378)],
        [(294,256),(301,246),(321,241),(328,240),(330,234),(335,229),
         (348,233),(359,241),(366,255),(364,268),(372,272),(377,263),(374,256),
         (382,253),(400,252),(409,258),(408,266),(400,276),(406,279),(416,276),
         (428,282),(430,343),(394,369),(353,363),(326,347),(324,337),(315,335),
         (306,322),(299,311),(296,295),(291,282)]],
}
BOUNDS = {"templar":(7,7,463,515),"frost_giant":(44,8,464,480),"thunder_giant":(30,8,374,514)}
MARKS={"templar":(113,356,180,385),"frost_giant":(310,212,365,287),"thunder_giant":(168,123,332,236)}
FX={"lightning":(0,0,659,490),"fork":(663,0,1001,490),"star":(1024,0,1536,505),
    "blade_light":(0,517,517,1024),"frost_bloom":(522,517,1005,1024),"shelter":(1009,508,1536,1024)}

def cropped_ink(image, rect, outline):
    cut=np.asarray(image.crop(rect)).copy()
    alpha=mask((cut.shape[1],cut.shape[0]),outline)
    cut[:,:,3]=np.rint(cut[:,:,3].astype(float)*alpha/255)
    return Image.fromarray(cut)


def split(unit):
    folder=ROOT/'assets/art/units'/unit/'titan'
    folder.mkdir(parents=True,exist_ok=True)
    source=Image.open(folder.parent/'formal.png').convert('RGBA')
    pixels=np.asarray(source).copy()
    masks=[mask(source.size,c).copy() for c in CUTS[unit]]
    obscured=binary_dilation(np.maximum.reduce(masks)>33,iterations=2)
    cleaner=Image.open(ROOT/'art_sources'/unit/'phase6e3/occlusion.png').convert('RGBA')
    patch=register(pixels,obscured,cleaner,BOUNDS[unit])
    cov=np.clip(distance_transform_edt(obscured)/1.6,0,1)[:,:,None]
    body=np.asarray(np.rint(pixels*(1-cov)+patch*cov),dtype=np.uint8)
    layers=[Image.fromarray(body)]
    for alpha in masks:
        part=pixels.copy()
        part[:,:,3]=np.rint(pixels[:,:,3].astype(float)*alpha/255)
        layers.append(Image.fromarray(part))
    w,h=source.size
    atlas=Image.new('RGBA',(2*w+16,h if unit=='templar' else 2*h+16))
    for i,img in enumerate(layers):
        atlas.paste(img,((w+16)*(i%2),(h+16)*(i//2)))
    atlas.save(folder/'plates.png',optimize=True)
    mark=source.crop(MARKS[unit])
    rgb=np.array(mark,dtype=float)
    if unit=='templar':
        mx=np.asarray(masks[0])[356:385,113:180]/255
        light=np.clip((rgb[:,:,0]-rgb[:,:,2]-4)/20,0,1)*mx
    else:
        light=np.clip((rgb[:,:,2]-rgb[:,:,0]-18)/40,0,1)
    rgb[:,:,3]*=light
    Image.fromarray(np.uint8(np.rint(rgb))).save(folder/'core.png',optimize=True)
    if unit=='frost_giant':
        cropped_ink(source,(146,8,205,109),[(1,59),(15,23),(52,0),(58,77),(30,100),(8,83)]).save(folder/'crown_ice.png')
    if unit=='thunder_giant':
        cropped_ink(source,(270,97,317,139),[(0,2),(20,8),(39,15),(46,28),(34,40),(14,41),(22,25),(12,17)]).save(folder/'arc_chip.png')

def effects():
    (ROOT/"assets/art/vfx/legendary_titans").mkdir(parents=True,exist_ok=True)
    master=Image.open(ROOT/'art_sources/vfx/legendary_titans/master.png').convert('RGBA')
    for name,rect in FX.items():
        crop=master.crop(rect)
        box=crop.getchannel('A').point(lambda a:255 if a>=4 else 0).getbbox()
        x,y,r,b=box
        cut=crop.crop((max(0,x-5),max(0,y-5),min(crop.width,r+5),min(crop.height,b+5)))
        cut.thumbnail((390,310),Image.Resampling.LANCZOS)
        cut.save(ROOT/'assets/art/vfx/legendary_titans'/(name+'.png'),optimize=True)

if __name__=='__main__':
    for unit in CUTS: split(unit)
    effects()
