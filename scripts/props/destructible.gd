class_name Destructible
extends RigidBody3D
## Shootable stuff: office equipment, furniture, decor, partitions, light fixtures... Rule of the game:
## practically everything can be destroyed.
##
## It is a RigidBody3D that starts FROZEN (acts like a static object); when whatever it sits on
## collapses (see Desk) it is released and simply falls. When its health runs out it breaks into
## persistent debris (one piece per model part). Origin is at the bottom of the object (centre for
## wall things); its "front" (screen, keypad...) faces +Z.

enum Kind {
	MONITOR, COMPUTER, PHONE, COPIER, CHAIR,
	KEYBOARD, MOUSE, MUG, PAPERS,
	EXTINGUISHER, CLOCK, BIN, PLANT, COOLER, POSTER, WHITEBOARD,
	PARTITION, DIVIDER, LIGHT,
	TOILET, URINAL, SINK, STALL, SOFA, VENDING, COFFEE, COUNTER, FRIDGE,
	CACTUS, NOTE,
}

signal destroyed(who: Node)

const HEALTH := {
	Kind.PHONE: 1, Kind.MONITOR: 2, Kind.COMPUTER: 20, Kind.CHAIR: 4, Kind.COPIER: 8,
	Kind.KEYBOARD: 2, Kind.MOUSE: 1, Kind.MUG: 1, Kind.PAPERS: 1,
	Kind.EXTINGUISHER: 3, Kind.CLOCK: 2, Kind.BIN: 3, Kind.PLANT: 3, Kind.COOLER: 4, Kind.POSTER: 1, Kind.WHITEBOARD: 3,
	Kind.PARTITION: 8, Kind.DIVIDER: 5, Kind.LIGHT: 2,
	Kind.TOILET: 8, Kind.URINAL: 6, Kind.SINK: 6, Kind.STALL: 6, Kind.SOFA: 10, Kind.VENDING: 12, Kind.COFFEE: 4, Kind.COUNTER: 10, Kind.FRIDGE: 10,
	Kind.CACTUS: 1, Kind.NOTE: 1,
}
const MASS := {
	Kind.PHONE: 1.0, Kind.MONITOR: 6.0, Kind.COMPUTER: 8.0, Kind.CHAIR: 9.0, Kind.COPIER: 60.0,
	Kind.KEYBOARD: 1.0, Kind.MOUSE: 0.2, Kind.MUG: 0.4, Kind.PAPERS: 0.5,
	Kind.EXTINGUISHER: 6.0, Kind.CLOCK: 1.0, Kind.BIN: 2.0, Kind.PLANT: 12.0, Kind.COOLER: 30.0, Kind.POSTER: 0.3, Kind.WHITEBOARD: 8.0,
	Kind.PARTITION: 10.0, Kind.DIVIDER: 4.0, Kind.LIGHT: 5.0,
	Kind.TOILET: 30.0, Kind.URINAL: 15.0, Kind.SINK: 20.0, Kind.STALL: 6.0, Kind.SOFA: 40.0, Kind.VENDING: 120.0, Kind.COFFEE: 5.0, Kind.COUNTER: 60.0, Kind.FRIDGE: 80.0,
	Kind.CACTUS: 0.5, Kind.NOTE: 0.01,
}
const TINY_VOLUME := 4.0e-5  # parts smaller than this don't become separate fragments...
const TINY_BITS := {Kind.KEYBOARD: 20, Kind.PHONE: 8, Kind.CLOCK: 8, Kind.VENDING: 14}  # ...but this many of them fly loose (default 5)

static var _templates := {}

var kind: Kind = Kind.PHONE
var variant := 0  # monitors: which office app is on the screen (0-4)
var health := 1

var _max_health := 1
var _damaged := false
var _blast_k := 1.0  # fragments fly faster when a grenade did it

var flushes := 0  # toilets / urinals (for tests)
var _tap_on := false
var _tap_fx: CPUParticles3D
var _tap_audio: AudioStreamPlayer3D
var _tap_time := 0.0
var _flooded := false
var _stock := 8
var _tpl: Dictionary
var _visual: MeshInstance3D


static func create(p_kind: Kind, p_variant := 0) -> Destructible:
	var d := Destructible.new()
	d.kind = p_kind
	d.variant = p_variant
	d.health = HEALTH[p_kind]
	d._max_health = d.health
	d.mass = MASS[p_kind]
	d._setup()
	return d


func _init() -> void:
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	collision_layer = 1
	collision_mask = 1
	can_sleep = true
	add_to_group("destructible")
	set_process(false)  # only a running tap needs it


## Stop being a fixed prop and become a normal physics object.
func release() -> void:
	freeze = false
	sleeping = false


func take_damage(amount: int, hit_pos: Vector3, _hit_normal: Vector3) -> void:
	if health <= 0:
		return
	health -= amount
	var level := get_tree().current_scene
	if health > 0:
		Sfx.play_3d(level, Sfx.hit(), hit_pos, -6.0)
		_jolt()
		_on_hurt(level, hit_pos)
	else:
		Sfx.play_3d(level, Sfx.smash(), hit_pos)
		_shatter(hit_pos)
		_on_break(level, hit_pos)
		destroyed.emit(self)
		queue_free()


# --- using things with E --------------------------------------------------------------------------

func interact_prompt() -> String:
	if health <= 0:
		return ""
	match kind:
		Kind.TOILET, Kind.URINAL:
			return "[E] FLUSH"
		Kind.SINK:
			return "[E] TURN TAP " + ("OFF" if _tap_on else "ON")
		Kind.VENDING:
			return "[E] BUY A DRINK" if _stock > 0 else "SOLD OUT"
		Kind.COFFEE:
			return "[E] MAKE COFFEE"
	return ""


