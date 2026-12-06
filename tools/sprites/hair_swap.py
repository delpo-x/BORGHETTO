"""Puts a new head (hairstyle or bald) on a master body view (D-068).
usage: python tools/sprites/hair_swap.py <gemini.png> <master view.png> <out.png> [rows]
Converts the Gemini image to native pixels (gemini_to_native.py), removes the
white background, then keeps its rows above `rows` (head, hair, neck) and the
master's rows below, so the body stays identical to the master. The two are
aligned by the feet and by the centre of the legs."""
import os
import subprocess
import sys
import tempfile
from PIL import Image, ImageDraw


def native(src):
	tmp = tempfile.mkdtemp()
	subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gemini_to_native.py'), src, tmp],
	               check=True, stdout=subprocess.DEVNULL)
	a = Image.open(os.path.join(tmp, 'native_q.png')).convert('RGBA')
	for c in [(0, 0), (a.width - 1, 0), (0, a.height - 1), (a.width - 1, a.height - 1)]:
		ImageDraw.floodfill(a, c, (0, 0, 0, 0), thresh=60)
	return a.crop(a.getbbox())


def _legs_mid(im):
	b = im.crop((0, im.height - 12, im.width, im.height)).getbbox()
	return (b[0] + b[2]) / 2


def swap(a, m, rows):
	"""Head of `a` (rows above `rows`, in m's rows) on the body of `m`. Returns
	(image, x of m's left edge in it, y of m's top in it)."""
	m = m.crop(m.getbbox())
	dy = m.height - a.height
	dx = round(_legs_mid(m) - _legs_mid(a))
	W = max(m.width, a.width) + 2 * abs(dx) + 4
	top = max(0, -dy)
	res = Image.new('RGBA', (W, m.height + top), (0, 0, 0, 0))
	ox = (W - m.width) // 2
	res.alpha_composite(a.crop((0, 0, a.width, rows - dy)), (ox + dx, top + dy))
	res.alpha_composite(m.crop((0, rows, m.width, m.height)), (ox, top + rows))
	box = res.getbbox()
	return res.crop(box), ox - box[0], top - box[1]


if __name__ == '__main__':
	src, master, out = sys.argv[1:4]
	rows = int(sys.argv[4]) if len(sys.argv) > 4 else 42
	res, mx, my = swap(native(src), Image.open(master).convert('RGBA'), rows)
	res.save(out)
	print(out, res.size, 'master at', mx, my)
