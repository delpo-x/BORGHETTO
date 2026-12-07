"""Builds assets/sprites/villager/villager_sheet.png and villager_mask.png from
the body views in art_ref/body_master/altezze/ (D-065). Run from the project root.

Sheet: one row per body (BODIES order, the index used by villager_sprite.gd),
one column per view (front, back, right, left), frames FW x FH, feet 2 px
above the frame bottom, figures centred. Then two step poses per view and a
seated pose per view (D-123), made here by moving the legs of the standing
frames, so they match the bald bodies and the mask too.
Mask, same layout: R = zone*40 (1 shirt, 2 hair, 3 skin, 4 trousers, 5 keep,
6 beard), G = light of the pixel relative to the zone's median * 128, so the
shader can recolour the zone and keep its shading.
The beard zone comes from the old SpriteCook front mask (art_ref/spritecook/
beard_front.png, made once from the D-064 mask): the head of every body is the
master's, so the same pixels work for all of them, front view only.
Also writes art_ref/body_master/recolor_preview.png."""
import colorsys
import json
import os
import numpy as np
from PIL import Image

SRC = 'art_ref/body_master/altezze/'
BUILDS = ['body_master_001', 'body_002', 'body_003', 'body_004',   # men: average, heavy, thin, broad
          'body_f001', 'body_f002', 'body_f003', 'body_f004']       # women: average, heavy, thin, athletic
HEIGHTS = ['normale', 'basso', 'alto']
BODIES = [(b, h) for b in BUILDS for h in HEIGHTS]   # index = build * 3 + height; women from 12
BODIES += [('body_c001', 'normale'), ('body_c002', 'normale')]   # 24 boy, 25 girl: one height only
VIEWS = ['', '_retro', '_destra', '_sinistra']
FW, FH, FEET_GAP = 80, 88, 2
HEAD_ROWS = 32
FEMALE_HAIR_ROWS = 40   # women's hair falls to the shoulders
CHILD_HAIR_ROWS = 44    # the girl's hair reaches lower: the head is bigger

beard = np.asarray(Image.open('art_ref/spritecook/beard_front.png').convert('L')) > 0   # 36 x 74, front only


def zone_of(r, g, b, y, hair_rows=HEAD_ROWS):
	h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
	if v < 0.13:
		return 5                                   # outline, pupils
	if 0.52 <= h <= 0.72 and s > 0.15 and b > r + 15:
		return 1                                   # blue sweater
	warm = h <= 0.14 or h >= 0.95
	if warm and v >= 0.5 and s <= 0.5:
		return 3                                   # skin: face, ears, neck, hands
	if y < hair_rows and warm and v > 0.15:
		return 2                                   # hair
	if 0.25 <= h <= 0.72 and v <= 0.36:
		return 4                                   # dark trousers
	return 5                                       # shoes, eye whites


# D-068: with bald women's bodies (make_hair_layers.py) the women's hair is a
# separate layer, one sheet row per hairstyle after the bodies.
BALD = 'art_ref/body_master/calvo/altezze/'
LAYERS = 'art_ref/body_master/capelli/strati/'
STYLES = []
if os.path.isdir(BALD) and os.path.isdir(LAYERS):
	STYLES = sorted({f[:-4].split('_')[0] for f in os.listdir(LAYERS) if f.endswith('.png')})


def src_of(build):
	return BALD if STYLES and build.startswith('body_f') else SRC


