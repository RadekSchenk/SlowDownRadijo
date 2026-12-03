"""DAB+ coverage map (slowdownradijo.cz) recoloured for the app: transparent
outside Czechia, land dark, weaker coverage soft red, good coverage red.
Transmitter pins are found, reported (relative x, y) and painted over."""
import sys, json
from PIL import Image, ImageFilter
import numpy as np
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]
im = np.array(Image.open(src).convert('RGB')).astype(int)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
h, w = r.shape
white = (r > 232) & (g > 232) & (b > 232)
pink = (r > 170) & (b > 110) & (g < 140) & (r - g > 60)
good = (b - r > 70) & (r < 95)
weak = (b - r > 25) & ~good
land = ~white & ~good & ~weak
cls = np.zeros((h, w), np.uint8)  # 0 bg, 1 land, 2 weak, 3 good
cls[land] = 1; cls[weak] = 2; cls[good] = 3
# Pins: pink blobs, plus their white rim -> find, then refill with "good".
lab, n = ndimage.label(ndimage.binary_dilation(pink, iterations=3))
pins = []
for i, sl in enumerate(ndimage.find_objects(lab), 1):
    size = (lab[sl] == i).sum()
    if size < 150: continue
    cy, cx = ndimage.center_of_mass(lab == i)
    pins.append((round(cx / w, 4), round(cy / h, 4)))
    yy, xx = np.ogrid[:h, :w]
    rad = max(sl[0].stop - sl[0].start, sl[1].stop - sl[1].start) * 0.9
    disk = (yy - cy) ** 2 + (xx - cx) ** 2 <= rad ** 2
    cls[disk] = 3
# Smooth speckle a little: majority filter.
def mode3(c):
    best = np.zeros_like(c); bestn = np.zeros(c.shape, int)
    for k in range(4):
        m = ndimage.uniform_filter((c == k).astype(float), size=7)
        upd = m > bestn
        best[upd] = k; bestn = np.where(upd, m, bestn)
    return best
inside = ndimage.binary_fill_holes(cls > 0)
cls = mode3(cls)
cls[~inside] = 0
cls[inside & (cls == 0)] = 1
pal = {
    0: (0, 0, 0, 0),
    1: (0x34, 0x2A, 0x58, 255),
    2: (0x8E, 0x2E, 0x58, 255),
    3: (0xDB, 0x30, 0x4E, 255),
}
rgba = np.zeros((h, w, 4), np.uint8)
for k, c in pal.items(): rgba[cls == k] = c
img = Image.fromarray(rgba, 'RGBA')
# Crop to the country with a small margin.
ys, xs = np.where(cls > 0)
pad = 12
box = (max(xs.min() - pad, 0), max(ys.min() - pad, 0), min(xs.max() + pad, w), min(ys.max() + pad, h))
img = img.crop(box)
pins = [(round((x * w - box[0]) / (box[2] - box[0]), 4), round((y * h - box[1]) / (box[3] - box[1]), 4)) for x, y in pins]
img = img.resize((1400, round(1400 * img.height / img.width)), Image.LANCZOS)
img.save(out, optimize=True)
print(json.dumps({"size": img.size, "pins": sorted(pins)}))
