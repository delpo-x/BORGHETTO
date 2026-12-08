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


# D-170: run, crouch, climb, arms up, hit, carry. Arms are cut from the front view.
ARM = 7


def shoulder_of(f):
	return int(np.where((f[..., 4] == 40).sum(axis=1) >= 6)[0][0]) + 3


def arm_of(f, sh, hand, right):
	"""The hanging arm of a front or back frame as a straight strip, shoulder first."""
	rows = []
	for y in range(sh, hand):
		xs = np.where(f[y, :, 3] > 0)[0]
		a = xs.max() - ARM + 1 if right else xs.min()
		rows.append(f[y, a:a + ARM])
	return np.array(rows)


def no_arm(f, sh, hand, right):
	"""The same frame without that arm: the side of the body gets an outline."""
	out = f.copy()
	for y in range(sh + 3, hand):
		xs = np.where(f[y, :, 3] > 0)[0]
		a, b = (xs.max() - ARM + 2, xs.max() + 1) if right else (xs.min(), xs.min() + ARM - 1)
		out[y, a:b] = 0
		edge = a - 1 if right else b
		if y < hand - 2 and out[y, edge, 3] > 0:
			out[y, edge] = (20, 18, 22, 255, 200, 20, 0, 255)
	return out


def paste(out, strip, y, x):
	h, w = strip.shape[:2]
	y0, x0 = max(0, -y), max(0, -x)
	part = strip[y0:min(h, FH - y), x0:min(w, FW - x)]
	dst = out[y + y0:y + y0 + part.shape[0], x + x0:x + x0 + part.shape[1]]
	sel = part[..., 3] > 0
	dst[sel] = part[sel]


def raised(f, sh, hand, right):
	xs = np.where(f[sh + 2, :, 3] > 0)[0]
	x = xs.max() - ARM + 2 if right else xs.min() - 1
	strip = arm_of(f, sh, hand, right)
	out = no_arm(f, sh, hand, right)
	for i, r in enumerate(strip):
		paste(out, r[None], sh + 4 - i, x + int(round(i * 0.45)) * (1 if right else -1))
	return out


def forward(f, front, sh, hand, left, up=0):
	"""A side view with the arm stretched out in front of it."""
	out = f.copy()
	for y, x in zip(*np.where(f[..., 4] == 120)):   # the hanging hand disappears
		if y > sh + 8:
			near = [c for d in range(1, 8) for c in (x - d, x + d) if 0 <= c < FW and f[y, c, 3] > 0 and f[y, c, 4] in (40, 160)]
			out[y, x] = f[y, near[0]] if near else f[y, x]
	strip = arm_of(front, sh, hand, False).transpose(1, 0, 2)   # shoulder left, hand right
	mid = int(np.mean(np.where(f[sh + 4, :, 3] > 0)[0]))
	paste(out, strip[:, ::-1] if left else strip, sh + 3 - up, mid - strip.shape[1] + 2 if left else mid - 2)
	return out


def held(f, sh, hand, arms):
	"""Front view, hands in front of the chest."""
	out = f
	for right in arms:
		strip = arm_of(f, sh, hand, right)
		mid = int(np.mean(np.where(f[sh + 4, :, 3] > 0)[0]))
		out = no_arm(out, sh + 8, hand, right)
		paste(out, strip[-9:], sh + 5, mid + (1 if right else -ARM))
	return out


def run_of(f, top, spread, lift, leg_up):
	"""A long step: the legs open more and more towards the feet."""
	out = f.copy()
	out[top:] = 0
	ys, xs = np.where(f[top:, :, 3] > 0)
	mid = int(np.mean(xs))
	depth = ys.max() + 1
	for leg in (1 - leg_up, leg_up):
		sel = (xs >= mid) == bool(leg)
		y, x = ys[sel], xs[sel]
		move = np.round(spread * y / depth).astype(int)
		out[y + top - np.round((lift if leg == leg_up else 0) * y / depth).astype(int), np.clip(x + (move if leg else -move), 0, FW - 1)] = f[y + top, x]
	return out


def more_poses(view, f, front, top, n):
	"""RUN_A, RUN_B, CROUCH, UP_A, UP_B, ARMS, HIT, CARRY for a view."""
	sh = shoulder_of(front)
	hand = max([y for y in range(sh + 8, top + 8) if (front[y, np.where(front[y, :, 3] > 0)[0].min():][:8, 4] == 120).sum() >= 2] or [top - 2]) + 2
	runs = [run_of(f, top, 2 if view < 2 else 6, 6 if view < 2 else 4, k) for k in (0, 1)]
	crouch = seat_of(f, n)
	if view < 2:
		up = [run_of(raised(f, sh, hand, bool(k)), top, 1, 6, 1 - k) for k in (0, 1)]
		arms = raised(f, sh, hand, False)
		right = raised(f, sh, hand, True)
		half = int(np.mean(np.where(f[sh + 4, :, 3] > 0)[0]))
		arms[:, half:] = right[:, half:]
		hit = held(f, sh, hand, [True]) if view == 0 else no_arm(f, sh + 8, hand, True)
		carry = held(f, sh, hand, [False, True]) if view == 0 else no_arm(no_arm(f, sh + 8, hand, True), sh + 8, hand, False)
	else:
		left = view == 3
		a = forward(f, front, sh, hand, left, 10)
		b = forward(f, front, sh, hand, left, 4)
		up = [run_of(a, top, 2, 6, 0), run_of(b, top, 2, 6, 1)]
		arms = a
		hit = forward(f, front, sh, hand, left)
		carry = forward(f, front, sh, hand, left, -5)
	return runs + [crouch] + up + [arms, hit, carry]


CROUCH = []
# poses: the same moves on picture and mask, stacked in 8 channels
both = np.dstack([np.asarray(sheet), mask])
wide = np.zeros((both.shape[0], FW * 48, 8), np.uint8)
wide[:, :both.shape[1]] = both
for row in range(len(BODIES)):
	ys = slice(row * FH, row * FH + FH)
	top = crotch_of(both[ys, :FW])
	CROUCH.append(int((FH - FEET_GAP - 4 - top) * 0.75) + 4)
	for col in range(4):
		f = both[ys, col * FW:(col + 1) * FW]
		for pose in (0, 1):
			x = (4 + pose * 4 + col) * FW
			wide[ys, x:x + FW] = step_of(f, top, 1 if col < 2 else 2, 2 if col < 2 else 1, pose)
		wide[ys, (12 + col) * FW:(13 + col) * FW] = seat_of(f, SIT[row])
		for i, g in enumerate(more_poses(col, f, both[ys, :FW], top, CROUCH[-1])):
			x = (16 + i * 4 + col) * FW
			wide[ys, x:x + FW] = g
wide[..., 7] = 255
with open('assets/sprites/villager/hair.json') as f:
	hair = json.load(f)
hair['crouch'] = CROUCH   # rows the head goes down when crouching (D-170)
with open('assets/sprites/villager/hair.json', 'w') as f:
	json.dump(hair, f, indent=1)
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
