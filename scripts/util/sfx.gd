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


## Soft footstep on carpet; i picks one of four variants so steps don't sound identical.
static func step(i: int) -> AudioStreamWAV:
	return _cached("step%d" % (i % 4), 0.12, 34.0, 62.0 + (i % 4) * 9.0, 0.8, 11 + (i % 4), 0.1)


static func land() -> AudioStreamWAV:
	return _cached("land", 0.22, 20.0, 52.0, 0.7, 3, 0.09)


static func hiss() -> AudioStreamWAV:
	return _cached("hiss", 1.7, 1.5, 0.0, 1.0, 5, 0.85)


## Jump grunt. Drop your own sound into res://assets/audio/jump.ogg (or .wav / .mp3) to replace it.
static func jump() -> AudioStream:
	var custom := _from_assets("jump")
	if custom != null:
		return custom
	if not _cache.has("jump"):
		_cache["jump"] = _grunt()
	return _cache["jump"]


## Synthesised "ugh" used when a person is hit (pitch it up or down per voice).
static func grunt() -> AudioStream:
	if not _cache.has("grunt"):
		_cache["grunt"] = _grunt()
	return _cache["grunt"]


static func _from_assets(sound_name: String) -> AudioStream:
	for ext in ["ogg", "wav", "mp3"]:
		var path := "res://assets/audio/%s.%s" % [sound_name, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## A short "hup": a falling buzzy voice (sawtooth) through two vowel-like resonances plus a little breath.
static func _grunt() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.30
	var n := int(dur * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var low1 := 0.0
	var band1 := 0.0
	var low2 := 0.0
	var band2 := 0.0
	var k1 := 2.0 * sin(PI * 640.0 / rate)
	var k2 := 2.0 * sin(PI * 1150.0 / rate)
	for i in n:
		var t := float(i) / rate
		phase = fmod(phase + lerpf(175.0, 108.0, t / dur) / rate, 1.0)
		var src := (phase * 2.0 - 1.0) * 0.85 + (rng.randf() * 2.0 - 1.0) * 0.3
		low1 += k1 * band1
		var high1 := src - low1 - 0.22 * band1
		band1 += k1 * high1
		low2 += k2 * band2
		var high2 := src - low2 - 0.22 * band2
		band2 += k2 * high2
		var env := minf(t / 0.03, 1.0) * exp(-t * 7.5)
		samples[i] = (band1 + 0.6 * band2) * env
	return _to_wav(samples, 0.85, rate, true)


static func boom() -> AudioStreamWAV:
	return _cached("boom", 1.5, 3.0, 36.0, 0.9, 41, 0.16)


static func thud() -> AudioStreamWAV:
	return _cached("thud", 0.1, 50.0, 160.0, 0.5, 42, 0.3)


static func pin() -> AudioStreamWAV:
	return _cached("pin", 0.07, 60.0, 1400.0, 0.5, 43)


static func whoosh() -> AudioStreamWAV:
	return _cached("whoosh", 0.3, 9.0, 0.0, 1.0, 44, 0.25)


static func door() -> AudioStreamWAV:
	return _cached("door", 0.5, 5.0, 140.0, 0.45, 51, 0.2)


static func door_shut() -> AudioStreamWAV:
	return _cached("door_shut", 0.18, 24.0, 90.0, 0.5, 55, 0.3)


static func ding() -> AudioStreamWAV:
	return _cached("ding", 1.3, 2.6, 1318.0, 0.0)


static func rumble() -> AudioStreamWAV:
	return _cached("rumble", 2.4, 0.15, 0.0, 1.0, 56, 0.04)


static func flush() -> AudioStreamWAV:
	return _cached("flush", 2.6, 0.9, 0.0, 1.0, 52, 0.45)


static func pour() -> AudioStreamWAV:
	return _cached("pour", 1.6, 1.6, 0.0, 1.0, 53, 0.55)


static func clunk() -> AudioStreamWAV:
	return _cached("clunk", 0.16, 22.0, 110.0, 0.4, 54, 0.4)


## Running water, as a seamless loop.
static func water_loop() -> AudioStreamWAV:
	if not _cache.has("water_loop"):
		var rate := 22050
		var n := rate
		var rng := RandomNumberGenerator.new()
		rng.seed = 61
		var samples := PackedFloat32Array()
		samples.resize(n)
		var lp := 0.0
		for i in n:
			lp += 0.5 * ((rng.randf() * 2.0 - 1.0) - lp)
			samples[i] = lp
		var w := _to_wav(samples, 0.5, rate, true)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
		_cache["water_loop"] = w
	return _cache["water_loop"]


## Access denied / wrong answer.
static func denied() -> AudioStreamWAV:
	return _cached("denied", 0.35, 5.0, 150.0, 0.12)


## The finale: a slow, wobbling, detuned drone that swells (10 s).
static func psy() -> AudioStreamWAV:
	if not _cache.has("psy"):
		var rate := 22050
		var n := rate * 10
		var samples := PackedFloat32Array()
		samples.resize(n)
		for i in n:
			var t := float(i) / rate
			var k := minf(t / 4.5, 1.0)
			var vib := sin(TAU * 5.5 * t) * (6.0 + k * 34.0)
			var s := sin(TAU * (110.0 + vib) * t)
			s += 0.7 * sin(TAU * (165.5 + vib * 1.5) * t + sin(t * 3.0) * 2.0)
			s += 0.5 * sin(TAU * (220.0 * (1.0 + 0.12 * sin(t * 0.7)) + vib * 2.0) * t)
			s += k * 0.55 * sin(TAU * (880.0 + 300.0 * sin(TAU * 0.4 * t)) * t) * (0.5 + 0.5 * sin(TAU * 3.0 * t))
			samples[i] = s * minf(t, 1.0) * (1.0 if t < 9.0 else 10.0 - t)
		_cache["psy"] = _to_wav(samples, 0.7, rate, true)
	return _cache["psy"]


static func click() -> AudioStreamWAV:
	return _cached("click", 0.04, 90.0, 1900.0, 0.35)


static func mag_out() -> AudioStreamWAV:
	return _cached("mag_out", 0.10, 45.0, 650.0, 0.5, 21)


static func mag_in() -> AudioStreamWAV:
	return _cached("mag_in", 0.14, 28.0, 480.0, 0.45, 22)


static func slide() -> AudioStreamWAV:
	return _cached("slide", 0.12, 30.0, 1100.0, 0.55, 23)


static func shell_in() -> AudioStreamWAV:
	return _cached("shell_in", 0.09, 40.0, 900.0, 0.4, 24)


static func splat() -> AudioStreamWAV:
	return _cached("splat", 0.28, 14.0, 90.0, 0.8, 31, 0.3)


static func hit() -> AudioStreamWAV:
	return _cached("hit", 0.07, 60.0, 600.0, 0.6)


static func smash() -> AudioStreamWAV:
	return _cached("smash", 0.45, 9.0, 70.0, 0.85)


static func _cached(key: String, duration: float, decay: float, tone_hz: float, noise_amt: float, seed_ := 7, lowpass := 1.0) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _synth(duration, decay, tone_hz, noise_amt, seed_, lowpass)
	return _cache[key]


static func _synth(duration: float, decay: float, tone_hz: float, noise_amt: float, seed_ := 7, lowpass := 1.0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(duration * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var s := (rng.randf() * 2.0 - 1.0) * noise_amt + sin(TAU * tone_hz * t) * (1.0 - noise_amt)
		lp += lowpass * (s - lp)  # one-pole low-pass (1.0 = off)
		samples[i] = lp * exp(-t * decay)
	return _to_wav(samples, 0.8, rate, lowpass < 0.99)  # low-passed sounds are quiet: normalise them


static func _to_wav(samples: PackedFloat32Array, peak: float, rate := 22050, normalize := false) -> AudioStreamWAV:
	var top := 0.0001
	for v in samples:
		top = maxf(top, absf(v))
	var gain := peak / top if normalize else 1.0
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 30000.0))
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


static func play_3d(parent: Node, stream: AudioStream, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.position = parent.to_local(pos) if parent is Node3D else pos
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
