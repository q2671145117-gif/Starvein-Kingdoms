"""Register the ten approved painted exposures on a common head/torso axis.

Run from anywhere with local Pillow, NumPy and SciPy. Head, grasp and boot
landmarks use the existing 444 px drawing coordinate system. The upper
silhouette is translated intact. Only sleeve and leg contact corrections
are feathered, with the fist and the sole themselves rigid.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

PROJECT = Path(__file__).resolve().parents[3]
DEST = PROJECT / "assets/art/units/swordsman/painted_motion"
# Cel, leading sole, sword fist, crown of head (centroid of top 70 atlas pixels).
POSES = [
    (8,(271,434),(320,264),(221.5,86.7)), (9,(246,430),(321,269),(224.7,88.5)),
    (23,(205,426),(324,258),(226.8,88.0)), (10,(205,426),(324,258),(226.8,88.1)),
    (11,(148,425),(327,249),(227.6,88.3)), (12,(272,435),(326,251),(221.3,89.4)),
    (13,(250,426),(340,259),(228.3,91.5)), (24,(208,428),(333,245),(225.0,89.7)),
    (14,(208,428),(333,245),(225.0,90.0)), (15,(153,426),(335,239),(228.5,91.3)),
]
# The sections match the registered near/far crossing order in the master.
BREAKS = [0,4,6,8,12,16,20,22,24,28]
SCALE = 56/496 * 1.13 * 1.9575  # one full-size paint pixel in arena coordinates
PHASES = 32
CELL = 224
TILE = 222
Y, X = np.mgrid[:TILE, :TILE].astype(np.float32)*2 + 0.5


def smoothstep(start, end, value):
    f = np.clip((value-start)/(end-start), 0, 1)
    return f*f*(3-2*f)


def register(cel, index, pose):
    _, foot, grip, head = pose
    phase = index/PHASES
    beat = 2*math.pi*phase
    torso = np.array([227-head[0], 87-head[1] + 2.8*math.cos(2*beat)])
    # Measured forward displacement of the model during one 56-unit stride.
    ankle = np.array([211 + (.25 - phase % .5)*56/SCALE,429])-foot-torso
    socket = np.array([326+5*math.sin(beat-.5),258+5*math.cos(beat)])
    sleeve = socket-grip-torso
    def offset(x,y):
        boot = smoothstep(291,380,y) * (1-smoothstep(74,170,np.abs(x-foot[0])))
        fist = (1-smoothstep(32,87,np.abs(x-grip[0]))) * (1-smoothstep(26,67,np.abs(y-grip[1])))
        return (torso[0]+boot*ankle[0]+fist*sleeve[0],
                torso[1]+boot*ankle[1]+fist*sleeve[1])
    # Inverse sample the registered coordinates, premultiplied to retain
    # antialiased edges without mixing colour from under transparent pixels.
    x,y = X.copy(),Y.copy()
    for _ in range(10):
        dx,dy = offset(x,y)
        x,y = X-dx,Y-dy
    source = np.asarray(cel,dtype=np.float32)/255
    source[:,:,:3] *= source[:,:,3,None]
    sample = [(y-.5)/2,(x-.5)/2]
    dest = np.stack([map_coordinates(source[:,:,c], sample, order=1,mode='constant') for c in range(4)],axis=2)
    dest[:,:,:3] /= np.maximum(dest[:,:,3,None], 1e-8)
    return Image.fromarray(np.rint(dest.clip(0,1)*255).astype(np.uint8))


def main():
    for side in ['blue','red']:
        with Image.open(DEST/f'body_{side}.png') as source:
            sheet=Image.new('RGBA',(8*CELL,4*CELL))
            for frame in range(PHASES):
                pose=POSES[max(i for i,b in enumerate(BREAKS) if b<=frame)]
                idx=pose[0]
                x,y=(idx%8)*CELL+1,(idx//8)*CELL+1
                cel=source.crop((x,y,x+TILE,y+TILE))
                sheet.paste(register(cel,frame,pose),((frame%8)*CELL+1,(frame//8)*CELL+1))
            sheet.save(DEST/f'stride_{side}.png',optimize=True)
if __name__=='__main__':
    main()
