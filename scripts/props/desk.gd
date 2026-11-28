class_name Desk
extends RigidBody3D
## A hard desk. Its top can't be broken, but each of its four legs can: destroy one and the desk
## becomes a real physics object, tips toward the missing leg, and everything standing on it
## (monitor, PC, phone) is released and falls off. Origin: floor, centre of the desk; the person sits on +Z.

signal destroyed(who: Node)

const LEG_HEALTH := 6
const TOP_HEIGHT := 0.74

static var _templates := {}

var legs: Array[Dictionary] = []  # {pos, health, mesh, shape}
var items: Array = []  # Destructibles standing on the desk: released when it topples
var toppled := false

var _tpl: Dictionary


## workstation = false makes a plain table (no keyboard/modesty panel) with sturdier legs.
static func create(width := 1.6, depth := 0.8, variant := 0, workstation := true) -> Desk:
	var d := Desk.new()
	d._setup(width, depth, variant, workstation)
	return d


func _init() -> void:
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	collision_layer = 1
	collision_mask = 1
	can_sleep = true
	mass = 25.0
	add_to_group("destructible")
	add_to_group("world")  # bullets leave marks on it


func take_damage(amount: int, hit_pos: Vector3, _hit_normal: Vector3) -> void:
	var local := to_local(hit_pos)
	for leg in legs:
		if leg.health <= 0:
			continue
		var lp: Vector3 = leg.pos
		if Vector2(local.x - lp.x, local.z - lp.z).length() < 0.09 and local.y < TOP_HEIGHT - 0.03:
			leg.health -= amount
			var level := get_tree().current_scene
			if leg.health > 0:
				Sfx.play_3d(level, Sfx.hit(), hit_pos, -6.0)
			else:
				Sfx.play_3d(level, Sfx.smash(), hit_pos)
				_break_leg(leg)
			return
	Sfx.play_3d(get_tree().current_scene, Sfx.hit(), hit_pos, -10.0)  # the top is hard: just a clank


func leg_world_position(i: int) -> Vector3:
	return to_global(legs[i].pos + Vector3(0, 0.3, 0))


func _break_leg(leg: Dictionary) -> void:
	var level := get_tree().current_scene
	var lp: Vector3 = leg.pos
	var xf := global_transform * Transform3D(Basis.IDENTITY, lp)
	var vel := Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1))
	var piece := Debris.spawn(level, xf, _tpl.leg_mesh, null, vel, Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
	piece.add_collision_exception_with(self)  # the broken leg must not prop the desk back up
	(leg.mesh as Node).queue_free()
	(leg.shape as Node).queue_free()
	if not toppled:
		_topple(lp)


func _topple(leg_pos: Vector3) -> void:
	toppled = true
	# With one leg gone the centre of mass sits exactly on the diagonal of the three remaining legs
	# (a knife-edge). Shift it toward the missing leg so gravity reliably tips the desk that way.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(leg_pos.x * 0.4, 0.5, leg_pos.z * 0.4)
	freeze = false
	sleeping = false
	for it in items:
		if is_instance_valid(it):
			it.release()
	destroyed.emit(self)


func _setup(w: float, d: float, variant: int, workstation: bool) -> void:
	_tpl = _template(w, d, variant, workstation)
	var mi := MeshInstance3D.new()
	mi.mesh = _tpl.mesh
	add_child(mi)
	for c in _tpl.shapes:
		var cs := CollisionShape3D.new()
		cs.shape = c.shape
		cs.transform = c.xf
		add_child(cs)
	var hp := LEG_HEALTH if workstation else LEG_HEALTH + 4
	for lp in _tpl.leg_positions:
		var lm := MeshInstance3D.new()
		lm.mesh = _tpl.leg_mesh
		lm.position = lp
		add_child(lm)
		var ls := CollisionShape3D.new()
		ls.shape = _tpl.leg_shape
		ls.position = lp + Vector3(0, 0.35, 0)
		add_child(ls)
		legs.append({"pos": lp, "health": hp, "mesh": lm, "shape": ls})


static func _template(w: float, d: float, variant: int, workstation: bool) -> Dictionary:
	var key := "%s_%s_%s_%s" % [w, d, variant, workstation]
	if _templates.has(key):
		return _templates[key]

	var frame := Mats.solid(Color(0.30, 0.30, 0.32))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.72, 0), Vector3(w, 0.04, d), Mats.wood(), 0.014, Vector3.ZERO, true, 3),
		Shapes.pbox(Vector3(0, 0.685, -d / 2 + 0.06), Vector3(w - 0.12, 0.05, 0.03), frame, 0.008),
		Shapes.pbox(Vector3(0, 0.685, d / 2 - 0.06), Vector3(w - 0.12, 0.05, 0.03), frame, 0.008),
	]
	if workstation:
		parts.append(Shapes.pbox(Vector3(0, 0.54, -d / 2 + 0.04), Vector3(w - 0.14, 0.30, 0.025), frame, 0.01))
		parts.append_array(_decor(variant))

	var leg_mat := Mats.solid(Color(0.55, 0.56, 0.6))
	var foot_mat := Mats.solid(Color(0.08, 0.08, 0.09))
	var leg_mesh := Shapes.merge([
		Shapes.pcyl(Vector3(0, 0.35, 0), 0.032, 0.70, leg_mat, Vector3.ZERO, false, 14),
		Shapes.pcyl(Vector3(0, 0.006, 0), 0.046, 0.012, foot_mat, Vector3.ZERO, false, 14),
	])
	var lx := w / 2 - 0.06
	var lz := d / 2 - 0.06
	# Box (not cylinder) collision: cylinder-vs-box contacts against a big floor are unreliable in
	# GodotPhysics and produce phantom contacts that stop the desk from tipping.
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.07, 0.70, 0.07)

	var tpl := {
		"mesh": Shapes.merge(parts),
		"shapes": Shapes.colliders(parts),
		"leg_mesh": leg_mesh,
		"leg_shape": shape,
		"leg_positions": [Vector3(-lx, 0, -lz), Vector3(lx, 0, -lz), Vector3(-lx, 0, lz), Vector3(lx, 0, lz)],
	}
	_templates[key] = tpl
	return tpl