func interact(_player: Node) -> void:
	var level := get_tree().current_scene
	match kind:
		Kind.TOILET, Kind.URINAL:
			flushes += 1
			Sfx.play_3d(level, Sfx.flush(), to_global(Vector3(0, 0.5, 0.1)), -2.0)
			Fx.splash(level, to_global(Vector3(0, 0.45 if kind == Kind.TOILET else 0.6, 0.1)))
		Kind.SINK:
			_set_tap(not _tap_on)
		Kind.VENDING:
			if _stock <= 0:
				return
			_stock -= 1
			Sfx.play_3d(level, Sfx.clunk(), to_global(Vector3(0, 0.25, 0.4)), 0.0)
			var can := Color.from_hsv(randf(), 0.8, 0.85)
			Debris.spawn(level, Transform3D(Basis.IDENTITY, to_global(Vector3(0, 0.22, 0.42))), Shapes.cyl(0.033, 0.12, 12),
				Mats.solid(can), global_transform.basis.z * 1.4 + Vector3(0, 1.2, 0), Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
		Kind.COFFEE:
			Sfx.play_3d(level, Sfx.pour(), to_global(Vector3(0, 0.3, 0.12)), -2.0)
			Fx.cloud(level, to_global(Vector3(0, 0.5, 0.1)), Color(1, 1, 1, 0.45), 8, 0.4, 1.6, 0.4, 0.3)


func _set_tap(on: bool) -> void:
	_tap_on = on
	set_process(on)
	if on:
		_tap_time = 0.0
		_tap_fx = Fx.water_stream(self, Vector3(0, 1.0, -0.03))
		_tap_audio = AudioStreamPlayer3D.new()
		_tap_audio.stream = Sfx.water_loop()
		_tap_audio.volume_db = -12.0
		_tap_audio.unit_size = 3.0
		_tap_audio.position = Vector3(0, 1.0, 0)
		add_child(_tap_audio)
		_tap_audio.play()
	else:
		if _tap_fx != null:
			_tap_fx.queue_free()
		if _tap_audio != null:
			_tap_audio.queue_free()


## A tap left running long enough floods the floor.
func _process(delta: float) -> void:
	if _tap_on and not _flooded:
		_tap_time += delta
		if _tap_time > 18.0:
			_flooded = true
			Fx.flood(get_tree().current_scene, Vector3(global_position.x, 0, global_position.z + 0.5), 1.6, 25.0)


## A grenade went off nearby: destroyed on the spot, fragments flung outward.
func blast(origin: Vector3, power: float) -> void:
	if health <= 0:
		return
	_blast_k = 2.0 + 3.0 * power
	take_damage(health + 99, origin, Vector3.UP)


func _jolt() -> void:
	_visual.rotation.z = randf_range(-0.06, 0.06)
	create_tween().tween_property(_visual, "rotation:z", 0.0, 0.12)


## Effects of a hit that doesn't destroy it yet.
func _on_hurt(level: Node, hit_pos: Vector3) -> void:
	if _tpl.has("mesh_damaged") and not _damaged and health <= _max_health / 2:
		_enter_damaged(level)
	elif _damaged:
		Fx.smoke(level, hit_pos, 0.4)  # a wounded computer smokes on every hit
	if kind == Kind.EXTINGUISHER:
		Fx.powder(level, hit_pos, 0.25)  # a punctured extinguisher puffs
		Sfx.play_3d(level, Sfx.hiss(), hit_pos, -12.0)


## Computer: the front panel flies off and the guts show; from now on it smokes when hit.
func _enter_damaged(level: Node) -> void:
	_damaged = true
	_visual.mesh = _tpl.mesh_damaged
	for p in _tpl.intact_only:
		var xf: Transform3D = global_transform * p.xf
		var vel := global_transform.basis.z * randf_range(1.0, 2.5) + Vector3(randf_range(-1, 1), randf_range(1.0, 2.5), randf_range(-1, 1))
		Debris.spawn(level, xf, p.mesh, p.mat, vel, Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)))
	var centre := global_transform * (_tpl.bounds as AABB).get_center()
	Fx.sparks(level, centre, global_transform.basis.z, 14)
	Fx.smoke(level, centre, 0.8)


## Extra effects when it is finally destroyed.
func _on_break(level: Node, hit_pos: Vector3) -> void:
	var centre := global_transform * (_tpl.bounds as AABB).get_center()
	match kind:
		Kind.EXTINGUISHER:
			Fx.powder(level, centre, 1.0)
			Sfx.play_3d(level, Sfx.hiss(), centre, 0.0)
		Kind.COMPUTER:
			Fx.sparks(level, centre, Vector3.UP, 16)
			Fx.smoke(level, centre, 1.2)
		Kind.MONITOR:
			Fx.sparks(level, hit_pos, Vector3.UP, 10)
		Kind.COPIER:
			Fx.smoke(level, centre, 1.0)
		Kind.LIGHT:
			Fx.sparks(level, centre, Vector3.DOWN, 18)
		Kind.COOLER:
			Fx.splash(level, centre)
			Fx.puddle(level, Vector3(global_position.x, 0.0, global_position.z), 0.7)
		Kind.TOILET, Kind.URINAL, Kind.SINK:  # a burst pipe floods the room
			Fx.splash(level, centre)
			Fx.geyser(level, centre, 15.0)
		Kind.VENDING:
			Fx.sparks(level, centre, Vector3.UP, 20)
		Kind.COFFEE:
			Fx.smoke(level, centre, 0.8)


func _shatter(hit_pos: Vector3) -> void:
	var level := get_tree().current_scene
	var tiny: Array = []
	for p in (_tpl.parts_damaged if _damaged else _tpl.parts_intact):
		if p.get("hidden", false):
			continue
		var aabb: AABB = p.mesh.get_aabb()
		var vol := aabb.size.x * aabb.size.y * aabb.size.z
		if vol < TINY_VOLUME:
			tiny.append(p)
			continue
		var xf: Transform3D = global_transform * p.xf
		var away := (xf.origin - hit_pos).normalized()
		var vel := (away * randf_range(1.0, 3.0) + Vector3(0, randf_range(1.0, 3.0), 0)) * _blast_k + linear_velocity
		var spin := Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		Debris.spawn(level, xf, p.mesh, p.get("dead", p.mat), vel, spin)
	# tiny parts (buttons, keys...) become a few loose bits
	tiny.shuffle()
	for i in mini(tiny.size(), TINY_BITS.get(kind, 5)):
		var p: Dictionary = tiny[i]
		var xf: Transform3D = global_transform * p.xf
		var vel := Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 3.5), randf_range(-2.5, 2.5))
		Debris.spawn(level, xf, p.mesh, p.get("dead", p.mat), vel, Vector3(randf_range(-9, 9), randf_range(-9, 9), 0))


func _setup() -> void:
	_tpl = _template(kind, variant)
	_visual = MeshInstance3D.new()
	_visual.mesh = _tpl.mesh
	add_child(_visual)
	for c in _tpl.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = c.shape
		cs.transform = c.xf
		add_child(cs)