sheet = Image.new('RGBA', (FW * len(VIEWS), FH * (len(BODIES) + len(STYLES))), (0, 0, 0, 0))
zones = np.zeros((sheet.height, sheet.width), np.uint8)
value = np.zeros((sheet.height, sheet.width), float)
for row, (build, height) in enumerate(BODIES):
	for col, view in enumerate(VIEWS):
		im = Image.open('%s%s%s_%s.png' % (src_of(build), build, view, height)).convert('RGBA')
		im = im.crop(im.getbbox())
		ox = col * FW + (FW - im.width) // 2
		oy = row * FH + FH - FEET_GAP - im.height
		assert im.width <= FW and im.height <= FH - FEET_GAP, (build, view, height, im.size)
		sheet.alpha_composite(im, (ox, oy))
		a = np.asarray(im)
		head_x = (im.width - beard.shape[1]) // 2
		for y in range(im.height):
			for x in range(im.width):
				r, g, b, al = (int(c) for c in a[y, x])
				if al < 128:
					continue
				child = build.startswith('body_c')
				female = child or build.startswith('body_f')   # long hair, no beard
				bald = STYLES and build.startswith('body_f')
				z = zone_of(r, g, b, y, 0 if bald else CHILD_HAIR_ROWS if child else FEMALE_HAIR_ROWS if female else HEAD_ROWS)
				if bald and z == 5 and y < HEAD_ROWS + 12 and (colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[0] <= 0.14) and max(r, g, b) > 40:
					z = 3   # bald head: shaded scalp and neck are skin, there is no hair
				if z == 3 and view == '' and not female and y < HEAD_ROWS + 8:
					bx = x - head_x
					if 0 <= bx < beard.shape[1] and beard[y, bx]:
						z = 6
				zones[oy + y, ox + x] = z
				value[oy + y, ox + x] = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[2]

# hairstyle layers: frames as they are (they sit where the bald average
# woman's head is); dark = outline, skin-like = skin, anything else = hair
for k, style in enumerate(STYLES):
	row = len(BODIES) + k
	for col, view in enumerate(VIEWS):
		im = Image.open('%s%s%s.png' % (LAYERS, style, view)).convert('RGBA')
		sheet.alpha_composite(im, (col * FW, row * FH))
		a = np.asarray(im)
		for y, x in zip(*np.where(a[..., 3] >= 128)):
			r, g, b = (int(c) for c in a[y, x, :3])
			h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
			z = 5 if v < 0.13 else (3 if (h <= 0.14 or h >= 0.95) and v >= 0.5 and s <= 0.5 else 2)
			zones[row * FH + y, col * FW + x] = z
			value[row * FH + y, col * FW + x] = v


def head_of(row, col):
	"""Top row and centre x of the head in a frame."""
	f = sheet.crop((col * FW, row * FH, col * FW + FW, row * FH + FH))
	al = np.asarray(f)[..., 3] >= 128
	top = int(np.where(al.any(axis=1))[0][0])
	xs = np.where(al[top:top + 6].any(axis=0))[0]
	return (xs.min() + xs.max()) / 2.0, top


heads = [None] * len(BODIES)
if STYLES:
	for row, (build, _) in enumerate(BODIES):
		if build.startswith('body_f'):
			heads[row] = []
			for col in range(len(VIEWS)):
				(cx, top), (rx, rtop) = head_of(row, col), head_of(12, col)
				heads[row].append([int(round(cx - rx)), int(top - rtop)])
# Rows the seated pose drops from the thighs, measured on the drawn seated poses.
SIT = [Image.open('art_ref/arredi/persone/seduto/%s_%s.png' % b).convert('RGBA').getbbox()[1] for b in BODIES]
with open('assets/sprites/villager/hair.json', 'w') as f:
	json.dump({'_doc': 'Written by tools/sprites/build_villager_sheet.py (D-068): sheet row of each hairstyle layer and, per body and view, the shift of its head from the bald average woman (body 12); null = the body keeps its own hair.',
	           'sit': SIT,
	           'rows': {s: len(BODIES) + k for k, s in enumerate(STYLES)}, 'heads': heads}, f, indent=1)

# light streaks inside the hair look like skin: back to hair. Then hair pixels
# inside the face (shaded cheeks, jaw) become skin. Two passes each.
for _ in range(3):
	fixed = zones.copy()
	for y, x in zip(*np.where(zones == 3)):
		nb = zones[max(0, y - 1):y + 2, max(0, x - 1):x + 2]
		if (nb == 2).sum() >= 3 and (nb == 3).sum() <= 4:
			fixed[y, x] = 2
	zones = fixed