## Things lying on the desk: keyboard, mouse and a few knick-knacks (welded to the desk).
static func _decor(variant: int) -> Array:
	var dark := Mats.solid(Color(0.10, 0.10, 0.11))
	var keycap := Mats.solid(Color(0.78, 0.78, 0.8))
	var y := TOP_HEIGHT
	var parts: Array = [
		Shapes.pbox(Vector3(0, y + 0.01, 0.20), Vector3(0.44, 0.02, 0.16), dark, 0.006),
		Shapes.psph(Vector3(0.34, y + 0.012, 0.2), 0.03, dark, Vector3(1.0, 0.45, 1.5), 10),
	]
	for r in 4:
		for c in 13:
			parts.append(Shapes.pbox(Vector3(-0.19 + c * 0.0315, y + 0.024, 0.145 + r * 0.032), Vector3(0.026, 0.008, 0.026), keycap, 0.0))
	var white := Mats.solid(Color(0.95, 0.95, 0.95))
	var mug := Mats.solid([Color(0.8, 0.2, 0.2), Color(0.2, 0.5, 0.8), Color(0.9, 0.8, 0.2)][variant % 3])
	match variant % 3:
		0:
			parts.append(Shapes.pcyl(Vector3(-0.32, y + 0.05, 0.25), 0.04, 0.10, mug, Vector3.ZERO, false, 14))
			parts.append(Shapes.pbox(Vector3(-0.275, y + 0.055, 0.25), Vector3(0.012, 0.06, 0.03), mug, 0.004))
			parts.append(Shapes.pbox(Vector3(0.58, y + 0.02, 0.2), Vector3(0.21, 0.04, 0.30), white, 0.004, Vector3(0, 0.15, 0)))
		1:
			parts.append(Shapes.pcyl(Vector3(-0.4, y + 0.06, 0.05), 0.04, 0.12, dark, Vector3.ZERO, false, 12))
			for i in 3:
				parts.append(Shapes.pcyl(Vector3(-0.4 + (i - 1) * 0.012, y + 0.16, 0.05), 0.004, 0.14, mug, Vector3(0.1 * (i - 1), 0, 0.15 * (i - 1)), false, 5))
			parts.append(Shapes.pbox(Vector3(0.55, y + 0.012, 0.25), Vector3(0.18, 0.024, 0.24), Mats.solid(Color(0.2, 0.3, 0.55)), 0.004, Vector3(0, -0.2, 0)))
		2:
			parts.append(Shapes.pcyl(Vector3(0.45, y + 0.05, 0.3), 0.04, 0.10, mug, Vector3.ZERO, false, 14))
			parts.append(Shapes.pbox(Vector3(-0.3, y + 0.01, 0.28), Vector3(0.08, 0.02, 0.08), Mats.solid(Color(1.0, 0.9, 0.3)), 0.0, Vector3(0, 0.3, 0)))
			parts.append(Shapes.pbox(Vector3(0.6, y + 0.025, 0.1), Vector3(0.21, 0.05, 0.30), white, 0.004, Vector3(0, -0.1, 0)))
	return parts