static func _template(k: Kind, variant := 0) -> Dictionary:
	var key := "%d:%d" % [k, variant if k == Kind.MONITOR else 0]
	if _templates.has(key):
		return _templates[key]
	var parts: Array
	match k:
		Kind.MONITOR: parts = _monitor_parts(variant)
		Kind.COMPUTER: parts = _computer_parts()
		Kind.PHONE: parts = _phone_parts()
		Kind.COPIER: parts = _copier_parts()
		Kind.CHAIR: parts = _chair_parts()
		Kind.KEYBOARD: parts = _keyboard_parts()
		Kind.MOUSE: parts = _mouse_parts()
		Kind.MUG: parts = _mug_parts()
		Kind.PAPERS: parts = _papers_parts()
		Kind.EXTINGUISHER: parts = _extinguisher_parts()
		Kind.CLOCK: parts = _clock_parts()
		Kind.BIN: parts = _bin_parts()
		Kind.PLANT: parts = _plant_parts()
		Kind.COOLER: parts = _cooler_parts()
		Kind.POSTER: parts = _poster_parts()
		Kind.WHITEBOARD: parts = _whiteboard_parts()
		Kind.PARTITION: parts = _partition_parts()
		Kind.DIVIDER: parts = _divider_parts()
		Kind.LIGHT: parts = _light_parts()
		Kind.TOILET: parts = _toilet_parts()
		Kind.URINAL: parts = _urinal_parts()
		Kind.SINK: parts = _sink_parts()
		Kind.STALL: parts = _stall_parts()
		Kind.SOFA: parts = _sofa_parts()
		Kind.VENDING: parts = _vending_parts()
		Kind.COFFEE: parts = _coffee_parts()
		Kind.COUNTER: parts = _counter_parts()
		Kind.FRIDGE: parts = _fridge_parts()
		Kind.CACTUS: parts = _cactus_parts()
		Kind.NOTE: parts = _note_parts()
	var shapes := Shapes.colliders(parts)
	var bounds := Shapes.bounds(parts)
	if shapes.is_empty():
		var bs := BoxShape3D.new()
		bs.size = bounds.size
		shapes.append({"shape": bs, "xf": Transform3D(Basis.IDENTITY, bounds.get_center())})
	# parts can be tagged stage "intact" (only before damage) or "damaged" (only after)
	var intact: Array = parts.filter(func(p): return p.get("stage", "") != "damaged")
	var wounded: Array = parts.filter(func(p): return p.get("stage", "") != "intact")
	var tpl := {"parts_intact": intact, "parts_damaged": wounded, "mesh": Shapes.merge(intact), "shapes": shapes, "bounds": bounds}
	if intact.size() != wounded.size() or parts.any(func(p): return p.has("stage")):
		tpl["mesh_damaged"] = Shapes.merge(wounded)
		tpl["intact_only"] = parts.filter(func(p): return p.get("stage", "") == "intact")
	_templates[key] = tpl
	return tpl


static func _stage(part: Dictionary, stage: String) -> Dictionary:
	part["stage"] = stage
	return part


# --- models ---------------------------------------------------------------------------------

static func _monitor_parts(variant := 0) -> Array:
	var dark := Mats.solid(Color(0.09, 0.09, 0.10))
	var gray := Mats.solid(Color(0.17, 0.17, 0.18))
	var chrome := Mats.solid(Color(0.6, 0.6, 0.65))
	var led := Mats.emissive(Color(0.2, 1.0, 0.3), 2.0)
	return [
		Shapes.pcyl(Vector3(0, 0.0075, 0), 0.11, 0.015, gray, Vector3.ZERO, false, 24),
		Shapes.pbox(Vector3(0, 0.04, -0.03), Vector3(0.08, 0.06, 0.03), gray, 0.01),
		Shapes.pbox(Vector3(0, 0.14, -0.035), Vector3(0.05, 0.17, 0.025), gray, 0.01, Vector3(-0.12, 0, 0)),
		Shapes.pbox(Vector3(0, 0.39, -0.05), Vector3(0.34, 0.26, 0.07), dark, 0.025, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, 0.39, -0.005), Vector3(0.60, 0.37, 0.04), dark, 0.015, Vector3.ZERO, false, 3),
		Shapes.pquad(Vector3(0, 0.39, 0.0152), Vector2(0.555, 0.325), Mats.screen(variant)),
		Shapes.pcyl(Vector3(0, 0.2175, 0.0155), 0.009, 0.004, chrome, Vector3(PI / 2, 0, 0), false, 12),
		Shapes.psph(Vector3(0.25, 0.2175, 0.0165), 0.005, led, Vector3.ONE, 8),
	]


static func _computer_parts() -> Array:
	var case_mat := Mats.solid(Color(0.72, 0.70, 0.64))
	var panel := Mats.solid(Color(0.42, 0.42, 0.42))
	var black := Mats.solid(Color(0.05, 0.05, 0.05))
	var chrome := Mats.solid(Color(0.6, 0.6, 0.65))
	var board := Mats.solid(Color(0.1, 0.45, 0.2))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.215, 0), Vector3(0.20, 0.41, 0.42), case_mat, 0.014, Vector3.ZERO, false, 3),
		_stage(Shapes.pbox(Vector3(0, 0.30, 0.213), Vector3(0.185, 0.25, 0.012), panel, 0.004), "intact"),
		_stage(Shapes.pbox(Vector3(0, 0.36, 0.221), Vector3(0.16, 0.03, 0.01), black, 0.004), "intact"),
		_stage(Shapes.pbox(Vector3(0, 0.31, 0.221), Vector3(0.16, 0.03, 0.01), black, 0.004), "intact"),
		_stage(Shapes.pcyl(Vector3(0, 0.115, 0.22), 0.014, 0.012, chrome, Vector3(PI / 2, 0, 0), false, 12), "intact"),
		_stage(Shapes.psph(Vector3(0.06, 0.115, 0.226), 0.006, Mats.emissive(Color(0.2, 1.0, 0.3), 2.0), Vector3.ONE, 8), "intact"),
		# what you see once the front panel has been shot off
		_stage(Shapes.pbox(Vector3(0, 0.30, 0.2125), Vector3(0.17, 0.30, 0.004), black, 0.0), "damaged"),
		_stage(Shapes.pbox(Vector3(-0.02, 0.26, 0.2165), Vector3(0.12, 0.16, 0.004), board, 0.0), "damaged"),
		_stage(Shapes.pcyl(Vector3(0.03, 0.38, 0.218), 0.04, 0.012, panel, Vector3(PI / 2, 0, 0), false, 14), "damaged"),
		_stage(Shapes.pbox(Vector3(0.05, 0.22, 0.219), Vector3(0.05, 0.03, 0.01), chrome, 0.003), "damaged"),
	]
	for i in 6:
		parts.append(_stage(Shapes.pbox(Vector3(0, 0.19 + i * 0.012, 0.221), Vector3(0.12, 0.005, 0.008), black, 0.0), "intact"))
	for fx in [-0.07, 0.07]:
		for fz in [-0.15, 0.15]:
			parts.append(Shapes.pcyl(Vector3(fx, 0.004, fz), 0.014, 0.008, black, Vector3.ZERO, false, 8))
	return parts


