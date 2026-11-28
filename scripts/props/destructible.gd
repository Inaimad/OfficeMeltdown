class_name Destructible
extends RigidBody3D
## Shootable office equipment. It is a RigidBody3D that starts FROZEN (acts like a static object);
## when whatever it sits on collapses (see Desk) it is released and simply falls.
## When its health runs out it breaks into persistent debris (one piece per model part).
## Origin is at the bottom of the object; its "front" (screen, keypad...) faces +Z.

enum Kind { MONITOR, COMPUTER, PHONE, COPIER, CHAIR }

signal destroyed(who: Node)

const HEALTH := {Kind.PHONE: 1, Kind.MONITOR: 2, Kind.COMPUTER: 4, Kind.CHAIR: 4, Kind.COPIER: 8}
const MASS := {Kind.PHONE: 1.0, Kind.MONITOR: 6.0, Kind.COMPUTER: 8.0, Kind.CHAIR: 9.0, Kind.COPIER: 60.0}
const TINY_VOLUME := 4.0e-5  # parts smaller than this don't become separate fragments

static var _templates := {}

var kind: Kind = Kind.PHONE
var health := 1

var _tpl: Dictionary
var _visual: MeshInstance3D


static func create(p_kind: Kind) -> Destructible:
	var d := Destructible.new()
	d.kind = p_kind
	d.health = HEALTH[p_kind]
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
	else:
		Sfx.play_3d(level, Sfx.smash(), hit_pos)
		_shatter(hit_pos)
		destroyed.emit(self)
		queue_free()


func _jolt() -> void:
	_visual.rotation.z = randf_range(-0.06, 0.06)
	create_tween().tween_property(_visual, "rotation:z", 0.0, 0.12)


func _shatter(hit_pos: Vector3) -> void:
	var level := get_tree().current_scene
	var tiny: Array = []
	for p in _tpl.parts:
		var aabb: AABB = p.mesh.get_aabb()
		var vol := aabb.size.x * aabb.size.y * aabb.size.z
		if vol < TINY_VOLUME:
			tiny.append(p)
			continue
		var xf: Transform3D = global_transform * p.xf
		var away := (xf.origin - hit_pos).normalized()
		var vel := away * randf_range(1.0, 3.0) + Vector3(0, randf_range(1.0, 3.0), 0) + linear_velocity
		var spin := Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		Debris.spawn(level, xf, p.mesh, p.mat, vel, spin)
	# tiny parts (buttons, keys...) become a few loose bits
	for i in mini(tiny.size(), 5):
		var p: Dictionary = tiny[i]
		var xf: Transform3D = global_transform * p.xf
		var vel := Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 3.5), randf_range(-2.5, 2.5))
		Debris.spawn(level, xf, p.mesh, p.mat, vel, Vector3(randf_range(-9, 9), randf_range(-9, 9), 0))


func _setup() -> void:
	_tpl = _template(kind)
	_visual = MeshInstance3D.new()
	_visual.mesh = _tpl.mesh
	add_child(_visual)
	for c in _tpl.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = c.shape
		cs.transform = c.xf
		add_child(cs)


static func _template(k: Kind) -> Dictionary:
	if _templates.has(k):
		return _templates[k]
	var parts: Array
	match k:
		Kind.MONITOR:
			parts = _monitor_parts()
		Kind.COMPUTER:
			parts = _computer_parts()
		Kind.PHONE:
			parts = _phone_parts()
		Kind.COPIER:
			parts = _copier_parts()
		Kind.CHAIR:
			parts = _chair_parts()
	var shapes := Shapes.colliders(parts)
	if shapes.is_empty():
		var b := Shapes.bounds(parts)
		var bs := BoxShape3D.new()
		bs.size = b.size
		shapes.append({"shape": bs, "xf": Transform3D(Basis.IDENTITY, b.get_center())})
	var tpl := {"parts": parts, "mesh": Shapes.merge(parts), "shapes": shapes}
	_templates[k] = tpl
	return tpl


# --- models ---------------------------------------------------------------------------------

static func _monitor_parts() -> Array:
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
		Shapes.pquad(Vector3(0, 0.39, 0.0152), Vector2(0.555, 0.325), Mats.screen()),
		Shapes.pcyl(Vector3(0, 0.2175, 0.0155), 0.009, 0.004, chrome, Vector3(PI / 2, 0, 0), false, 12),
		Shapes.psph(Vector3(0.25, 0.2175, 0.0165), 0.005, led, Vector3.ONE, 8),
	]


static func _computer_parts() -> Array:
	var case_mat := Mats.solid(Color(0.72, 0.70, 0.64))
	var panel := Mats.solid(Color(0.42, 0.42, 0.42))
	var black := Mats.solid(Color(0.05, 0.05, 0.05))
	var chrome := Mats.solid(Color(0.6, 0.6, 0.65))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.215, 0), Vector3(0.20, 0.41, 0.42), case_mat, 0.014, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, 0.30, 0.213), Vector3(0.185, 0.25, 0.012), panel, 0.004),
		Shapes.pbox(Vector3(0, 0.36, 0.221), Vector3(0.16, 0.03, 0.01), black, 0.004),
		Shapes.pbox(Vector3(0, 0.31, 0.221), Vector3(0.16, 0.03, 0.01), black, 0.004),
		Shapes.pcyl(Vector3(0, 0.115, 0.22), 0.014, 0.012, chrome, Vector3(PI / 2, 0, 0), false, 12),
		Shapes.psph(Vector3(0.06, 0.115, 0.226), 0.006, Mats.emissive(Color(0.2, 1.0, 0.3), 2.0), Vector3.ONE, 8),
	]
	for i in 6:
		parts.append(Shapes.pbox(Vector3(0, 0.19 + i * 0.012, 0.221), Vector3(0.12, 0.005, 0.008), black, 0.0))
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
			parts.append(Shapes.pbox(Vector3(0.0 + c * 0.034, 0.0655 + r * 0.0052 * 0.0, 0.02 + r * 0.027 + 0.0), Vector3(0.024, 0.01, 0.02), key, 0.0, Vector3(-0.2, 0, 0)))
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
