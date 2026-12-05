"""Makes a taller or shorter version of a body sprite by repeating or removing
whole pixel rows where the silhouette runs straight (same outline as the row
above), half in the torso and half in the legs. The head (rows 0-31) and the
feet never change, so every height keeps the master's face and shoes.
Usage, from the project root:
  python tools/sprites/body_height.py <in.png> <delta rows, e.g. 6 or -6> <out.png>"""
import sys
import numpy as np
from PIL import Image

HEAD_ROWS = 32
TORSO = range(36, 56)
LEGS = range(56, 68)


def straight_rows(a, rows):
	alpha = a[..., 3] > 0
	return [y for y in rows if (alpha[y] == alpha[y - 1]).all()]


def spread(rows, n):
	"""n rows taken evenly from the list."""
	if n <= 0:
		return []
	if n > len(rows):
		raise SystemExit('not enough straight rows: %d wanted, %d found' % (n, len(rows)))
	idx = list(dict.fromkeys(np.linspace(0, len(rows) - 1, n + 2)[1:-1].round().astype(int)))
	# rounding can pick the same row twice: fill up with unused rows
	for i in range(len(rows)):
		if len(idx) >= n:
			break
		if i not in idx:
			idx.append(i)
	return [rows[i] for i in sorted(idx)]


def main():
	src, delta, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
	a = np.asarray(Image.open(src).convert('RGBA'))
	n = abs(delta)
	pick = spread(straight_rows(a, TORSO), n // 2) + spread(straight_rows(a, LEGS), n - n // 2)
	rows = []
	for y in range(a.shape[0]):
		if delta < 0 and y in pick:
			continue
		rows.append(a[y])
		if delta > 0 and y in pick:
			rows.append(a[y])
	b = np.stack(rows)
	Image.fromarray(b, 'RGBA').save(out)
	print('%s: %d -> %d rows, rows %s' % (out, a.shape[0], b.shape[0], sorted(pick)))


main()
