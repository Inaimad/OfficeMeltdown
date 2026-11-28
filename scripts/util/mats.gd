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
