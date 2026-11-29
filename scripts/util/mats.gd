class_name Mats
## Cached materials. Textures are generated procedurally (no art assets needed yet)
## and use nearest-neighbour filtering for a chunky, Doom-like look.

static var _cache := {}


static func _base() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.metallic_specular = 0.1
	return m


static func solid(color: Color) -> StandardMaterial3D:
	var key := "solid_" + color.to_html()
	if not _cache.has(key):
		var m := _base()
		m.albedo_color = color
		_cache[key] = m
	return _cache[key]


static func emissive(color: Color, energy := 1.0) -> StandardMaterial3D:
	var key := "emi_%s_%s" % [color.to_html(), energy]
	if not _cache.has(key):
		var m := _base()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]


static func glass(color: Color) -> StandardMaterial3D:
	var key := "glass_" + color.to_html()
	if not _cache.has(key):
		var m := _base()
		m.albedo_color = color
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cache[key] = m
	return _cache[key]


## World-space (triplanar) textured material: tiles correctly on a box of any size.
static func _textured(key: String, base: Color, variation: float, tile_meters: float, grid := 0) -> StandardMaterial3D:
	if not _cache.has(key):
		var m := _base()
		m.albedo_texture = _noise_texture(base, variation, grid)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		var s := 1.0 / tile_meters
		m.uv1_scale = Vector3(s, s, s)
		_cache[key] = m
	return _cache[key]


## Object-space triplanar (texture sticks to the object, so it works on props that move).
static func _textured_local(key: String, tex: Texture2D, tile_meters: float) -> StandardMaterial3D:
	if not _cache.has(key):
		var m := _base()
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_world_triplanar = false
		var s := 1.0 / tile_meters
		m.uv1_scale = Vector3(s, s, s)
		_cache[key] = m
	return _cache[key]


static func wood() -> StandardMaterial3D:
	if not _cache.has("wood_tex"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		var base := Color(0.80, 0.70, 0.54)
		for y in 64:
			var band := 1.0 + 0.05 * sin(y * 0.9) + rng.randf_range(-0.02, 0.02)
			for x in 64:
				var v := band * (1.0 + 0.03 * sin(x * 0.25 + y * 0.1)) + rng.randf_range(-0.015, 0.015)
				img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v))
		img.generate_mipmaps()
		_cache["wood_tex"] = ImageTexture.create_from_image(img)
	return _textured_local("wood", _cache["wood_tex"], 0.8)


## Glowing screen for monitors: five different office applications (generic look-alikes, no logos).
## variant 0 = word processor, 1 = spreadsheet, 2 = presentation, 3 = e-mail, 4 = video call.
static func screen(variant := 0) -> StandardMaterial3D:
	var v := variant % 5
	var key := "screen_%d" % v
	if not _cache.has(key):
		var img := Image.create(160, 90, false, Image.FORMAT_RGB8)
		match v:
			0: _scr_word(img)
			1: _scr_sheet(img)
			2: _scr_slides(img)
			3: _scr_mail(img)
			4: _scr_call(img)
		var m := _base()
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission_texture = ImageTexture.create_from_image(img)
		m.emission_energy_multiplier = 0.9
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_cache[key] = m
	return _cache[key]


const GLYPHS := {
	"W": ["X...X", "X...X", "X...X", "X.X.X", "X.X.X", "XX.XX", "X...X"],
	"X": ["X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"],
	"P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
	"O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
	"T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
}


static func _glyph(img: Image, x: int, y: int, letter: String, c: Color) -> void:
	var rows: Array = GLYPHS[letter]
	for r in rows.size():
		for col in 5:
			if rows[r][col] == "X":
				img.set_pixel(x + col, y + r, c)


static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, c)


## Rows of grey "text" lines.
static func _lines(img: Image, x: int, y: int, w: int, count: int, step: int, c: Color) -> void:
	for k in count:
		_rect(img, x, y + k * step, x + w - (k * 7) % 17, y + k * step + 1, c)


