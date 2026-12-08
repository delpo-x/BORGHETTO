"""Gemini sheet on a green background to one native-pixel PNG per piece.

python sheet_to_native.py SHEET OUT_DIR NAMES [--rows N] [--width W1,W2,..] [--pitch MIN MAX] [--colours N] [--icon N] [--holes]

Like furniture_to_native.py, but it finds the pieces by itself (left to right,
row by row) and needs only numpy and Pillow. NAMES is a comma list; "-" skips
a piece. Widths are final pixels, 0 keeps the drawn size; --icon N fits every
piece in an N x N square. --holes also clears closed green gaps (bars, chairs).
Writes OUT_DIR/name.png and OUT_DIR/prev_<sheet>.png to look at.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw


CLEAR = 0.6   # how sharp the pixel grid must be to trust it


def is_green(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (g > 110) & (g - r > 50) & (g - b > 50)


def background(a, holes):
    """Green joined to the border; with holes, any pixel like the background."""
    edge = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
    near = is_green(a) & (np.abs(a - np.median(edge, axis=0)).sum(-1) < 110)
    if holes:
        return near
    m = Image.fromarray(np.pad(near, 1, constant_values=True).astype(np.uint8) * 255).copy()
    ImageDraw.floodfill(m, (0, 0), 128)
    return np.asarray(m)[1:-1, 1:-1] == 128


def runs(full, gap, least):
    """Spans of True, joined when closer than gap, at least `least` long."""
    out = []
    for i in np.where(full)[0]:
        if out and i - out[-1][1] <= gap:
            out[-1][1] = i
        else:
            out.append([i, i])
    return [(a, b + 1) for a, b in out if b - a >= least]


def grid(e, lo, hi):
    """Pitch and phase of the drawn pixels, from edge strength along one axis."""
    pos = np.arange(len(e)) + 1
    best = (-1.0, lo, 0.0)
    for p in np.arange(lo, hi, 0.01):
        z = (e * np.exp(2j * np.pi * pos / p)).sum()
        if abs(z) / e.sum() > best[0]:
            best = (abs(z) / e.sum(), p, (np.angle(z) / (2 * np.pi) * p) % p)
    return best


def native(s, k, lo, hi):
    ex = np.abs(np.diff(s, axis=1)).sum(-1)
    ey = np.abs(np.diff(s, axis=0)).sum(-1)
    bx = grid(np.where(ex > 40, ex, 0).sum(0).astype(float) + 1e-6, lo, hi)
    by = grid(np.where(ey > 40, ey, 0).sum(1).astype(float) + 1e-6, lo, hi)
    # Both axes share the pitch: trust the clearer one.
    if abs(bx[1] - by[1]) > 0.3:
        p = (bx if bx[0] > by[0] else by)[1]
        bx = grid(np.where(ex > 40, ex, 0).sum(0).astype(float) + 1e-6, p - 0.1, p + 0.1)
        by = grid(np.where(ey > 40, ey, 0).sum(1).astype(float) + 1e-6, p - 0.1, p + 0.1)
    cx = np.arange(bx[2] - bx[1] / 2, s.shape[1], bx[1]).astype(int)
    cy = np.arange(by[2] - by[1] / 2, s.shape[0], by[1]).astype(int)
    cx, cy = cx[cx >= 0], cy[cy >= 0]
    r = max(1, int(min(bx[1], by[1]) / 5))
    o = np.zeros((len(cy), len(cx), 4), np.uint8)
    for j, y in enumerate(cy):
        for i, x in enumerate(cx):
            sl = np.s_[max(0, y - r):y + r + 1, max(0, x - r):x + r + 1]
            m = k[sl].reshape(-1)
            if m.mean() > 0.4:
                continue
            o[j, i, :3] = np.median(s[sl].reshape(-1, 3)[~m], axis=0)
            o[j, i, 3] = 255
    return o, (round(bx[1], 2), round(by[1], 2), round(min(bx[0], by[0]), 2))


def trim_green(o):
    """Full-size cut-out: drop the two-pixel halo of the green background."""
    keep = o[..., 3] > 0
    for _ in range(2):
        p = np.pad(keep, 1)
        keep = keep & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
    o[..., 3] = np.where(keep, 255, 0)
    return o


def outline(im):
    """Border pixels darker: shrinking washes the drawn outline out."""
    o = np.asarray(im).copy()
    p = np.pad(o[..., 3] > 0, 1)
    edge = ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]) & (o[..., 3] > 0)
    o[..., :3] = np.where(edge[..., None], (o[..., :3] * 0.5).astype(np.uint8), o[..., :3])
    return Image.fromarray(o)


def despill(o):
    """Greenish pixels that touch the outside lose the background's green."""
    a = np.pad(o[..., 3] > 0, 1)
    edge = ~(a[:-2, 1:-1] & a[2:, 1:-1] & a[1:-1, :-2] & a[1:-1, 2:]) & (o[..., 3] > 0)
    top = np.maximum(o[..., 0], o[..., 2])
    spill = edge & (o[..., 1].astype(int) - top > 12)
    o[..., 1] = np.where(spill, top, o[..., 1])
    return o


