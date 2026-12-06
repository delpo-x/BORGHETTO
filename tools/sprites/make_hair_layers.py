"""Bald women's bodies and hairstyle layers (D-068). Run from the project root,
then build_villager_sheet.py.

Inputs, all Gemini images of the average woman (body_f001) with one view each:
  art_ref/body_master/calvo/f001{,_retro,_destra}_gemini.png   shaved head
  art_ref/body_master/capelli/f001_<style>{,_retro,_destra}_gemini.png
Outputs:
  art_ref/body_master/calvo/altezze/body_f00N<view>_<height>.png  every woman's
    body with the bald head (head from the Gemini image, body below CUT rows
    from the woman's own body), in the three heights
  art_ref/body_master/capelli/strati/<style><view>.png  80 x 88 frames, only
    the hair, placed where the sheet puts the bald average woman's head
The left view is the right view mirrored. Long hair ('lunghi') is cut from the
current body_f001 views, which already have it."""
import os
import subprocess
import sys
import colorsys
import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hair_swap import native, swap

M = 'art_ref/body_master/'
CALVO = M + 'calvo/'
CAPELLI = M + 'capelli/'
FW, FH, FEET_GAP = 80, 88, 2
BUILDS = {'body_f001': 36, 'body_f002': 36, 'body_f003': 38, 'body_f004': 36}   # rows kept from the bald head
NARROW = {'body_f003'}   # shoulders narrower than the bald head's: clip its lowest rows to them
VIEWS = ['', '_retro', '_destra', '_sinistra']
STYLE_CUT = 42


def gemini(path, view):
	"""Native image for a view; the left view mirrors the right one."""
	if view == '_sinistra':
		return ImageOps.mirror(native(path.replace('{v}', '_destra')))
	return native(path.replace('{v}', view))


def frame_pos(im):
	return (FW - im.width) // 2, FH - FEET_GAP - im.height


def skinlike(c):
	h, s, v = colorsys.rgb_to_hsv(*(x / 255 for x in c[:3]))
	return (h <= 0.14 or h >= 0.95) and v >= 0.5 and s <= 0.5


if not os.path.exists(CALVO + 'f001_gemini.png'):
	sys.exit('mancano le teste rasate in ' + CALVO)
os.makedirs(CALVO + 'altezze', exist_ok=True)
os.makedirs(CAPELLI + 'strati', exist_ok=True)

bald_native = {v: gemini(CALVO + 'f001{v}_gemini.png', v) for v in VIEWS}

# bald bodies, three heights
for build, cut in BUILDS.items():
	for v in VIEWS:
		body = Image.open('%s%s%s.png' % (M, build, v)).convert('RGBA')
		out, mx, my = swap(bald_native[v], body, cut)
		if build in NARROW and v in ('', '_retro'):
			b = body.crop(body.getbbox())
			row = np.asarray(b)[cut, :, 3] >= 128
			lo, hi = mx + int(np.where(row)[0].min()) - 1, mx + int(np.where(row)[0].max()) + 1
			px = out.load()
			for y in range(my + 30, my + cut):
				for x in range(out.width):
					if x < lo or x > hi:
						px[x, y] = (0, 0, 0, 0)
			out = out.crop(out.getbbox())
		base = '%saltezze/%s%s_' % (CALVO, build, v)
		out.save(base + 'normale.png')
		for h, d in (('basso', -6), ('alto', 6)):
			subprocess.run([sys.executable, 'tools/sprites/body_height.py', base + 'normale.png', str(d), base + h + '.png'],
			               check=True, stdout=subprocess.DEVNULL)

# hair layers, in the frame of the bald average woman
styles = sorted({f[len('f001_'):].split('_')[0] for f in os.listdir(CAPELLI) if f.startswith('f001_') and f.endswith('_gemini.png')})
def complete(style):
	return all(os.path.exists('%sf001_%s%s_gemini.png' % (CAPELLI, style, v)) for v in ['', '_retro', '_destra'])


for s in [s for s in styles if not complete(s)]:
	print('stile incompleto, saltato:', s)
styles = ['lunghi'] + [s for s in styles if s != 'lunghi' and complete(s)]
for style in styles:
	for v in VIEWS:
		master = Image.open('%sbody_f001%s.png' % (M, v)).convert('RGBA')
		bald, bmx, bmy = swap(bald_native[v], master, STYLE_CUT)
		if style == 'lunghi':
			m = master.crop(master.getbbox())
			styled, smx, smy = m, 0, 0
		else:
			src = CAPELLI + 'f001_' + style + '{v}_gemini.png'
			if not os.path.exists(src.replace('{v}', '_destra' if v == '_sinistra' else v)):
				sys.exit('manca ' + src.replace('{v}', v))
			styled, smx, smy = swap(gemini(src, v), master, STYLE_CUT)
		bx, by = frame_pos(bald)
		B = Image.new('RGBA', (FW, FH))
		B.alpha_composite(bald, (bx, by))
		S = Image.new('RGBA', (FW + 40, FH + 40))   # room for hair beyond the frame, cut later
		S.alpha_composite(styled, (bx + bmx - smx + 20, by + bmy - smy + 20))
		S = S.crop((20, 20, 20 + FW, 20 + FH))
		s, b = np.asarray(S).astype(int), np.asarray(B).astype(int)
		limit = by + bmy + STYLE_CUT
		layer = np.zeros_like(s)
		for y in range(min(limit, FH)):
			for x in range(FW):
				if s[y, x, 3] < 128:
					continue
				# below the head only hair hanging outside the body counts: neck and
				# shoulders differ between the Gemini images
				if b[y, x, 3] < 128 or (y < by + bmy + 33 and np.abs(s[y, x, :3] - b[y, x, :3]).sum() > 60 and not skinlike(s[y, x])):
					layer[y, x] = s[y, x]
		# scalp of the bald head sticking out of a narrower hairstyle: cover it
		# with the nearest hair (its outline stays the bald head's outline)
		top = by + bmy
		filled = layer.copy()
		for y in range(top, min(top + 20, FH)):
			for x in range(FW):
				if b[y, x, 3] < 128 or s[y, x, 3] >= 128 or layer[y, x, 3] > 0:
					continue
				if max(b[y, x, :3]) < 60:
					filled[y, x] = b[y, x]
					continue
				near = [(abs(dy) + abs(dx), tuple(layer[y + dy, x + dx])) for dy in range(-3, 4) for dx in range(-3, 4)
				        if 0 <= y + dy < FH and 0 <= x + dx < FW and layer[y + dy, x + dx, 3] > 0 and max(layer[y + dy, x + dx, :3]) >= 60]
				if near:
					filled[y, x] = min(near)[1]
		layer = filled
		Image.fromarray(layer.astype(np.uint8), 'RGBA').save('%sstrati/%s%s.png' % (CAPELLI, style, v))
print('stili', styles)