## Title bar with app-coloured tab, an icon letter and the usual window buttons.
static func _frame(img: Image, accent: Color, letter: String) -> void:
	_rect(img, 0, 0, 160, 90, Color(0.93, 0.93, 0.95))
	_rect(img, 0, 0, 160, 8, accent)
	_glyph(img, 2, 1, letter, Color.WHITE)
	_rect(img, 10, 3, 46, 5, accent.lightened(0.55))
	for k in 3:
		_rect(img, 147 + k * 4, 2, 150 + k * 4, 5, accent.lightened(0.7))
	_rect(img, 0, 8, 160, 28, Color(0.97, 0.97, 0.98))
	for k in 6:
		_rect(img, 4 + k * 14, 10, 14 + k * 14, 12, Color(0.55, 0.55, 0.6) if k else accent)
	for k in 9:
		_rect(img, 4 + k * 11, 15, 12 + k * 11, 25, Color(0.88, 0.89, 0.92))
		_rect(img, 6 + k * 11, 17, 10 + k * 11, 21, accent.lightened(0.25 * (k % 3)))
	_rect(img, 0, 84, 160, 90, accent)
	_rect(img, 4, 86, 30, 88, accent.lightened(0.6))


static func _scr_word(img: Image) -> void:
	var blue := Color(0.17, 0.34, 0.60)
	_frame(img, blue, "W")
	_rect(img, 0, 28, 160, 84, Color(0.74, 0.76, 0.80))
	_rect(img, 34, 30, 126, 84, Color.WHITE)
	_rect(img, 40, 34, 92, 38, blue)  # heading
	_lines(img, 40, 42, 76, 7, 4, Color(0.55, 0.55, 0.58))
	_rect(img, 40, 72, 66, 82, Color(0.72, 0.82, 0.95))
	_rect(img, 44, 76, 52, 82, Color(0.35, 0.55, 0.8))
	_lines(img, 70, 72, 46, 3, 4, Color(0.55, 0.55, 0.58))


static func _scr_sheet(img: Image) -> void:
	var green := Color(0.13, 0.45, 0.27)
	_frame(img, green, "X")
	_rect(img, 0, 28, 160, 35, Color.WHITE)
	_rect(img, 3, 29, 12, 34, Color(0.85, 0.85, 0.88))
	_rect(img, 16, 29, 150, 34, Color(0.95, 0.95, 0.97))
	_rect(img, 0, 35, 160, 84, Color.WHITE)
	_rect(img, 0, 35, 160, 41, Color(0.88, 0.89, 0.9))
	_rect(img, 0, 35, 10, 84, Color(0.88, 0.89, 0.9))
	for cx in range(10, 160, 20):
		_rect(img, cx, 35, cx + 1, 84, Color(0.8, 0.8, 0.82))
	for cy in range(41, 84, 6):
		_rect(img, 0, cy, 160, cy + 1, Color(0.8, 0.8, 0.82))
	for r in 7:  # numbers
		for c in 3:
			_rect(img, 14 + c * 20, 43 + r * 6, 22 + c * 20 - (r * c) % 5, 45 + r * 6, Color(0.3, 0.3, 0.35))
	_rect(img, 30, 55, 51, 62, green)  # selected cell: green frame
	_rect(img, 31, 56, 50, 61, Color.WHITE)
	_rect(img, 76, 42, 156, 82, Color.WHITE)  # chart
	_rect(img, 76, 42, 156, 43, Color(0.7, 0.7, 0.72))
	for k in 7:
		var h := 8 + (k * 13) % 24
		_rect(img, 82 + k * 10, 78 - h, 89 + k * 10, 78, green if k % 2 == 0 else Color(0.35, 0.65, 0.45))


