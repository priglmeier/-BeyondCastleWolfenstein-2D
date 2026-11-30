import sys
import numpy as np
from PIL import Image
TI_RGB = [(0, 0, 0), (0, 0, 0), (33, 200, 66), (94, 220, 120),
          (84, 85, 237), (125, 118, 252), (212, 82, 77), (66, 235, 245),
          (252, 85, 84), (255, 121, 120), (212, 193, 84), (230, 206, 128),
          (33, 176, 59), (201, 91, 186), (204, 204, 204), (255, 255, 255)]
P = np.array(TI_RGB[1:], float)            # colors 1-15
pairs = [(a, b) for a in range(15) for b in range(a, 15)]

def convert(img, dither=0.0):
    """256x192 RGB -> TI picture: each 8-pixel row its best 2 colors
    (least squared error over all pairs). dither: error diffusion share."""
    src = np.asarray(img, float).copy()
    out = np.zeros((192, 256), int)
    for y in range(192):
        for tx in range(32):
            seg = src[y, tx * 8:tx * 8 + 8]
            d = ((seg[:, None, :] - P[None, :, :]) ** 2).sum(2)   # 8 x 15
            best, bp = None, None
            for a, b in pairs:
                e = np.minimum(d[:, a], d[:, b]).sum()
                if best is None or e < best:
                    best, bp = e, (a, b)
            a, b = bp
            for i in range(8):
                x = tx * 8 + i
                c = a if d[i, a] <= d[i, b] else b
                out[y, x] = c
                if dither:
                    err = (src[y, x] - P[c]) * dither
                    if x + 1 < 256: src[y, x + 1] += err * 7 / 16
                    if y + 1 < 192:
                        if x > 0: src[y + 1, x - 1] += err * 3 / 16
                        src[y + 1, x] += err * 5 / 16
                        if x + 1 < 256: src[y + 1, x + 1] += err * 1 / 16
    rgb = P[out].astype(np.uint8)
    return Image.fromarray(rgb, 'RGB')

if __name__ == '__main__':
    src, dst, crop = sys.argv[1], sys.argv[2], sys.argv[3]
    dith = float(sys.argv[4]) if len(sys.argv) > 4 else 0
    im = Image.open(src).convert('RGB')
    if crop != '-':
        im = im.crop(tuple(map(int, crop.split(','))))
    im = im.resize((256, 192), Image.NEAREST if len(sys.argv) > 5 and sys.argv[5] == "near" else Image.BOX)
    im.save(dst.replace('.png', '_resized.png'))
    convert(im, dith).save(dst)
