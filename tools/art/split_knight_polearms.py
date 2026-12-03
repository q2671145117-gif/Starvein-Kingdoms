"""Register the original two pole weapons and their bearers on a shared atlas.

The strokes are separation mattes in source-pixel coordinates. No weapon pixels
are invented. Only the thin stripe of armour / fabric hidden behind a shaft is
filled, by extending its two existing painted edges. Re-run from any directory.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, label

ROOT = Path(__file__).resolve().parents[2] / "assets/art/units"


def outline(size, points):
    layer = Image.new("L", size)
    ImageDraw.Draw(layer).polygon(points, fill=255)
    return np.asarray(layer) > 0


def mount_underlap(body, legs, original):
    """Recover the narrow coat under the moving legs from adjacent painted fur."""
    height, width = body.shape[:2]
    y, x = np.indices((height, width))
    r, g, b = (original[..., i].astype(int) for i in range(3))
    fur = (r > g + 26) & (g > b + 9) & (original[..., 3] > 240)
    fur &= (y >= 285) & (y < 326) & (x > 119) & (x < 315)
    samples = distance_transform_edt(~fur, return_distances=False, return_indices=True)
    coat = original[samples[0], samples[1]]
    # Draw behind the intact saddle and badge. The original colour nearest to
    # each opening provides the underlap and keeps the team material intact.
    contour_x = [125, 142, 166, 183, 216, 244, 268, 289, 310, 320]
    top = np.interp(x, contour_x, [308, 284, 278, 280, 285, 282, 280, 281, 288, 305])
    hem = np.interp(x, contour_x, [309, 313, 319, 322, 319, 326, 318, 310, 307, 306])
    alpha = np.clip(np.minimum(y - top, hem - y), 0, 1)
    missing = (body[..., 3] == 0) & (x > 124) & (x < 321) & (alpha > 0)
    body[missing] = coat[missing]
    body[..., 3][missing] = np.rint(alpha[missing] * 255)
    for distant in (legs[1], legs[3]):
        parts, count = label(distant[..., 3] > 24)
        sizes = np.bincount(parts.ravel(), minlength=count + 1)
        sizes[0] = 0
        island = (parts > 0) & (parts != sizes.argmax())
        # Pixels disconnected from the visible leg belong to the stationary coat.
        back = island & (y < 328) & (body[..., 3] < distant[..., 3])
        body[back] = distant[back]
        distant[island] = 0


def separate(unit, team):
    name = "formal_red" if team else "formal"
    original = np.array(Image.open(ROOT / unit / (name + ".png")).convert("RGBA"))
    height, width = original.shape[:2]
    yy, xx = np.indices((height, width))
    mounted = unit == "light_cavalry"
    if mounted:
        # Shallow lance crosses the lower rim of the cloak and the breastplate.
        top = np.interp(np.arange(width), [0,65,100,137,178,196,230,247,298,345,420,520],
                        [238,222,210,198,184,179,167,160,143,127,102,84])
        bottom = np.interp(np.arange(width), [0,65,100,137,178,196,230,247,298,345,420,520],
                           [256,237,224,211,198,193,179,172,156,143,126,96])
        glove = [(146,193),(149,190),(150,187),(160,183),(167,184),(174,187),
                 (177,193),(175,198),(171,202),(167,203),(164,206),(159,207),
                 (154,209),(149,207),(146,202)]
        masks = [glove]
        # The yellow-blue banner hangs in front of the horse's poll.
        flag = [(362,121),(403,105),(422,125),(421,154),(413,187),(406,189),
                (384,177),(361,184),(358,178),(365,143)]
        weapon = ((yy >= top) & (yy <= bottom)) | outline((width,height),flag)
        weapon |= (xx < 48) & (yy > 228) & (yy < 255)
        weapon |= (xx >= 335) & (yy < 145)
        weapon |= (xx > 428) & (yy < 136)
        fill_range = (42, 266)
    else:
        top = np.interp(np.arange(width),[0,40,100,158,180,215,247,310,350,410,520],
                        [298,284,254,229,221,206,193,167,150,121,73])
        bottom = np.interp(np.arange(width),[0,40,100,158,180,215,247,310,350,410,520],
                           [320,301,270,246,237,222,209,183,166,142,96])
        rear_glove = [(113,230),(118,224),(130,219),(141,218),(150,221),
                      (154,226),(158,233),(159,239),(157,248),(152,252),
                      (144,253),(139,256),(133,260),(126,260),(120,257),(116,249)]
        front_glove = [(258,194),(261,187),(266,183),(271,178),(277,176),
                       (280,172),(288,169),(294,171),(299,178),(302,186),
                       (302,194),(299,199),(294,204),(286,209),(276,213),
                       (268,212),(262,208),(258,204)]
        masks = [rear_glove,front_glove]
        weapon = (yy >= top) & (yy <= bottom)
        weapon |= (xx < 40) & (yy > 280) & (yy < 320)
        weapon |= (xx > 305) & (yy < 188)
        fill_range = (113, 264)
    # The fists belong to the weapon plane so the grip and shaft remain one rigid drawing.
    for mask in masks:
        weapon |= outline((width,height),mask)
    body, tool = original.copy(), original.copy()
    body[weapon]=0
    tool[~weapon]=0
    for x in range(*fill_range):
        y1,y2 = int(np.ceil(top[x])), int(np.floor(bottom[x]))
        start = original[y1-2,x].astype(float)
        stop = original[y2+2,x].astype(float)
        for y in range(y1,y2+1):
            t = (y-y1+1)/(y2-y1+2)
            # Only exposed ribbons of existing cloth are closed. The value at a
            # real silhouette edge is its source alpha, including antialiasing.
            if start[3] < 28 or stop[3] < 28:
                continue
            body[y,x] = np.round(start*(1-t)+stop*t).astype('uint8')
    # Cover the wrist sockets using the immediately adjacent, already painted
    # leather. The final moving fist overlaps this seam through the full thrust.
    for glove in masks:
        polygon = outline((width,height),glove)
        keys = np.array(glove)
        cx,cy = keys.mean(axis=0)
        # Keep the socket within the arm. The rest of the original glove area is cleared.
        if mounted:
            anchor, radius = (157,189), (11,8)
        elif cx < 200:
            anchor, radius = (128,224), (14,10)
        else:
            anchor, radius = (271,207), (10,10)
        socket = ((xx-anchor[0])/radius[0])**2+((yy-anchor[1])/radius[1])**2<=1
        selected = polygon & socket
        body[selected] = original[selected]
    if mounted:
        # Clean the few chestnut mane pixels in the gap between pennant tails.
        tail_gap = (xx > 350) & (xx < 375) & (yy > 170)
        brown_mane = (original[:,:,0].astype(int) > original[:,:,1].astype(int) + 22) & (original[:,:,1].astype(int) - original[:,:,2].astype(int) < 30)
        coat = tail_gap & brown_mane & weapon
        body[coat] = original[coat]
        tool[coat] = 0
    else:
        # The palm overlaps open air at the edge of the tunic.
        opening = (xx < 160) & (xx > 114) & (yy > 235) & (yy < 260 - (xx-116)*0.39)
        body[opening & weapon] = 0
    # Near and far boots/hooves have independent transparent layers. Articular
    # points above each cut are anchored into the original undivided torso.
    legs = []
    if mounted:
        # At y=326 the saddle cloth and tail are already above each leg.
        # Trace the exact border of the near thigh against the shaded far thigh.
        hind_border = np.interp(yy[:,0],[326,330,335,339,346,354,370,390],
                                [164,158,146,126,118,115,111,111])[:,None]
        fore_border = np.interp(yy[:,0],[326,337,349,358,370,389],[304,312,321,328,335,339])[:,None]
        cut = yy >= 326
        # Extract the visible painted thigh above the joint, following the gold
        # saddlecloth and the horse's actual chestnut edge; do not rotate the
        # tail, rider's shoe or insignia as part of a leg.
        r, g, b = [body[:,:,k].astype(int) for k in range(3)]
        hide = (r-g > 27) & (g-b > 9) & (g-b < 46)
        hind_left = np.interp(yy[:,0],[281,290,306,310,318,325],[128,125,119,115,105,99])[:,None]
        hind_right = np.interp(yy[:,0],[281,300,308,316,320,326],[157,149,160,173,174,164])[:,None]
        fore_left = np.interp(yy[:,0],[283,289,302,312,325],[252,249,240,240,246])[:,None]
        fore_right = np.interp(yy[:,0],[283,291,306,316,322,326],[256,270,288,296,298,303])[:,None]
        above = (yy>=282) & (yy<326) & hide
        near_hind = above & (xx>=hind_left) & (xx<=hind_right)
        far_hind = above & (yy>=308) & (xx>hind_right) & (xx<194)
        near_fore = above & (xx>=fore_left) & (xx<fore_right)
        far_fore = above & (yy>=291) & (xx>=fore_right) & (xx<372)
        islands = [(cut & (xx < hind_border)) | near_hind,
                   (cut & (xx >= hind_border) & (xx < 195)) | far_hind,
                   (cut & (xx >= 238) & (xx < fore_border)) | near_fore,
                   (cut & (xx >= fore_border)) | far_fore]
    else:
        cut = yy >= 288
        islands = [cut & (xx<158), cut & (xx>224)]
    for selected in islands:
        # Keep a three-pixel painted underlap at the registered join. The
        # skin is fixed there. This prevents hairlines under minification.
        leg = np.zeros_like(body)
        leg[selected] = body[selected]
        body[selected & (yy > (300 if mounted else 291))] = 0
        legs.append(leg)
    if mounted:
        mount_underlap(body, legs, original)
    # Layout: body, shaft+hands on row 0; individual articulated legs on
    # subsequent rows. Whole source coordinates stay registered per layer.
    tiles = [body,tool] + legs
    joined = np.concatenate([np.concatenate(tiles[i:i+2],axis=1) for i in range(0,len(tiles),2)],axis=0)
    joined[joined[:,:,3]==0] = 0
    out = ROOT / unit / "animation"
    out.mkdir(exist_ok=True)
    Image.fromarray(joined).save(out/("pole_red.png" if team else "pole_blue.png"),optimize=True)


if __name__ == "__main__":
    for unit in ["spearman","light_cavalry"]:
        for team in range(2): separate(unit,team)