for _ in range(2):
	fixed = zones.copy()
	for y, x in zip(*np.where(zones == 2)):
		nb = zones[max(0, y - 1):y + 2, max(0, x - 1):x + 2]
		if (nb == 3).sum() + (nb == 6).sum() >= 4:
			fixed[y, x] = 3
	zones = fixed

# light relative to each zone's median, so the uniform colour is the zone's middle tone
mask = np.zeros((sheet.height, sheet.width, 4), np.uint8)
mask[..., 3] = 255
for z in range(1, 7):
	sel = zones == z
	if not sel.any():
		continue
	ref = 1.0 if z == 5 else float(np.median(value[sel if z != 6 else (zones == 3)]))
	mask[sel, 0] = z * 40
	mask[sel, 1] = np.clip(value[sel] / ref * 128, 0, 180).astype(np.uint8)
	print('zone %d: %d px, ref %.2f' % (z, sel.sum(), ref))



def crotch_of(f):
	"""First row where the legs of a front frame are apart."""
	for y in range(FH - FEET_GAP - 3, FH // 2, -1):
		if (np.diff(np.where(f[y, :, 3] > 0)[0]) > 1).sum() == 0:
			return y + 1
	return FH * 2 // 3


def step_of(f, top, spread, lift, raised):
	"""Legs (rows from `top`) split at their middle and moved apart; leg
	`raised` (0 left, 1 right) goes up by `lift`."""
	out = f.copy()
	out[top:] = 0
	mid = int(np.mean(np.where(f[top:, :, 3] > 0)[1]))
	for leg in (raised, 1 - raised):
		ys, xs = np.where(f[top:, :, 3] > 0)
		sel = (xs >= mid) == bool(leg)
		ys, xs = ys[sel] + top, xs[sel]
		out[ys - (lift if leg == raised else 0), xs + (spread if leg else -spread)] = f[ys, xs]
	return out


def seat_of(f, n):
	out = np.zeros_like(f)
	feet = FH - FEET_GAP - 4
	out[feet:] = f[feet:]
	out[n:feet] = f[:feet - n]
	return out


# poses: the same moves on picture and mask, stacked in 8 channels
both = np.dstack([np.asarray(sheet), mask])
wide = np.zeros((both.shape[0], FW * 16, 8), np.uint8)
wide[:, :both.shape[1]] = both
for row in range(len(BODIES)):
	ys = slice(row * FH, row * FH + FH)
	top = crotch_of(both[ys, :FW])
	for col in range(4):
		f = both[ys, col * FW:(col + 1) * FW]
		for pose in (0, 1):
			x = (4 + pose * 4 + col) * FW
			wide[ys, x:x + FW] = step_of(f, top, 1 if col < 2 else 2, 2 if col < 2 else 1, pose)
		wide[ys, (12 + col) * FW:(13 + col) * FW] = seat_of(f, SIT[row])
wide[..., 7] = 255
Image.fromarray(wide[..., :4].copy(), 'RGBA').save('assets/sprites/villager/villager_sheet.png')
Image.fromarray(wide[..., 4:].copy(), 'RGBA').save('assets/sprites/villager/villager_mask.png')

# preview: original on top, recoloured below (red shirt, blond hair, tan skin, brown trousers, beard on)
cols = {1: (140, 59, 59), 2: (201, 164, 92), 3: (168, 119, 79), 4: (70, 60, 50), 6: (201, 164, 92)}
pv = np.asarray(sheet).copy()
for z, c in cols.items():
	sel = (zones == z) & (pv[..., 3] > 0)
	f = mask[sel, 1:2] / 128.0
	pv[sel, :3] = np.clip(np.array(c) * f, 0, 255).astype(np.uint8)
out = Image.new('RGBA', (sheet.width * 2 + 8, sheet.height), (200, 195, 180, 255))
out.alpha_composite(sheet, (0, 0))
out.alpha_composite(Image.fromarray(pv, 'RGBA'), (sheet.width + 8, 0))
out.resize((out.width * 3, out.height * 3), Image.NEAREST).save('art_ref/body_master/recolor_preview.png')
print('sheet', sheet.size, 'bodies', len(BODIES))
