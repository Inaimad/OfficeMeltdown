class_name Destructible
extends StaticBody3D
## Office equipment that can be shot to pieces. Built from boxes; origin is at the
## bottom of the object, its "front" (screen, keypad...) faces +Z.

enum Kind { MONITOR, COMPUTER, PHONE, COPIER }

signal destroyed(who: Destructible)

const HEALTH := {
	Kind.PHONE: 1,
	Kind.MONITOR: 2,
	Kind.COMPUTER: 4,
	Kind.COPIER: 8,
}

var kind: Kind = Kind.PHONE
var health := 1

var _visual: Node3D
var _parts: Array[Dictionary] = []  # {pos, size, mat}
var _bounds := AABB()


static func create(p_kind: Kind) -> Destructible:
	var d := Destructible.new()
	d.kind = p_kind
	d.health = HEALTH[p_kind]
	d.add_to_group("destructible")
	d._build()
	return d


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
	var tw := create_tween()
	_visual.rotation.z = randf_range(-0.06, 0.06)
	tw.tween_property(_visual, "rotation:z", 0.0, 0.12)


func _shatter(hit_pos: Vector3) -> void:
	var level := get_tree().current_scene
	for p in _parts:
		var xf := global_transform * Transform3D(Basis.IDENTITY, p.pos)
		var away := (xf.origin - hit_pos).normalized()
		var vel := away * randf_range(1.0, 3.0) + Vector3(0, randf_range(1.5, 3.5), 0)
		var spin := Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		Debris.spawn(level, xf, p.size, p.mat, vel, spin)
	# a few tiny shards
	for i in 6:
		var src: Dictionary = _parts[randi() % _parts.size()]
		var s := randf_range(0.03, 0.07)
		var origin := global_transform * (_bounds.get_center() + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)))
		var vel := Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 4.0), randf_range(-2.5, 2.5))
		Debris.spawn(level, Transform3D(Basis.IDENTITY, origin), Vector3(s, s, s), src.mat, vel, Vector3(randf_range(-9, 9), randf_range(-9, 9), 0), 4.0)


func _add(pos: Vector3, size: Vector3, mat: Material) -> void:
	Build.part(_visual, pos, size, mat, false)
	_parts.append({"pos": pos, "size": size, "mat": mat})
	var box := AABB(pos - size / 2.0, size)
	_bounds = box if _parts.size() == 1 else _bounds.merge(box)


func _build() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	match kind:
		Kind.MONITOR:
			var dark := Mats.solid(Color(0.10, 0.10, 0.11))
			_add(Vector3(0, 0.01, 0), Vector3(0.22, 0.02, 0.16), Mats.solid(Color(0.16, 0.16, 0.17)))
			_add(Vector3(0, 0.10, -0.02), Vector3(0.05, 0.16, 0.04), Mats.solid(Color(0.16, 0.16, 0.17)))
			_add(Vector3(0, 0.38, 0), Vector3(0.58, 0.36, 0.04), dark)
			_add(Vector3(0, 0.38, 0.021), Vector3(0.54, 0.32, 0.01), Mats.emissive(Color(0.35, 0.60, 0.95), 0.9))
		Kind.COMPUTER:
			_add(Vector3(0, 0.21, 0), Vector3(0.20, 0.42, 0.42), Mats.solid(Color(0.72, 0.70, 0.64)))
			_add(Vector3(0, 0.33, 0.215), Vector3(0.18, 0.10, 0.01), Mats.solid(Color(0.40, 0.40, 0.40)))
			_add(Vector3(0, 0.24, 0.215), Vector3(0.16, 0.03, 0.01), Mats.solid(Color(0.05, 0.05, 0.05)))
			_add(Vector3(0.06, 0.10, 0.215), Vector3(0.015, 0.015, 0.01), Mats.emissive(Color(0.2, 1.0, 0.3), 2.0))
		Kind.PHONE:
			_add(Vector3(0, 0.025, 0), Vector3(0.20, 0.05, 0.24), Mats.solid(Color(0.13, 0.13, 0.15)))
			_add(Vector3(-0.05, 0.068, 0), Vector3(0.055, 0.035, 0.20), Mats.solid(Color(0.07, 0.07, 0.08)))
			_add(Vector3(0.04, 0.054, 0.04), Vector3(0.10, 0.01, 0.10), Mats.solid(Color(0.6, 0.6, 0.62)))
			_add(Vector3(0.07, 0.054, -0.09), Vector3(0.02, 0.01, 0.02), Mats.emissive(Color(1.0, 0.2, 0.15), 2.0))
		Kind.COPIER:
			_add(Vector3(0, 0.425, 0), Vector3(0.90, 0.85, 0.70), Mats.solid(Color(0.78, 0.78, 0.80)))
			_add(Vector3(0, 0.88, 0), Vector3(0.90, 0.06, 0.68), Mats.solid(Color(0.92, 0.92, 0.93)))
			_add(Vector3(0.25, 0.915, 0.28), Vector3(0.30, 0.03, 0.15), Mats.solid(Color(0.12, 0.12, 0.14)))
			_add(Vector3(0.25, 0.932, 0.28), Vector3(0.12, 0.005, 0.07), Mats.emissive(Color(0.3, 0.9, 0.5), 1.0))
			_add(Vector3(0, 0.55, 0.40), Vector3(0.50, 0.03, 0.18), Mats.solid(Color(0.30, 0.30, 0.32)))
			_add(Vector3(0, 0.62, 0.351), Vector3(0.90, 0.05, 0.01), Mats.solid(Color(0.15, 0.30, 0.60)))

	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = _bounds.size
	cs.shape = sh
	cs.position = _bounds.get_center()
	add_child(cs)