static func _phone_parts() -> Array:
	var body := Mats.solid(Color(0.13, 0.13, 0.15))
	var handset := Mats.solid(Color(0.07, 0.07, 0.08))
	var key := Mats.solid(Color(0.62, 0.62, 0.65))
	var lcd := Mats.emissive(Color(0.5, 0.9, 0.5), 1.0)
	var red := Mats.emissive(Color(1.0, 0.2, 0.15), 2.0)
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.025, 0), Vector3(0.20, 0.05, 0.25), body, 0.018, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0.035, 0.06, 0.045), Vector3(0.12, 0.014, 0.14), body, 0.006, Vector3(-0.2, 0, 0)),
		Shapes.pbox(Vector3(-0.055, 0.073, -0.02), Vector3(0.058, 0.038, 0.23), handset, 0.017, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(-0.055, 0.062, 0.095), Vector3(0.056, 0.05, 0.05), handset, 0.015),
		Shapes.pbox(Vector3(-0.055, 0.062, -0.135), Vector3(0.056, 0.05, 0.05), handset, 0.015),
		Shapes.pbox(Vector3(0.04, 0.062, -0.07), Vector3(0.1, 0.006, 0.035), lcd, 0.0),
		Shapes.psph(Vector3(0.075, 0.056, -0.105), 0.007, red, Vector3.ONE, 8),
	]
	for r in 4:
		for c in 3:
			parts.append(Shapes.pbox(Vector3(0.0 + c * 0.034, 0.0655, 0.02 + r * 0.027), Vector3(0.024, 0.01, 0.02), key, 0.0, Vector3(-0.2, 0, 0)))
	return parts


static func _copier_parts() -> Array:
	var body := Mats.solid(Color(0.78, 0.78, 0.80))
	var lid := Mats.solid(Color(0.93, 0.93, 0.94))
	var dark := Mats.solid(Color(0.12, 0.12, 0.14))
	var tray := Mats.solid(Color(0.30, 0.30, 0.32))
	var blue := Mats.solid(Color(0.15, 0.30, 0.60))
	var paper := Mats.solid(Color(0.96, 0.96, 0.96))
	var lcd := Mats.emissive(Color(0.3, 0.9, 0.5), 1.0)
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.45, 0), Vector3(0.90, 0.78, 0.70), body, 0.025, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, 0.885, 0), Vector3(0.92, 0.07, 0.72), lid, 0.03, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, 0.925, 0.0), Vector3(0.78, 0.01, 0.58), dark, 0.0),
		Shapes.pbox(Vector3(0.24, 0.92, 0.30), Vector3(0.34, 0.035, 0.17), dark, 0.012, Vector3(-0.25, 0, 0)),
		Shapes.pbox(Vector3(0.28, 0.945, 0.29), Vector3(0.15, 0.004, 0.08), lcd, 0.0, Vector3(-0.25, 0, 0)),
		Shapes.pbox(Vector3(0, 0.62, 0.36), Vector3(0.90, 0.05, 0.02), blue, 0.0),
		Shapes.pbox(Vector3(0, 0.54, 0.425), Vector3(0.54, 0.03, 0.2), tray, 0.012),
		Shapes.pbox(Vector3(0, 0.27, 0.43), Vector3(0.72, 0.045, 0.5), tray, 0.015),
		Shapes.pbox(Vector3(0, 0.305, 0.43), Vector3(0.5, 0.04, 0.35), paper, 0.0),
		Shapes.pbox(Vector3(0, 0.26, 0.355), Vector3(0.3, 0.025, 0.02), dark, 0.01),
		Shapes.pbox(Vector3(0, 0.36, 0.351), Vector3(0.86, 0.006, 0.006), dark, 0.0),
		Shapes.pbox(Vector3(0, 0.16, 0.351), Vector3(0.86, 0.006, 0.006), dark, 0.0),
	]
	for bx in [-0.02, 0.04, 0.10]:
		parts.append(Shapes.pcyl(Vector3(0.14 + bx, 0.94, 0.33), 0.012, 0.012, Mats.solid(Color(0.8, 0.2, 0.2)), Vector3(-0.25, 0, 0), false, 10))
	for fx in [-0.38, 0.38]:
		for fz in [-0.28, 0.28]:
			parts.append(Shapes.pcyl(Vector3(fx, 0.03, fz), 0.03, 0.06, dark, Vector3.ZERO, false, 10))
	return parts


static func _chair_parts() -> Array:
	var fabric := Mats.solid(Color(0.17, 0.19, 0.28))
	var plastic := Mats.solid(Color(0.08, 0.08, 0.09))
	var chrome := Mats.solid(Color(0.55, 0.56, 0.6))
	var parts: Array = []
	for i in 5:
		var a := i * TAU / 5.0
		var dir := Vector3(sin(a), 0, cos(a))
		parts.append(Shapes.pbox(dir * 0.14 + Vector3(0, 0.065, 0), Vector3(0.05, 0.028, 0.28), plastic, 0.01, Vector3(0, a, 0)))
		parts.append(Shapes.pcyl(dir * 0.265 + Vector3(0, 0.03, 0), 0.03, 0.026, plastic, Vector3(0, a, PI / 2), false, 10))
	parts.append(Shapes.pcyl(Vector3(0, 0.12, 0), 0.035, 0.1, plastic, Vector3.ZERO, false, 12))
	parts.append(Shapes.pcyl(Vector3(0, 0.29, 0), 0.022, 0.34, chrome, Vector3.ZERO, true, 12))
	parts.append(Shapes.pbox(Vector3(0, 0.425, 0), Vector3(0.3, 0.025, 0.3), plastic, 0.01))
	parts.append(Shapes.pbox(Vector3(0, 0.47, 0), Vector3(0.48, 0.07, 0.46), fabric, 0.03, Vector3.ZERO, true, 3))
	parts.append(Shapes.pbox(Vector3(0, 0.57, 0.2), Vector3(0.06, 0.2, 0.03), plastic, 0.01, Vector3(0.12, 0, 0)))
	parts.append(Shapes.pbox(Vector3(0, 0.80, 0.225), Vector3(0.46, 0.5, 0.07), fabric, 0.03, Vector3(0.12, 0, 0), true, 3))
	for sx in [-1.0, 1.0]:
		parts.append(Shapes.pcyl(Vector3(sx * 0.26, 0.55, 0.03), 0.014, 0.17, plastic, Vector3.ZERO, false, 8))
		parts.append(Shapes.pbox(Vector3(sx * 0.26, 0.64, 0.0), Vector3(0.06, 0.03, 0.26), plastic, 0.012))
	return parts