static func _scr_slides(img: Image) -> void:
	var orange := Color(0.82, 0.28, 0.15)
	_frame(img, orange, "P")
	_rect(img, 0, 28, 30, 84, Color(0.85, 0.85, 0.87))
	for k in 3:  # thumbnails
		_rect(img, 4, 31 + k * 17, 26, 44 + k * 17, orange if k == 0 else Color(0.6, 0.6, 0.62))
		_rect(img, 5, 32 + k * 17, 25, 43 + k * 17, Color.WHITE)
		_rect(img, 7, 34 + k * 17, 17, 36 + k * 17, Color(0.3, 0.3, 0.35))
	_rect(img, 30, 28, 160, 84, Color(0.78, 0.78, 0.8))
	_rect(img, 38, 31, 152, 74, Color.WHITE)
	_rect(img, 46, 36, 118, 42, Color(0.2, 0.2, 0.25))  # title
	_lines(img, 46, 47, 60, 3, 4, Color(0.5, 0.5, 0.55))
	_disc(img, 132, 56, 10, orange)
	_disc(img, 132, 56, 5, Color.WHITE)
	for k in 4:
		_rect(img, 48 + k * 9, 70 - (6 + k * 3), 54 + k * 9, 70, Color(0.95, 0.6, 0.4))
	_rect(img, 30, 76, 160, 84, Color(0.95, 0.95, 0.96))
	_lines(img, 36, 78, 70, 2, 3, Color(0.6, 0.6, 0.65))


static func _scr_mail(img: Image) -> void:
	var blue := Color(0.0, 0.47, 0.83)
	_frame(img, blue, "O")
	_rect(img, 0, 28, 32, 84, Color(0.92, 0.93, 0.95))
	for k in 6:
		if k == 0:
			_rect(img, 0, 30, 32, 37, Color(0.78, 0.87, 0.98))
		_rect(img, 5, 32 + k * 8, 24 - (k * 5) % 8, 34 + k * 8, Color(0.4, 0.4, 0.45))
	_rect(img, 32, 28, 33, 84, Color(0.8, 0.8, 0.83))
	_rect(img, 33, 28, 86, 84, Color.WHITE)
	for k in 6:
		var y := 29 + k * 9
		if k % 2 == 0:
			_rect(img, 33, y, 36, y + 8, blue)
		_rect(img, 38, y + 1, 70, y + 3, Color(0.15, 0.15, 0.2) if k % 2 == 0 else Color(0.5, 0.5, 0.55))
		_rect(img, 38, y + 4, 80 - (k * 9) % 14, y + 5, Color(0.65, 0.65, 0.7))
		_rect(img, 33, y + 8, 86, y + 9, Color(0.9, 0.9, 0.92))
	_rect(img, 86, 28, 87, 84, Color(0.8, 0.8, 0.83))
	_rect(img, 87, 28, 160, 84, Color.WHITE)
	_disc(img, 96, 38, 5, blue)
	_rect(img, 105, 34, 140, 37, Color(0.2, 0.2, 0.25))
	_rect(img, 105, 39, 130, 41, Color(0.6, 0.6, 0.65))
	_lines(img, 92, 50, 62, 7, 4, Color(0.55, 0.55, 0.6))
	_rect(img, 92, 76, 118, 82, Color(0.9, 0.92, 0.96))


