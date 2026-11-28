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


## Glowing desktop picture for monitors.
static func screen() -> StandardMaterial3D:
	if not _cache.has("screen"):
		var img := Image.create(64, 36, false, Image.FORMAT_RGB8)
		for y in 36:
			var t := float(y) / 35.0
			var c := Color(0.10, 0.32, 0.60).lerp(Color(0.22, 0.52, 0.82), t)
			for x in 64:
				img.set_pixel(x, y, c)
		_rect(img, 6, 4, 38, 26, Color(0.85, 0.87, 0.9))
		_rect(img, 6, 4, 38, 7, Color(0.05, 0.15, 0.45))
		_rect(img, 28, 12, 60, 31, Color(0.93, 0.93, 0.93))
		_rect(img, 28, 12, 60, 15, Color(0.45, 0.10, 0.10))
		for k in 4:
			_rect(img, 31, 18 + k * 3, 56 - k * 4, 19 + k * 3, Color(0.55, 0.55, 0.6))
		_rect(img, 0, 33, 64, 36, Color(0.7, 0.7, 0.72))
		_rect(img, 1, 34, 9, 36, Color(0.2, 0.6, 0.25))
		var m := _base()
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission_texture = ImageTexture.create_from_image(img)
		m.emission_energy_multiplier = 0.9
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_cache["screen"] = m
	return _cache["screen"]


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