static func _keyboard_parts() -> Array:
	var dark := Mats.solid(Color(0.10, 0.10, 0.11))
	var keycap := Mats.solid(Color(0.78, 0.78, 0.80))
	var parts: Array = [Shapes.pbox(Vector3(0, 0.01, 0), Vector3(0.46, 0.02, 0.17), dark, 0.006)]
	for r in 4:
		for c in 13:
			parts.append(Shapes.pbox(Vector3(-0.19 + c * 0.0315, 0.024, -0.048 + r * 0.032), Vector3(0.026, 0.008, 0.026), keycap, 0.0))
	return parts


static func _mouse_parts() -> Array:
	var dark := Mats.solid(Color(0.10, 0.10, 0.11))
	var gray := Mats.solid(Color(0.4, 0.4, 0.42))
	return [
		Shapes.psph(Vector3(0, 0.014, 0), 0.03, dark, Vector3(1.0, 0.45, 1.5), 10),
		Shapes.pbox(Vector3(-0.009, 0.026, -0.022), Vector3(0.014, 0.005, 0.03), gray, 0.0),
		Shapes.pbox(Vector3(0.009, 0.026, -0.022), Vector3(0.014, 0.005, 0.03), gray, 0.0),
	]


static func _mug_parts() -> Array:
	var ceramic := Mats.solid(Color(0.85, 0.2, 0.2))
	return [
		Shapes.pcyl(Vector3(0, 0.05, 0), 0.04, 0.10, ceramic, Vector3.ZERO, false, 14),
		Shapes.pcyl(Vector3(0, 0.096, 0), 0.034, 0.006, Mats.solid(Color(0.25, 0.14, 0.08)), Vector3.ZERO, false, 14),
		Shapes.pbox(Vector3(0.05, 0.055, 0), Vector3(0.016, 0.06, 0.03), ceramic, 0.005),
	]


## A small cactus in a terracotta pot (the mark of your desk).
static func _cactus_parts() -> Array:
	var pot := Mats.solid(Color(0.76, 0.38, 0.24))
	var soil := Mats.solid(Color(0.15, 0.10, 0.07))
	var green := Mats.solid(Color(0.22, 0.54, 0.28))
	var flower := Mats.solid(Color(0.95, 0.35, 0.55))
	return [
		Shapes.pcyl(Vector3(0, 0.04, 0), 0.045, 0.08, pot, Vector3.ZERO, true, 12, 0.058),  # (top radius is absolute, in metres)
		Shapes.pcyl(Vector3(0, 0.082, 0), 0.06, 0.012, pot, Vector3.ZERO, false, 12),
		Shapes.pcyl(Vector3(0, 0.086, 0), 0.05, 0.006, soil, Vector3.ZERO, false, 12),
		Shapes.pcyl(Vector3(0, 0.18, 0), 0.034, 0.2, green, Vector3.ZERO, true, 10),
		Shapes.psph(Vector3(0, 0.28, 0), 0.034, green, Vector3.ONE, 10),
		Shapes.pcyl(Vector3(0.05, 0.16, 0), 0.014, 0.07, green, Vector3(0, 0, PI / 2), false, 8),
		Shapes.pcyl(Vector3(0.082, 0.2, 0), 0.014, 0.08, green, Vector3.ZERO, false, 8),
		Shapes.pcyl(Vector3(-0.045, 0.2, 0), 0.013, 0.06, green, Vector3(0, 0, PI / 2), false, 8),
		Shapes.pcyl(Vector3(-0.073, 0.23, 0), 0.013, 0.06, green, Vector3.ZERO, false, 8),
		Shapes.psph(Vector3(0, 0.31, 0), 0.015, flower, Vector3.ONE, 8),
	]


## A pink sticky note (origin in its centre, faces +Z).
static func _note_parts() -> Array:
	return [Shapes.pbox(Vector3.ZERO, Vector3(0.1, 0.1, 0.004), Mats.solid(Color(1.0, 0.45, 0.72)), 0.0)]


static func _papers_parts() -> Array:
	var white := Mats.solid(Color(0.95, 0.95, 0.95))
	var parts: Array = []
	for i in 5:
		parts.append(Shapes.pbox(Vector3(0.005 * (i % 3), 0.003 + i * 0.0042, 0.004 * (i % 2)), Vector3(0.21, 0.004, 0.30), white, 0.0, Vector3(0, 0.09 * (i - 2), 0)))
	return parts


static func _extinguisher_parts() -> Array:
	var red := Mats.solid(Color(0.75, 0.10, 0.08))
	var black := Mats.solid(Color(0.10, 0.10, 0.10))
	var chrome := Mats.solid(Color(0.7, 0.7, 0.72))
	return [
		Shapes.pcyl(Vector3(0, 0.35, 0), 0.07, 0.5, red, Vector3.ZERO, true, 16),
		Shapes.psph(Vector3(0, 0.6, 0), 0.07, red, Vector3.ONE, 10),
		Shapes.pcyl(Vector3(0, 0.67, 0), 0.025, 0.06, chrome, Vector3.ZERO, false, 8),
		Shapes.pbox(Vector3(0.0, 0.72, 0.03), Vector3(0.025, 0.02, 0.1), black, 0.006),
		Shapes.pbox(Vector3(0.0, 0.69, -0.03), Vector3(0.02, 0.03, 0.06), black, 0.006),
		Shapes.pcyl(Vector3(0.0, 0.5, 0.075), 0.018, 0.035, Mats.solid(Color(0.9, 0.9, 0.9)), Vector3(PI / 2, 0, 0), false, 10),
		Shapes.pcyl(Vector3(0.09, 0.5, 0.0), 0.012, 0.3, black, Vector3(0, 0, 0.3), false, 6),
		Shapes.pbox(Vector3(0, 0.45, -0.09), Vector3(0.16, 0.05, 0.03), black, 0.005),
	]