static func _scr_call(img: Image) -> void:
	var purple := Color(0.38, 0.39, 0.65)
	_rect(img, 0, 0, 160, 90, Color(0.12, 0.12, 0.16))
	_rect(img, 0, 0, 160, 8, Color(0.27, 0.27, 0.5))
	_glyph(img, 2, 1, "T", Color.WHITE)
	_rect(img, 10, 3, 60, 5, Color(0.7, 0.7, 0.9))
	_rect(img, 0, 8, 12, 90, Color(0.2, 0.2, 0.32))
	for k in 5:
		_rect(img, 3, 12 + k * 11, 9, 18 + k * 11, purple if k == 1 else Color(0.5, 0.5, 0.7))
	var tiles := [Vector2i(16, 12), Vector2i(86, 12), Vector2i(16, 44), Vector2i(86, 44)]
	var cols := [Color(0.9, 0.5, 0.2), Color(0.3, 0.7, 0.5), Color(0.7, 0.4, 0.8), Color(0.3, 0.55, 0.9)]
	for k in 4:
		var t: Vector2i = tiles[k]
		_rect(img, t.x, t.y, t.x + 66, t.y + 30, Color(0.22, 0.22, 0.27))
		if k == 1:  # active speaker
			_rect(img, t.x, t.y, t.x + 66, t.y + 1, Color(0.3, 0.9, 0.4))
			_rect(img, t.x, t.y + 29, t.x + 66, t.y + 30, Color(0.3, 0.9, 0.4))
			_rect(img, t.x, t.y, t.x + 1, t.y + 30, Color(0.3, 0.9, 0.4))
			_rect(img, t.x + 65, t.y, t.x + 66, t.y + 30, Color(0.3, 0.9, 0.4))
		_disc(img, t.x + 33, t.y + 14, 8, cols[k])
		_rect(img, t.x + 2, t.y + 25, t.x + 22, t.y + 27, Color(0.7, 0.7, 0.75))
	_rect(img, 12, 78, 160, 90, Color(0.18, 0.18, 0.23))
	for k in 4:
		_disc(img, 60 + k * 14, 84, 4, Color(0.4, 0.4, 0.46))
	_rect(img, 118, 81, 134, 87, Color(0.8, 0.15, 0.2))


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(maxi(y0, 0), mini(y1, img.get_height())):
		for x in range(maxi(x0, 0), mini(x1, img.get_width())):
			img.set_pixel(x, y, c)


## Soft round sprite for smoke / powder clouds (billboarded, vertex-colour tinted).
static func puff() -> StandardMaterial3D:
	if not _cache.has("puff"):
		const S := 64
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		for y in S:
			for x in S:
				var d := Vector2(x - S / 2.0 + 0.5, y - S / 2.0 + 0.5).length() / (S / 2.0)
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.particles_anim_h_frames = 1
		m.particles_anim_v_frames = 1
		m.particles_anim_loop = false
		m.albedo_texture = ImageTexture.create_from_image(img)
		_cache["puff"] = m
	return _cache["puff"]


## Irregular dark-red stain (lit, alpha-blended) in four pre-generated shapes: blotch with a few satellite droplets.
static func blood(variant: int) -> StandardMaterial3D:
	var v := absi(variant) % 4
	var key := "blood_%d" % v
	if not _cache.has(key):
		const S := 64
		var rng := RandomNumberGenerator.new()
		rng.seed = 7100 + v
		var ph1 := rng.randf() * TAU
		var ph2 := rng.randf() * TAU
		var ph3 := rng.randf() * TAU
		var drops: Array = []
		for i in 8:
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(0.55, 0.9)
			drops.append({"p": Vector2(cos(ang), sin(ang)) * dist, "r": rng.randf_range(0.035, 0.09)})
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		for y in S:
			for x in S:
				var u := Vector2((x + 0.5) / S * 2.0 - 1.0, (y + 0.5) / S * 2.0 - 1.0)
				var d := u.length()
				var th := atan2(u.y, u.x)
				var edge := 0.40 + 0.12 * sin(3.0 * th + ph1) + 0.08 * sin(5.0 * th + ph2) + 0.04 * sin(9.0 * th + ph3)
				var a := 1.0 - smoothstep(edge - 0.05, edge + 0.02, d)
				for dr in drops:
					a = maxf(a, 1.0 - smoothstep(dr.r - 0.02, dr.r + 0.01, u.distance_to(dr.p)))
				var wet := clampf(1.0 - d / maxf(edge, 0.1), 0.0, 1.0)
				var c := Color(0.52, 0.03, 0.03).lerp(Color(0.27, 0.01, 0.01), wet)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.93))
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.3
		m.albedo_texture = ImageTexture.create_from_image(img)
		_cache[key] = m
	return _cache[key]



## Spider-web crack decal for glass. variant picks one of a few pre-generated patterns.
static func crack(variant: int) -> StandardMaterial3D:
	var key := "crack_%d" % (variant % 3)
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = _crack_texture(variant % 3)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_cache[key] = m
	return _cache[key]


