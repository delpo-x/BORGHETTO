"""Brings a Gemini pixel-art image back to native pixels: keys out the flat
green background (#00FF00), finds the pixel grid, samples one colour per cell
and crops to the figure. Writes native_raw.png (all colours) and native_q.png
(24 colours) in <outdir> and prints grid, size, colour count and symmetry.
Usage, from the project root: python tools/sprites/gemini_to_native.py <in.png> <outdir>"""
import sys, numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert('RGB')).astype(int)
H, W, _ = im.shape
r, g, b = im[..., 0], im[..., 1], im[..., 2]
green = (g > 150) & (g - r > 80) & (g - b > 80)
print('size', W, H, 'green px', green.sum())
ys, xs = np.where(~green)
print('figure bbox x', xs.min(), xs.max(), 'y', ys.min(), ys.max())

def grid(axis):
    d = np.abs(np.diff(im, axis=axis)).sum(-1)
    fig = ~green
    if axis == 1:
        e = ((d > 60) & fig[:, 1:] & fig[:, :-1]).sum(0)
    else:
        e = ((d > 60) & fig[1:, :] & fig[:-1, :]).sum(1)
    best = None
    for p10 in range(120, 400):
        p = p10 / 10
        pos = np.arange(len(e)) + 1
        for ph10 in range(0, int(p * 10), 5):
            ph = ph10 / 10
            dist = np.abs(((pos - ph) % p))
            dist = np.minimum(dist, p - dist)
            score = (e * (dist < 1.0)).sum() / max(1, e.sum())
            # penalise small periods (they trivially match)
            s = score - 0.9 / p * 2
            if best is None or s > best[0]:
                best = (s, p, ph, score)
    return best

gx, gy = grid(1), grid(0)
print('grid x: period %.1f phase %.1f hit %.2f' % (gx[1], gx[2], gx[3]))
print('grid y: period %.1f phase %.1f hit %.2f' % (gy[1], gy[2], gy[3]))
p = (gx[1] + gy[1]) / 2
# sample cell centres
def centres(ph, per, n):
    c = []
    x = ph + per / 2
    while x < n:
        c.append(int(x)); x += per
    k = ph - per / 2
    while k > 0:
        c.insert(0, int(k)); k -= per
    return c
cx, cy = centres(gx[2], gx[1], W), centres(gy[2], gy[1], H)
small = np.zeros((len(cy), len(cx), 4), np.uint8)
for j, y in enumerate(cy):
    for i, x in enumerate(cx):
        rad = max(1, int(p / 4))
        patch = im[max(0, y - rad):y + rad + 1, max(0, x - rad):x + rad + 1].reshape(-1, 3)
        gp = green[max(0, y - rad):y + rad + 1, max(0, x - rad):x + rad + 1].reshape(-1)
        if gp.mean() > 0.5:
            continue
        col = np.median(patch[~gp], axis=0)
        small[j, i, :3] = col; small[j, i, 3] = 255
img = Image.fromarray(small, 'RGBA')
bb = img.getbbox(); img = img.crop(bb)
print('native figure', img.width, 'x', img.height)
img.save(out + '/native_raw.png')
# palette reduction
q = img.convert('RGB').quantize(colors=24, method=Image.Quantize.MEDIANCUT).convert('RGBA')
a = np.asarray(img)[..., 3]
qa = np.asarray(q).copy(); qa[..., 3] = a
img2 = Image.fromarray(qa, 'RGBA')
img2.save(out + '/native_q.png')
cols = {tuple(c) for c in np.asarray(img2).reshape(-1, 4) if c[3]}
print('colours after quantize', len(cols))
# symmetry of silhouette
al = (np.asarray(img2)[..., 3] > 0)
print('silhouette symmetry %.2f' % ((al == al[:, ::-1]).mean()))
