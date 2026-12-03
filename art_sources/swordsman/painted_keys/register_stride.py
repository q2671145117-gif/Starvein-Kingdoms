"""Register the ten approved painted exposures on a common head/torso axis.

Run from anywhere with local Pillow, NumPy and SciPy. Head, grasp and boot
landmarks use the existing 444 px drawing coordinate system. The upper
silhouette is translated intact. Only sleeve and leg contact corrections
are feathered, with the fist and the sole themselves rigid.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, label, map_coordinates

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


# Arm mattes are in registered, 222-pixel cel space. The plate recovers
# the authentic pouch under the crossed arm in exposures 11 and 15.
AY, AX = np.mgrid[:TILE, :TILE].astype(np.float32)
NEAR = [(65, 139), (70, 132), (75, 128), (80, 125), (83, 120), (87, 118.5),
        (91, 119.4), (95, 121.5), (99, 124.3), (103, 128.8), (105, 132),
        (101, 134), (97, 137), (94, 141), (91, 146), (88, 149), (86, 153),
        (85, 159), (81, 164), (74, 167), (64, 165), (59, 158), (59, 146)]
FAR = [(137, 129), (141, 125), (147, 123), (151, 123), (154, 118), (161, 117),
       (171, 118), (175, 124), (176, 135), (174, 141), (163, 145), (151, 148),
       (140, 149), (136, 145)]
# Shoulder attachment and belt landmarks measured on the ten original exposures.
# The screen-right arm is the sword arm on both team paintings.
SHOULDERS = [(95, 122), (95, 127), (96, 121), (96, 121), (102, 122),
             (94, 123), (97, 123), (94, 122), (94, 122), (104, 124)]
WAISTS = [(126, 144), (126, 146), (126, 140), (126, 140), (128, 140),
          (125, 143), (124, 141), (124, 140), (124, 140), (131, 144)]
# Glove centers. The disproportionate excursion in the last key is removed;
# its cel-specific repair includes the cuff across the breastplate.
GLOVES = [(74, 153), (74, 157), (82, 151), (82, 151), (107, 148),
          (85, 152), (76, 152), (88, 148), (88, 148), (123, 133)]
REFERENCE_Y = [1.4 * math.cos(4 * math.pi * k / PHASES) for k in BREAKS]


def matte(points):
    # Subpixel coverage of the hand-traced edges, with no change to paint RGB.
    scale = 4
    image = Image.new('L', (TILE * scale, TILE * scale))
    ImageDraw.Draw(image).polygon([(round(x * scale), round(y * scale)) for x, y in points], fill=255)
    return np.asarray(image.resize((TILE, TILE), Image.Resampling.LANCZOS), np.float32) / 255


def premult(image):
    rgba = np.asarray(image, dtype=np.float32) / 255
    rgba[..., :3] *= rgba[..., 3, None]
    return rgba


def sample(rgba, x, y):
    return np.stack([map_coordinates(rgba[..., c], [y, x], order=1, mode='constant')
                     for c in range(rgba.shape[2])], axis=2)


def rotate(x, y, center, angle):
    px, py = center
    co, si = np.cos(angle), np.sin(angle)
    return (px + co * (x - px) - si * (y - py), py + si * (x - px) + co * (y - py))


def over(front, back):
    return front + back * (1 - front[..., 3, None])


def arm_layers(reference):
    rgba = premult(reference)
    near, far = matte(NEAR), matte(FAR)
    # Recover the cloth under the gauntlet from the nearest uncovered part
    # of the same painted pouch/coat. A transparent strip here would cut a
    # bright slit into the torso when the crossed arm moves out of the way.
    rows = [105, 118, 124, 131, 138, 144, 152, 158, 163, 169]
    outer = np.interp(AY, rows, [115, 101, 96, 91, 86, 85, 84, 83, 88, 92])
    covered = np.interp(AY, rows, [115, 106, 106, 102, 97, 94, 92, 88, 88, 92])
    interior = np.maximum(AX, covered)
    bare = sample(rgba, interior, AY)
    bare *= smoothstep(outer - .6, outer + .6, AX)[..., None]
    # Past the edge of the torso the far arm is replaced independently.
    torso_right = np.interp(
        AY, [110, 119, 126, 132, 137, 143, 148, 158, 163],
        [140, 140, 138, 137, 137, 136, 135, 138, 141],
    )
    bare *= (1 - smoothstep(torso_right - .6, torso_right + .6, AX))[..., None]
    reference_rgb = np.asarray(reference, dtype=np.float32)[..., :3]
    r, g, b = reference_rgb.transpose(2, 0, 1)
    master_cap, _ = label((r > 108) & (b > g + 1) & (np.abs(r - b) < 29) &
                            (np.abs(AX - 95) < 25) & (AY > 103) & (AY < 132))
    near *= smoothstep(.4, 1.8, distance_transform_edt(master_cap != master_cap[111, 98]))
    # Build a little overlap from the existing dark padded sleeve, buried
    # under the original silver pauldron. There must be no daylight at a joint.
    cuff = (near > .45) & (r < 115) & (r > 28) & (b < g + 8) & (AX > 81) & (AX < 106) & (AY < 135)
    nearest = distance_transform_edt(~cuff, return_distances=False, return_indices=True)
    cuff_paint = rgba[nearest[0], nearest[1]].copy()
    cuff_paint *= (1 - smoothstep(.3, 1.8, distance_transform_edt(~cuff)))[..., None]
    return rgba * near[..., None], rgba * far[..., None], bare, cuff_paint


def register_arms(base, frame, key, layers, team_cloth):
    near, far, bare, reference_cuff = layers
    beat = 2 * math.pi * frame / PHASES
    arm_phase = beat - 0.04 * 2 * math.pi
    torso_lift = 1.4 * math.cos(2 * beat) - REFERENCE_Y[key]
    shoulder = np.array(SHOULDERS[key]) + [0, torso_lift]
    waist = np.array(WAISTS[key]) + [0, torso_lift]
    glove = np.array(GLOVES[key]) + [0, torso_lift]
    # The original near pauldron remains in the body cel. Its sleeve starts
    # underneath, so that the slight bend can be animated independently.
    # Drive the arc at the shoulder. Keep a bent elbow, with less lag and a
    # smaller independent swing so the wrist follows the upper arm's weight.
    shoulder_home = np.array([95., 122.])
    elbow = (84., 136.)
    # Reach just past the belt pouch at the forward extreme. The squared
    # envelope keeps the trailing pose fixed and eases through both reversals.
    forward_swing = (1 - math.cos(arm_phase)) * 0.5
    upper = math.radians(-6 + 9.2 * math.cos(arm_phase) - 29 * forward_swing**2)
    lower = math.radians(-15 + 7.7 * math.cos(arm_phase - .11))
    pivot_weight = 1 - smoothstep(121, 151, AY)
    # Follow the painted attachment only in the upper sleeve. A change of
    # key should not move the entire forearm or the heel of the palm.
    source_x = AX - (shoulder[0] - 95) * pivot_weight
    source_y = AY - (shoulder[1] - 122) * pivot_weight
    source_x, source_y = rotate(source_x, source_y, shoulder_home, -upper)
    bend = smoothstep(-4, 6, (source_y - 136) * .82 - (source_x - 84) * .48)
    source_x, source_y = rotate(source_x, source_y, elbow, -lower * bend)
    bent = sample(near, source_x, source_y)
    collar = sample(reference_cuff, source_x, source_y)
    # Match the original shoulder angle at each exposure; transition from
    # the intact top rim to the articulated elbow with the painted black cuff.
    underlay = np.zeros_like(collar)
    for shift in (2.0, 4.0, 6.0):
        along = sample(collar, AX - 0.30 * shift, AY + shift)
        underlay = over(along, underlay)
    bent = over(bent, underlay)

    # At the far shoulder the inside of the arm disappears behind the chest.
    # The distal forearm and entire sword glove travel together with the grip.
    socket_ref = ((326 + 5 * math.sin(-.5)) / 2, (258 + 5) / 2)
    # Must match stride_socket() in swordsman_motion.gd at half paint scale.
    target = (163 + 1.77 * math.cos(arm_phase), 129 + 1.23 * math.sin(arm_phase))
    grip_dx, grip_dy = target[0] - socket_ref[0], target[1] - socket_ref[1]
    fixed = smoothstep(137, 154, AX)
    sword = sample(far, AX - grip_dx * fixed, AY - grip_dy * fixed)
    original = premult(base)
    # Register the existing uncovered breastplate/pouch to this cel at two
    # articulated landmarks. Only the old limb and new limb footprints are
    # repaired. All other painted areas copy the original cel byte for byte.
    waist_weight = smoothstep(119, 144, AY)
    dx = (shoulder[0] - 95) * (1 - waist_weight) + (waist[0] - 126) * waist_weight
    dy = (shoulder[1] - 122) * (1 - waist_weight) + (waist[1] - 144) * waist_weight
    if key == 9:
        # Register to the trace of the gold chest diamond still visible
        # above the original forward glove, separately from the belt.
        chest = (1 - smoothstep(130, 143, AY)) * smoothstep(106, 119, AX)
        dx = dx * (1 - chest) + 2.0 * chest
        dy = dy * (1 - chest) + (2.0 + torso_lift) * chest
    clean = sample(bare, AX - dx, AY - dy)
    near_old = matte([(shoulder[0] - 13, shoulder[1] - 1), (shoulder[0] - 6, shoulder[1] - 3),
                    (shoulder[0] + 6, shoulder[1] + 1), (shoulder[0] + 11, shoulder[1] + 7),
                    (glove[0] + 13, glove[1] - 6), (glove[0] + 14, glove[1] + 4),
                    (glove[0] + 10, glove[1] + 11), (glove[0], glove[1] + 14),
                    (glove[0] - 12, glove[1] + 10), (glove[0] - 15, glove[1] - 3)])
    if key in (4, 9):
        # Arms crossing the body have a broad sideways bracer that extends
        # behind the old fist, outside the envelope of a hanging sleeve.
        extra = ([(89, 127), (99, 122), (111, 124), (121, 134), (122, 156), (111, 161), (90, 151), (87, 144)]
                if key == 4 else
               [(89, 126), (98, 122), (110, 123), (114, 117), (127, 116), (134, 122),
                (135, 142), (126, 148), (104, 150), (89, 147)])
        near_old = np.maximum(near_old, matte([(x, y + torso_lift) for x, y in extra]))
    # Preserve the tip of the scarf and the alloy rim above the sleeve.
    # The bracer and the pauldron have the same silver palette; identify
    # the pauldron by connectivity to a seed at its center.
    rgb = np.asarray(base, dtype=np.float32)[..., :3]
    rr, gg, bb = rgb.transpose(2, 0, 1)
    local = (np.abs(AX - shoulder[0]) < 25) & (AY > 103) & (AY < shoulder[1] + 10)
    alloy = (rr > 108) & (bb > gg + 1) & (np.abs(rr - bb) < 29) & local
    labels, _ = label(alloy)
    pauldron = labels == labels[round(shoulder[1] - 10), round(shoulder[0] + 3)]
    cap = 1 - smoothstep(.45, 1.8, distance_transform_edt(~pauldron))
    # Any old sleeve pixels behind the new upper arm are removed up to the
    # overlap with the cap. The colored scarf remains visible at its side.
    near_old = np.maximum(near_old, matte([(shoulder[0] - 17, shoulder[1] - 3),
                        (shoulder[0] + 8, shoulder[1] - 3), (shoulder[0] + 11, shoulder[1] + 10),
                        (shoulder[0] + 1, shoulder[1] + 15), (shoulder[0] - 25, shoulder[1] + 14)]))
    sleeve_clear = (1 - smoothstep(shoulder[0] - 8, shoulder[0] - 6, AX)) * smoothstep(57, 61, AX)
    sleeve_clear *= smoothstep(shoulder[1] - 2, shoulder[1] + 2, AY) * (1 - smoothstep(shoulder[1] + 14, shoulder[1] + 18, AY))
    near_old = np.maximum(near_old, sleeve_clear)
    if key == 6:
        near_old = np.maximum(near_old, matte([(59, 151 + torso_lift), (72, 130 + torso_lift), (87, 120 + torso_lift),
                                           (92, 135 + torso_lift), (78, 154 + torso_lift), (64, 165 + torso_lift)]))
    # The original red and blue cel silhouettes are identical. Comparing
    # the two paintings identifies even translucent threads on the scarf
    # without mistaking dark skin or a brown glove for red cloth.
    keep_scarf = team_cloth & (AX < shoulder[0] + 2) & (AY < shoulder[1] + 17)
    keep_gold = (rr > 178) & (rr - bb > 54) & (gg - bb > 22) & (AX > 113)
    protected = np.maximum(cap, keep_scarf | keep_gold)
    # The forward glove covered only the left side of the chest piece.
    # Its exposed silver and gold remain the exact original painted pixels.
    if key == 9:
        breast = (AX > 117) & (AY < 138) & (bb > gg + 1) & (np.abs(rr - bb) < 28) & (rr > 110)
        protected = np.maximum(protected, breast)
    near_old *= 1 - protected
    bent *= 1 - cap[..., None]
    far_old = matte([(137, 134), (138, 125), (148, 118), (155, 114), (168, 113), (179, 117),
                   (183, 125), (183, 141), (175, 152), (151, 154), (140, 151), (136, 146)])
    far_old *= 1 - keep_gold
    mask = np.maximum(near_old, far_old)
    plate = original * (1 - mask[..., None]) + clean * mask[..., None]
    result = over(sword, over(bent, plate))
    result[..., :3] /= np.maximum(result[..., 3, None], 1e-8)
    pixels = np.array(base)
    edit = (mask + bent[..., 3] + sword[..., 3] > .001) & (AY >= 100) & (AY < 170)
    pixels[edit]=np.rint(result.clip(0, 1) * 255).astype(np.uint8)[edit]
    return Image.fromarray(pixels)


def main():
    sides = ('blue', 'red')
    sheets = {side:Image.new('RGBA', (8 * CELL, 4 * CELL)) for side in sides}
    layers = {}
    with Image.open(DEST / 'body_blue.png') as blue, Image.open(DEST / 'body_red.png') as red:
        for frame in range(PHASES):
            key = max(i for i, b in enumerate(BREAKS) if b <= frame)
            pose = POSES[key]
            idx = pose[0]
            x, y = (idx % 8) * CELL + 1, (idx // 8) * CELL + 1
            bounds = (x, y, x + TILE, y + TILE)
            bases = [register(source.crop(bounds), frame, pose) for source in (blue, red)]
            blue_rgb, red_rgb = [np.asarray(base, dtype=np.int16)[..., :3] for base in bases]
            cloth = np.max(np.abs(blue_rgb - red_rgb), axis=2) > 6
            for side, base in zip(sides, bases):
                if frame == 0:
                    layers[side]=arm_layers(base)
                body = register_arms(base, frame, key, layers[side], cloth)
                sheets[side].paste(body, ((frame % 8) * CELL + 1, (frame // 8) * CELL + 1))
    for side, sheet in sheets.items():
        sheet.save(DEST / f'stride_{side}.png', optimize=True)


if __name__ == '__main__':
    main()