static func _crack_texture(seed_: int) -> ImageTexture:
	const S := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + seed_
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var c := Vector2(S / 2.0, S / 2.0)
	var spokes := rng.randi_range(9, 13)
	var dirs: Array[Vector2] = []
	var lens: Array[float] = []
	for i in spokes:
		var a := (float(i) + rng.randf_range(-0.3, 0.3)) * TAU / spokes
		dirs.append(Vector2(cos(a), sin(a)))
		lens.append(rng.randf_range(34.0, 62.0))
	for i in spokes:
		_line(img, c, c + dirs[i] * lens[i], 1.0)
		# little side branches
		for b in 2:
			var t := rng.randf_range(0.3, 0.8) * lens[i]
			var start := c + dirs[i] * t
			var side := dirs[i].rotated(rng.randf_range(-0.9, 0.9))
			_line(img, start, start + side * rng.randf_range(6.0, 14.0), 0.8)
	for rad in [8.0, 15.0, 24.0, 35.0, 47.0]:
		for i in spokes:
			var j := (i + 1) % spokes
			if rad < lens[i] and rad < lens[j]:
				var p0: Vector2 = c + dirs[i] * rad * rng.randf_range(0.85, 1.15)
				var p1: Vector2 = c + dirs[j] * rad * rng.randf_range(0.85, 1.15)
				_line(img, p0, p1, 0.9)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _line(img: Image, a: Vector2, b: Vector2, alpha: float) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		var x := int(p.x)
		var y := int(p.y)
		if x < 0 or y < 0 or x >= img.get_width() - 1 or y >= img.get_height() - 1:
			continue
		img.set_pixel(x, y, Color(0.92, 0.97, 1.0, alpha))
		var soft := Color(0.85, 0.95, 1.0, alpha * 0.45)
		for off in [Vector2i(1, 0), Vector2i(0, 1)]:
			var q: Color = img.get_pixel(x + off.x, y + off.y)
			if q.a < soft.a:
				img.set_pixel(x + off.x, y + off.y, soft)


static func _tile_material(key: String, c1: Color, c2: Color, grout: Color, per_side: int) -> StandardMaterial3D:
	if not _cache.has(key):
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		var ts := 32 / per_side
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for y in 32:
			for x in 32:
				var c := c1 if ((x / ts) + (y / ts)) % 2 == 0 else c2
				var v := 1.0 + rng.randf_range(-0.02, 0.02)
				c = Color(c.r * v, c.g * v, c.b * v)
				if x % ts == 0 or y % ts == 0:
					c = grout
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		var m := _base()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE
		_cache[key] = m
	return _cache[key]


static func marble() -> StandardMaterial3D:  # lobby floor, 0.5 m tiles
	return _tile_material("marble", Color(0.88, 0.86, 0.80), Color(0.72, 0.70, 0.64), Color(0.48, 0.46, 0.42), 2)


static func bath_tiles() -> StandardMaterial3D:  # toilets, 0.25 m tiles
	return _tile_material("bath", Color(0.92, 0.95, 0.96), Color(0.84, 0.90, 0.94), Color(0.58, 0.64, 0.68), 4)


static func vinyl() -> StandardMaterial3D:  # canteen floor
	return _tile_material("vinyl", Color(0.50, 0.60, 0.54), Color(0.43, 0.53, 0.48), Color(0.30, 0.36, 0.34), 2)


static func carpet() -> StandardMaterial3D:
	return _textured("carpet", Color(0.28, 0.32, 0.40), 0.10, 1.0)


static func wall() -> StandardMaterial3D:
	return _textured("wall", Color(0.80, 0.78, 0.70), 0.03, 2.0)


static func ceiling() -> StandardMaterial3D:
	return _textured("ceiling", Color(0.86, 0.86, 0.84), 0.02, 0.6, 32)


static func _noise_texture(base: Color, variation: float, grid: int) -> ImageTexture:
	const SIZE := 32
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var v := 1.0 + rng.randf_range(-variation, variation)
			var c := Color(base.r * v, base.g * v, base.b * v)
			if grid > 0 and (x % grid == 0 or y % grid == 0):
				c = c.darkened(0.22)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
