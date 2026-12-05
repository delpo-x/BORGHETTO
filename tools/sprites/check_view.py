"""Checks a body view against the master's view of the same side: size, head
(rows 0..HEAD-1 must have the same outline and colours, after the best
horizontal shift) and, optionally, the outline widths of another view of the
same body. Writes a side-by-side preview at x6.
Usage, from the project root:
  python tools/sprites/check_view.py <new.png> <master view.png> <preview.png> [<same body, other view.png>]"""
import sys
import numpy as np
from PIL import Image

HEAD = 30

new, master = (Image.open(p).convert('RGBA') for p in sys.argv[1:3])
preview = sys.argv[3]
other = Image.open(sys.argv[4]).convert('RGBA') if len(sys.argv) > 4 else None
A, M = np.asarray(new).astype(int), np.asarray(master).astype(int)
print('size new %dx%d, master %dx%d' % (new.width, new.height, master.width, master.height))
best = None
for off in range(-8, new.width - master.width + 9):
	alpha = colour = 0
	for x in range(master.width):
		xa = x + off
		ma = M[:HEAD, x, 3] > 0
		if 0 <= xa < new.width:
			na = A[:HEAD, xa, 3] > 0
			both = ma & na
			colour += int((np.abs(A[:HEAD, xa, :3] - M[:HEAD, x, :3]).sum(-1)[both] > 60).sum())
		else:
			na = np.zeros(HEAD, bool)
		alpha += int((ma != na).sum())
	if best is None or (alpha, colour) < best[:2]:
		best = (alpha, colour, off)
print('head: %d outline px differ, %d colour px differ (shift %d)' % best)
if other is not None:
	O = np.asarray(other)
	print('other w', ' '.join('%2d' % v for v in (O[..., 3] > 0).sum(1)[30::3]))
print('new   w', ' '.join('%2d' % v for v in (A[..., 3] > 0).sum(1)[30::3]))
ims = [master] + ([other] if other is not None else []) + [new]
W = sum(i.width for i in ims) + 8 * len(ims) + 4
o = Image.new('RGBA', (W, 78), (200, 195, 180, 255))
x = 4
for i in ims:
	o.alpha_composite(i, (x, 76 - i.height))
	x += i.width + 8
o.resize((W * 6, 78 * 6), Image.NEAREST).save(preview)