def shrink(im, w, h):
    """Area average with hard alpha: no soft border."""
    a = np.asarray(im).astype(float)
    a[..., :3] *= a[..., 3:] / 255
    f = [np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((w, h), Image.Resampling.BOX)) for c in range(4)]
    al = np.maximum(f[3], 1e-3)
    rgb = np.stack([np.clip(f[c] * 255 / al, 0, 255) for c in range(3)] + [np.where(f[3] > 110, 255, 0)], -1)
    rgb[rgb[..., 3] == 0] = 0
    return Image.fromarray(rgb.astype(np.uint8))


def quantize(im, n):
    q = np.asarray(im.convert("RGB").quantize(n, method=Image.Quantize.MEDIANCUT).convert("RGBA")).copy()
    q[..., 3] = np.asarray(im)[..., 3]
    q[q[..., 3] == 0] = 0
    return Image.fromarray(q)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("out")
    ap.add_argument("names")
    ap.add_argument("--rows", type=int, default=1)
    ap.add_argument("--width", default="")
    ap.add_argument("--pitch", type=float, nargs=2, default=[7, 16])
    ap.add_argument("--colours", type=int, default=32)
    ap.add_argument("--icon", type=int, default=0)
    ap.add_argument("--holes", action="store_true")
    ap.add_argument("--gap", type=int, default=40)
    v = ap.parse_args()
    a = np.asarray(Image.open(v.sheet).convert("RGB")).astype(int)
    k = background(a, v.holes)
    solid = ~k
    rows = runs(solid.sum(1) > 6, v.gap, 60)
    assert len(rows) == v.rows, "righe trovate: %s" % rows
    boxes = [(x0, x1, y0, y1) for y0, y1 in rows for x0, x1 in runs(solid[y0:y1].sum(0) > 4, v.gap, 30)]
    names = v.names.split(",")
    assert len(boxes) == len(names), "pezzi trovati %d, nomi %d: %s" % (len(boxes), len(names), boxes)
    widths = [int(w) for w in v.width.split(",")] if v.width else [0] * len(names)
    os.makedirs(v.out, exist_ok=True)
    done = []
    for n, (x0, x1, y0, y1), w in zip(names, boxes, widths):
        if n == "-":
            continue
        x0, y0 = max(0, x0 - 20), max(0, y0 - 20)
        o, info = native(a[y0:y1 + 20, x0:x1 + 20], k[y0:y1 + 20, x0:x1 + 20], *v.pitch)
        if info[2] < CLEAR:
            # No clean pixel grid: shrink the picture itself to the asked size.
            assert v.icon or w, n + ": griglia poco chiara, serve --width o --icon"
            o = np.dstack([a[y0:y1 + 20, x0:x1 + 20], np.where(k[y0:y1 + 20, x0:x1 + 20], 0, 255)]).astype(np.uint8)
            o = trim_green(o)
        al = o[..., 3] > 0
        r, c = np.where(al.sum(1) > 0)[0], np.where(al.sum(0) > 0)[0]
        im = Image.fromarray(despill(o[r[0]:r[-1] + 1, c[0]:c[-1] + 1].copy()))
        drawn = im.size
        if v.icon:
            f = min(1.0, v.icon / max(im.size))
            im = shrink(im, max(1, round(im.width * f)), max(1, round(im.height * f))) if f < 1 else im
            im = outline(im) if info[2] < CLEAR else im
            sq = Image.new("RGBA", (v.icon, v.icon))
            sq.paste(im, ((v.icon - im.width) // 2, (v.icon - im.height) // 2))
            im = sq
        elif w and w < im.width:
            im = shrink(im, w, max(1, round(im.height * w / im.width)))
            im = outline(im) if info[2] < CLEAR else im
        im = quantize(im, v.colours)
        im.save("%s/%s.png" % (v.out, n))
        done.append(im)
        print(n, "disegnato", drawn, "finale", im.size, "passo", info)
    p = Image.new("RGBA", (sum(i.width * 6 + 24 for i in done) + 24, max(i.height for i in done) * 6 + 48), (155, 118, 80, 255))
    x = 24
    for i in done:
        b = i.resize((i.width * 6, i.height * 6), Image.Resampling.NEAREST)
        p.paste(b, (x, p.height - 24 - b.height), b)
        x += b.width + 24
    p.save("%s/prev_%s.png" % (v.out, os.path.splitext(os.path.basename(v.sheet))[0]))


main()
