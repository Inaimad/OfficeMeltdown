class_name Sfx
## Placeholder sounds synthesised at runtime (no audio assets yet).

static var _cache := {}


static func shot() -> AudioStreamWAV:
	return _cached("shot", 0.25, 22.0, 90.0, 0.7)


static func shotgun() -> AudioStreamWAV:
	return _cached("shotgun", 0.5, 11.0, 55.0, 0.8)


static func pump() -> AudioStreamWAV:
	return _cached("pump", 0.07, 70.0, 260.0, 0.45)


static func glass_crack() -> AudioStreamWAV:
	return _cached("glass_crack", 0.09, 40.0, 2300.0, 0.4)


static func glass_break() -> AudioStreamWAV:
	return _cached("glass_break", 0.7, 6.0, 3200.0, 0.75)


static func hit() -> AudioStreamWAV:
	return _cached("hit", 0.07, 60.0, 600.0, 0.6)


static func smash() -> AudioStreamWAV:
	return _cached("smash", 0.45, 9.0, 70.0, 0.85)


static func _cached(key: String, duration: float, decay: float, tone_hz: float, noise_amt: float) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _synth(duration, decay, tone_hz, noise_amt)
	return _cache[key]


static func _synth(duration: float, decay: float, tone_hz: float, noise_amt: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(duration * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := (rng.randf() * 2.0 - 1.0) * noise_amt + sin(TAU * tone_hz * t) * (1.0 - noise_amt)
		s *= exp(-t * decay)
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


static func play_2d(parent: Node, stream: AudioStream, volume_db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func play_3d(parent: Node, stream: AudioStream, pos: Vector3, volume_db := 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
