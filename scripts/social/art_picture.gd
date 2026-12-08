extends RefCounted
## The picture of a painting (D-175): 28x20 pixels drawn from its own seed,
## subject, style and quality. A poor hand leaves crooked lines and smudges.

const W := 28
const H := 20
const SKIES := [["f2b6a0", "8a6fa8"], ["bfe0f2", "6fa8d8"], ["dcecf5", "58a0e0"], ["f5b060", "b0506a"], ["4a4a80", "20244a"], ["d0d0cc", "a8acb0"], ["b8c8c8", "708898"], ["e8eef2", "a8b8c8"]]

static var _done := {}


static func texture(a: Dictionary, lights: Array) -> ImageTexture:
	var key := "%s_%d" % [a["id"], int(a["seed"])]
	if not _done.has(key):
		_done[key] = ImageTexture.create_from_image(draw(a, lights))
	return _done[key]


static func draw(a: Dictionary, lights: Array) -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = int(a["seed"])
	var q := float(a["quality"])
	var wrong := clampf((55.0 - q) / 18.0, 0.0, 3.0)
	var off := func() -> int: return roundi(r.randf_range(-wrong, wrong))
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var sky: Array = SKIES[maxi(0, lights.find(a.get("light", ""))) % SKIES.size()]
	for y in H:
		im.fill_rect(Rect2i(0, y, W, 1), Color(sky[1]).lerp(Color(sky[0]), float(y) / H))
	var tint := func(hex: String) -> Color: return Color(hex).lerp(Color.from_hsv(r.randf(), 0.6, 0.8), 0.22)
	match str(a["subject"]):
		"piazza":
			var x := 0
			while x < W:
				var w := r.randi_range(5, 9)
				var top: int = r.randi_range(4, 8) + off.call()
				im.fill_rect(Rect2i(x, top, w, H - top), tint.call(["d89a5a", "c8785a", "e0c080", "b86a50"][r.randi() % 4]))
				im.fill_rect(Rect2i(x, top, w, 1), Color("7a3a2a"))
				for k in range(x + 1, x + w - 1, 3):
					im.fill_rect(Rect2i(k, top + 3 + off.call() / 2, 1, 2), Color("40304a"))
				im.fill_rect(Rect2i(x + w / 2 - 1, 12, 3, 4), Color("503828"))
				x += w
			im.fill_rect(Rect2i(0, 16, W, 4), tint.call("b8a890"))
		"church":
			im.fill_rect(Rect2i(0, 15, W, 5), tint.call("7a9a58"))
			var cx := r.randi_range(7, 16)
			im.fill_rect(Rect2i(cx, 8, 10, 9), tint.call("e0c8a0"))
			for k in 5:
				im.fill_rect(Rect2i(cx + k, 8 - k, 10 - 2 * k, 1), Color("a04838"))
			var tx: int = cx - 5 + off.call()
			var top := r.randi_range(1, 4)
			im.fill_rect(Rect2i(tx, top, 4, 17 - top), tint.call("c88a60"))
			im.fill_rect(Rect2i(tx + 1, top + 2, 2, 2), Color("40304a"))
			im.fill_rect(Rect2i(cx + 4, 13, 2, 4), Color("503828"))
		"vineyard":
			var base := r.randi_range(6, 10)
			var slope := r.randf_range(0.2, 0.5)
			for x in W:
				var y: int = base + roundi(sin(x * slope + r.seed % 7) * 2.0)
				im.fill_rect(Rect2i(x, y, 1, H - y), Color("86a850"))
				for k in range(y + 2, H, 3):
					if (x + k) % 4 != 0:
						im.fill_rect(Rect2i(x, k, 1, 1), tint.call("4a7030"))
		"still_life":
			im.fill(tint.call("a88868"))
			im.fill_rect(Rect2i(0, 13, W, 7), tint.call("704830"))
			im.fill_rect(Rect2i(r.randi_range(3, 8), 6, 5, 8), tint.call("6088a8"))
			for k in r.randi_range(2, 4):
				_disc(im, Vector2(r.randi_range(11, 24), 12 + off.call()), r.randf_range(1.8, 3.0), tint.call(["c83830", "e0a030", "88a838", "803860"][r.randi() % 4]))
		"animal":
			im.fill_rect(Rect2i(0, 14, W, 6), tint.call("88a060"))
			var c: Color = tint.call(["403838", "b87840", "d8d0c0", "888890"][r.randi() % 4])
			var x := r.randi_range(6, 12)
			im.fill_rect(Rect2i(x, 10, 10, 5), c)
			for k in [0, 3, 6, 9]:
				im.fill_rect(Rect2i(x + k, 15, 1, 2 + absi(off.call()) % 2), c)
			_disc(im, Vector2(x + 11, 9 + off.call()), 2.6, c)
			im.fill_rect(Rect2i(x + 9, 5, 1, 2), c)
			im.fill_rect(Rect2i(x + 12, 5, 1, 2), c)
			im.fill_rect(Rect2i(x - 1, 7 + off.call(), 1, 4), c)
		"abstract":
			for k in r.randi_range(5, 9):
				var c := Color.from_hsv(r.randf(), r.randf_range(0.4, 0.9), r.randf_range(0.4, 0.95))
				if r.randf() < 0.5:
					_disc(im, Vector2(r.randi() % W, r.randi() % H), r.randf_range(2.0, 6.0), c)
				else:
					im.fill_rect(Rect2i(r.randi() % W, r.randi() % H, r.randi_range(2, 12), r.randi_range(1, 8)), c)
		_:
			var skin: Color = Color("e8b890").lerp(Color("8a5a3a"), r.randf() * 0.5)
			var hair: Color = [Color("38281c"), Color("805028"), Color("c8a050"), Color("a0a0a0")][absi(hash(a["of"])) % 4]
			im.fill_rect(Rect2i(7, 15, 14, 5), tint.call("506088"))
			im.fill_rect(Rect2i(12, 12, 4, 4), skin)
			_disc(im, Vector2(14, 6), 4.6, hair)
			_disc(im, Vector2(14, 8), 4.0, skin)
			im.set_pixel(12 + clampi(off.call(), -2, 1), 8, Color("202020"))
			im.set_pixel(16 + clampi(off.call(), -1, 2), 8, Color("202020"))
			im.fill_rect(Rect2i(13, 10 + clampi(off.call(), -1, 1), 3, 1), Color("a04040"))
	_style(im, str(a["style"]), r)
	for k in int(wrong * 14.0):
		im.set_pixel(r.randi() % W, r.randi() % H, im.get_pixel(r.randi() % W, r.randi() % H))
	for x in W:
		for y: int in [0, H - 1]:
			im.set_pixel(x, y, Color("6a4526"))
	for y in H:
		for x: int in [0, W - 1]:
			im.set_pixel(x, y, Color("6a4526"))
	return im


static func _disc(im: Image, at: Vector2, radius: float, c: Color) -> void:
	for y in H:
		for x in W:
			if Vector2(x, y).distance_to(at) <= radius:
				im.set_pixel(x, y, c)


static func _style(im: Image, style: String, r: RandomNumberGenerator) -> void:
	var src := im.duplicate() as Image
	for y in H:
		for x in W:
			var c := src.get_pixel(x, y)
			match style:
				"impressionist":
					c = src.get_pixel(clampi(x + r.randi_range(-1, 1), 0, W - 1), clampi(y + r.randi_range(-1, 1), 0, H - 1))
					c = c.lightened(r.randf() * 0.18)
				"geometric":
					c = src.get_pixel(x / 2 * 2, y / 2 * 2)
					c = c.darkened(0.14) if (x / 4 + y / 4) % 2 == 0 else c.lightened(0.06)
				"naive":
					c = Color.from_hsv(c.h, minf(1.0, c.s * 1.6), minf(1.0, c.v * 1.12))
				"dark":
					c = c.darkened(0.45 + 0.02 * absi(x - W / 2))
			im.set_pixel(x, y, c)