static func _clock_parts() -> Array:
	var rim := Mats.solid(Color(0.10, 0.10, 0.10))
	var face := Mats.solid(Color(0.95, 0.95, 0.95))
	var hands := Mats.solid(Color(0.05, 0.05, 0.05))
	var parts: Array = [
		Shapes.pcyl(Vector3(0, 0, 0.0), 0.26, 0.04, rim, Vector3(PI / 2, 0, 0), false, 28),
		Shapes.pcyl(Vector3(0, 0, 0.012), 0.23, 0.02, face, Vector3(PI / 2, 0, 0), false, 28),
		Shapes.pbox(Vector3(0.0, 0.07, 0.03), Vector3(0.015, 0.15, 0.01), hands, 0.0),
		Shapes.pbox(Vector3(0.06, 0.0, 0.032), Vector3(0.11, 0.02, 0.01), hands, 0.0),
		Shapes.pcyl(Vector3(0, 0, 0.034), 0.014, 0.01, hands, Vector3(PI / 2, 0, 0), false, 8),
	]
	for i in 12:
		var a := i * TAU / 12.0
		parts.append(Shapes.pbox(Vector3(sin(a) * 0.2, cos(a) * 0.2, 0.024), Vector3(0.012, 0.03, 0.006), hands, 0.0, Vector3(0, 0, -a)))
	return parts


static func _bin_parts() -> Array:
	var bin := Mats.solid(Color(0.22, 0.24, 0.27))
	return [
		Shapes.pcyl(Vector3(0, 0.27, 0), 0.19, 0.54, bin, Vector3.ZERO, true, 18, 0.22),
		Shapes.pcyl(Vector3(0, 0.55, 0), 0.23, 0.03, Mats.solid(Color(0.12, 0.13, 0.15)), Vector3.ZERO, false, 18),
		Shapes.pcyl(Vector3(0, 0.02, 0), 0.2, 0.04, Mats.solid(Color(0.1, 0.1, 0.12)), Vector3.ZERO, false, 18),
	]


static func _plant_parts() -> Array:
	var pot := Mats.solid(Color(0.55, 0.28, 0.18))
	var soil := Mats.solid(Color(0.15, 0.10, 0.07))
	var leaf := Mats.solid(Color(0.13, 0.46, 0.20))
	var leaf2 := Mats.solid(Color(0.20, 0.55, 0.25))
	var parts: Array = [
		Shapes.pcyl(Vector3(0, 0.22, 0), 0.22, 0.44, pot, Vector3.ZERO, true, 16, 0.28),
		Shapes.pcyl(Vector3(0, 0.43, 0), 0.26, 0.04, pot, Vector3.ZERO, false, 16),
		Shapes.pcyl(Vector3(0, 0.45, 0), 0.22, 0.02, soil, Vector3.ZERO, false, 16),
		Shapes.pcyl(Vector3(0, 0.75, 0), 0.025, 0.6, leaf, Vector3.ZERO, false, 6),
		Shapes.pcol(Vector3(0, 0.95, 0), Vector3(0.5, 0.8, 0.5)),  # so the foliage can be shot too
	]
	for i in 14:
		var a := i * TAU / 14.0 + float(i % 3) * 0.3
		var up := 0.55 + 0.12 * float(i % 4)
		var out := 0.18 + 0.05 * float(i % 3)
		parts.append(Shapes.psph(Vector3(sin(a) * out, 0.55 + up * 0.7, cos(a) * out), 0.14, leaf if i % 2 == 0 else leaf2,
			Vector3(0.5, 0.18, 1.2), 8, Vector3(-0.7 - 0.1 * (i % 3), a, 0)))
	return parts


static func _cooler_parts() -> Array:
	var blue := Mats.glass(Color(0.4, 0.65, 0.95, 0.6))
	var white := Mats.solid(Color(0.92, 0.92, 0.94))
	return [
		Shapes.pbox(Vector3(0, 0.45, 0), Vector3(0.34, 0.9, 0.34), white, 0.03, Vector3.ZERO, true, 3),
		Shapes.pcyl(Vector3(0, 1.12, 0), 0.15, 0.36, blue, Vector3.ZERO, false, 16),
		Shapes.psph(Vector3(0, 1.3, 0), 0.15, blue, Vector3(1, 0.7, 1), 12),
		Shapes.pcyl(Vector3(0.05, 0.78, 0.18), 0.015, 0.05, Mats.solid(Color(0.2, 0.4, 0.9)), Vector3(PI / 2, 0, 0), false, 8),
		Shapes.pcyl(Vector3(-0.05, 0.78, 0.18), 0.015, 0.05, Mats.solid(Color(0.9, 0.2, 0.2)), Vector3(PI / 2, 0, 0), false, 8),
		Shapes.pbox(Vector3(0, 0.7, 0.175), Vector3(0.2, 0.02, 0.04), Mats.solid(Color(0.5, 0.5, 0.52)), 0.005),
	]


## Wall poster, 0.7 x 1.0, torn into four quarters.
static func _poster_parts() -> Array:
	var paper := Mats.solid(Color(0.95, 0.93, 0.85))
	var art := Mats.solid(Color(0.8, 0.25, 0.2))
	var art2 := Mats.solid(Color(0.2, 0.5, 0.75))
	var parts: Array = []
	for ix in [-1.0, 1.0]:
		for iy in [-1.0, 1.0]:
			parts.append(Shapes.pbox(Vector3(ix * 0.175, iy * 0.25, 0), Vector3(0.35, 0.5, 0.02), paper, 0.0))
	parts.append(Shapes.pbox(Vector3(-0.1, 0.12, 0.012), Vector3(0.35, 0.4, 0.004), art, 0.0))
	parts.append(Shapes.pbox(Vector3(0.12, -0.2, 0.012), Vector3(0.3, 0.3, 0.004), art2, 0.0))
	return parts


## Whiteboard 2.6 x 1.2, in four pieces with the frame.
static func _whiteboard_parts() -> Array:
	var board := Mats.solid(Color(0.96, 0.96, 0.98))
	var frame := Mats.solid(Color(0.7, 0.7, 0.72))
	var ink := Mats.solid(Color(0.15, 0.25, 0.7))
	var parts: Array = []
	for ix in [-1.0, 1.0]:
		for iy in [-1.0, 1.0]:
			parts.append(Shapes.pbox(Vector3(ix * 0.65, iy * 0.3, 0), Vector3(1.3, 0.6, 0.04), board, 0.0))
	parts.append(Shapes.pbox(Vector3(0, 0.63, 0.01), Vector3(2.7, 0.06, 0.06), frame, 0.01))
	parts.append(Shapes.pbox(Vector3(0, -0.63, 0.01), Vector3(2.7, 0.06, 0.06), frame, 0.01))
	parts.append(Shapes.pbox(Vector3(0, -0.68, 0.05), Vector3(1.2, 0.03, 0.1), frame, 0.01))
	parts.append(Shapes.pbox(Vector3(-0.3, -0.65, 0.08), Vector3(0.12, 0.025, 0.025), ink, 0.005))
	parts.append(Shapes.pbox(Vector3(0.0, -0.65, 0.08), Vector3(0.12, 0.025, 0.025), Mats.solid(Color(0.8, 0.1, 0.1)), 0.005))
	parts.append(Shapes.pbox(Vector3(-0.4, 0.1, 0.022), Vector3(0.9, 0.5, 0.004), ink, 0.0, Vector3(0, 0, 0.1)))
	return parts


## One 0.85 m section of the low screen between workstations (origin: bottom, centred).
static func _partition_parts() -> Array:
	var fabric := Mats.solid(Color(0.34, 0.40, 0.50))
	var rim := Mats.solid(Color(0.22, 0.26, 0.33))
	var parts: Array = []
	for ix in [-1.0, 1.0]:
		for iy in [0.0, 1.0]:
			parts.append(Shapes.pbox(Vector3(ix * 0.2125, 0.15 + iy * 0.3, 0), Vector3(0.425, 0.3, 0.05), fabric, 0.015))
	parts.append(Shapes.pbox(Vector3(0, 0.615, 0), Vector3(0.85, 0.03, 0.07), rim, 0.012))
	parts.append(Shapes.pcol(Vector3(0, 0.31, 0), Vector3(0.85, 0.62, 0.07)))
	return parts


## Small side divider between neighbouring desks (origin: bottom, centred).
static func _divider_parts() -> Array:
	var fabric := Mats.solid(Color(0.34, 0.40, 0.50))
	var parts: Array = []
	for iz in [-1.0, 1.0]:
		parts.append(Shapes.pbox(Vector3(0, 0.2, iz * 0.175), Vector3(0.04, 0.4, 0.35), fabric, 0.012))
	parts.append(Shapes.pcol(Vector3(0, 0.2, 0), Vector3(0.04, 0.4, 0.7)))
	return parts


## Ceiling light fixture (origin: centre). Its glow dies when it breaks.
static func _light_parts() -> Array:
	var frame := Mats.solid(Color(0.82, 0.82, 0.80))
	var diffuser := Mats.emissive(Color(1.0, 0.98, 0.90), 1.2)
	var tube := Mats.solid(Color(1.0, 1.0, 1.0))
	var dead := Mats.solid(Color(0.75, 0.75, 0.72))
	var d := Shapes.pbox(Vector3(0, -0.02, 0), Vector3(1.2, 0.012, 0.6), diffuser, 0.0)
	d["dead"] = dead
	var parts: Array = [Shapes.pbox(Vector3.ZERO, Vector3(1.3, 0.05, 0.7), frame, 0.015), d]
	for tz in [-0.15, 0.15]:
		parts.append(Shapes.pcyl(Vector3(0, -0.035, tz), 0.012, 1.1, tube, Vector3(0, 0, PI / 2), false, 8))
	return parts


# --- toilets, canteen, lobby -----------------------------------------------------------------------

static func _toilet_parts() -> Array:
	var cer := Mats.solid(Color(0.95, 0.95, 0.93))
	var seat := Mats.solid(Color(0.88, 0.88, 0.85))
	var steel := Mats.solid(Color(0.7, 0.7, 0.74))
	return [
		Shapes.pcyl(Vector3(0, 0.15, -0.03), 0.12, 0.3, cer, Vector3.ZERO, false, 14),
		Shapes.psph(Vector3(0, 0.32, 0.05), 1.0, cer, Vector3(0.19, 0.15, 0.30), 14),
		Shapes.ptorus(Vector3(0, 0.455, 0.06), 0.13, 0.20, seat, Vector3.ZERO),
		Shapes.pbox(Vector3(0, 0.66, -0.28), Vector3(0.38, 0.42, 0.16), cer, 0.03, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, 0.89, -0.28), Vector3(0.40, 0.03, 0.18), seat, 0.01),
		Shapes.pcyl(Vector3(0.1, 0.915, -0.28), 0.028, 0.02, steel, Vector3.ZERO, false, 10),
		Shapes.pcyl(Vector3(0.0, 0.01, 0.05), 0.2, 0.02, seat, Vector3.ZERO, false, 14),
	]


static func _urinal_parts() -> Array:
	var cer := Mats.solid(Color(0.94, 0.94, 0.92))
	var steel := Mats.solid(Color(0.7, 0.7, 0.74))
	return [
		Shapes.pbox(Vector3(0, 0.85, 0.02), Vector3(0.34, 0.85, 0.05), cer, 0.01),
		Shapes.psph(Vector3(0, 0.72, 0.13), 1.0, cer, Vector3(0.15, 0.32, 0.13), 14),
		Shapes.psph(Vector3(0, 0.52, 0.2), 1.0, Mats.solid(Color(0.3, 0.3, 0.32)), Vector3(0.05, 0.03, 0.04), 8),
		Shapes.pcyl(Vector3(0, 1.3, 0.06), 0.03, 0.02, steel, Vector3(PI / 2, 0, 0), false, 10),
	]


static func _sink_parts() -> Array:
	var cer := Mats.solid(Color(0.95, 0.95, 0.93))
	var chrome := Mats.solid(Color(0.8, 0.8, 0.84))
	return [
		Shapes.pcyl(Vector3(0, 0.4, -0.03), 0.07, 0.8, cer, Vector3.ZERO, false, 12),
		Shapes.pbox(Vector3(0, 0.86, 0.0), Vector3(0.56, 0.14, 0.44), cer, 0.06, Vector3.ZERO, true, 3),
		Shapes.psph(Vector3(0, 0.92, 0.02), 1.0, Mats.solid(Color(0.75, 0.85, 0.9)), Vector3(0.22, 0.02, 0.16), 10),
		Shapes.pcyl(Vector3(0, 0.98, -0.13), 0.013, 0.1, chrome, Vector3.ZERO, false, 10),
		Shapes.pcyl(Vector3(0, 1.03, -0.085), 0.011, 0.09, chrome, Vector3(PI / 2, 0, 0), false, 10),
		Shapes.pcyl(Vector3(-0.07, 0.96, -0.15), 0.016, 0.045, Mats.solid(Color(0.2, 0.4, 0.9)), Vector3.ZERO, false, 8),
		Shapes.pcyl(Vector3(0.07, 0.96, -0.15), 0.016, 0.045, Mats.solid(Color(0.85, 0.2, 0.2)), Vector3.ZERO, false, 8),
	]


## One toilet-stall side panel (runs along X, origin at the floor).
static func _stall_parts() -> Array:
	var panel := Mats.solid(Color(0.78, 0.82, 0.84))
	var steel := Mats.solid(Color(0.6, 0.6, 0.64))
	return [
		Shapes.pbox(Vector3(0, 1.05, 0), Vector3(1.1, 1.8, 0.035), panel, 0.006, Vector3.ZERO, true),
		Shapes.pcyl(Vector3(-0.45, 0.08, 0), 0.02, 0.16, steel, Vector3.ZERO, false, 8),
		Shapes.pcyl(Vector3(0.45, 0.08, 0), 0.02, 0.16, steel, Vector3.ZERO, false, 8),
	]


static func _sofa_parts() -> Array:
	var fabric := Mats.solid(Color(0.26, 0.33, 0.46))
	var cushion := Mats.solid(Color(0.31, 0.39, 0.54))
	var dark := Mats.solid(Color(0.1, 0.1, 0.11))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.24, 0), Vector3(1.9, 0.3, 0.85), fabric, 0.05, Vector3.ZERO, true, 3),
		Shapes.pbox(Vector3(0, 0.64, -0.34), Vector3(1.9, 0.52, 0.2), fabric, 0.06, Vector3(-0.12, 0, 0), true, 3),
	]
	for sx in [-1.0, 1.0]:
		parts.append(Shapes.pbox(Vector3(sx * 0.95, 0.42, 0), Vector3(0.18, 0.48, 0.85), fabric, 0.05, Vector3.ZERO, false, 3))
	for i in 3:
		parts.append(Shapes.pbox(Vector3((i - 1) * 0.58, 0.46, 0.08), Vector3(0.56, 0.14, 0.62), cushion, 0.05, Vector3.ZERO, false, 3))
	for fx in [-0.85, 0.85]:
		for fz in [-0.35, 0.35]:
			parts.append(Shapes.pcyl(Vector3(fx, 0.04, fz), 0.03, 0.08, dark, Vector3.ZERO, false, 8))
	return parts


static func _vending_parts() -> Array:
	var body := Mats.solid(Color(0.72, 0.12, 0.12))
	var dark := Mats.solid(Color(0.08, 0.08, 0.1))
	var glow := Mats.emissive(Color(0.9, 0.95, 1.0), 0.9)
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.93, 0), Vector3(0.95, 1.86, 0.8), body, 0.03, Vector3.ZERO, true, 2),
		Shapes.pbox(Vector3(-0.12, 1.12, 0.405), Vector3(0.62, 1.2, 0.012), glow, 0.0),
		Shapes.pbox(Vector3(0.36, 1.2, 0.41), Vector3(0.2, 0.7, 0.02), dark, 0.004),
		Shapes.pbox(Vector3(-0.05, 0.2, 0.41), Vector3(0.62, 0.2, 0.02), dark, 0.004),
		Shapes.pbox(Vector3(0.36, 1.45, 0.425), Vector3(0.12, 0.05, 0.01), Mats.emissive(Color(0.3, 1.0, 0.4), 1.5), 0.0),
	]
	var cols := [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.9, 0.8, 0.2), Color(0.3, 0.7, 0.3)]
	for r in 4:
		for c in 5:
			parts.append(Shapes.pcyl(Vector3(-0.34 + c * 0.11, 0.78 + r * 0.24, 0.37), 0.032, 0.14, Mats.solid(cols[(r + c) % 4]), Vector3.ZERO, false, 10))
	return parts


## Coffee machine; origin on the counter top.
static func _coffee_parts() -> Array:
	var dark := Mats.solid(Color(0.14, 0.14, 0.16))
	var steel := Mats.solid(Color(0.72, 0.72, 0.76))
	return [
		Shapes.pbox(Vector3(0, 0.2, 0), Vector3(0.3, 0.4, 0.34), dark, 0.02, Vector3.ZERO, false, 2),
		Shapes.pbox(Vector3(0, 0.43, 0), Vector3(0.32, 0.05, 0.36), steel, 0.01),
		Shapes.pbox(Vector3(0, 0.58, -0.1), Vector3(0.22, 0.24, 0.12), Mats.glass(Color(0.4, 0.65, 0.95, 0.5)), 0.01),
		Shapes.pcyl(Vector3(0, 0.3, 0.14), 0.02, 0.07, steel, Vector3.ZERO, false, 10),
		Shapes.pbox(Vector3(0, 0.025, 0.1), Vector3(0.2, 0.02, 0.15), steel, 0.004),
		Shapes.pcyl(Vector3(0.09, 0.36, 0.17), 0.012, 0.01, Mats.emissive(Color(1.0, 0.6, 0.2), 1.5), Vector3(PI / 2, 0, 0), false, 8),
	]


static func _counter_parts() -> Array:
	var body := Mats.solid(Color(0.86, 0.85, 0.82))
	var top := Mats.solid(Color(0.22, 0.22, 0.25))
	var door := Mats.solid(Color(0.74, 0.73, 0.70))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.65), body, 0.02, Vector3.ZERO, true),
		Shapes.pbox(Vector3(0, 0.935, 0.02), Vector3(1.66, 0.05, 0.72), top, 0.01),
		Shapes.pbox(Vector3(0, 0.05, 0.3), Vector3(1.5, 0.1, 0.1), Mats.solid(Color(0.1, 0.1, 0.12)), 0.0),
	]
	for i in 3:
		parts.append(Shapes.pbox(Vector3((i - 1) * 0.5, 0.48, 0.33), Vector3(0.46, 0.72, 0.012), door, 0.006))
		parts.append(Shapes.pbox(Vector3((i - 1) * 0.5 + 0.17, 0.68, 0.345), Vector3(0.02, 0.12, 0.02), Mats.solid(Color(0.7, 0.7, 0.74)), 0.004))
	return parts


static func _fridge_parts() -> Array:
	var white := Mats.solid(Color(0.92, 0.92, 0.94))
	var steel := Mats.solid(Color(0.7, 0.7, 0.74))
	return [
		Shapes.pbox(Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.7), white, 0.04, Vector3.ZERO, true, 3),
		Shapes.pbox(Vector3(0, 1.28, 0.355), Vector3(0.68, 0.01, 0.01), Mats.solid(Color(0.5, 0.5, 0.54)), 0.0),
		Shapes.pbox(Vector3(0.28, 1.5, 0.375), Vector3(0.03, 0.4, 0.04), steel, 0.01),
		Shapes.pbox(Vector3(0.28, 0.9, 0.375), Vector3(0.03, 0.5, 0.04), steel, 0.01),
		Shapes.pbox(Vector3(0, 0.02, 0.3), Vector3(0.66, 0.04, 0.1), Mats.solid(Color(0.15, 0.15, 0.17)), 0.0),
	]
