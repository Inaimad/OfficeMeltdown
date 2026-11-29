class_name Fx
## Cheap one-shot visual effects.

const MAX_HOLES := 400


## Creates a particle emitter already positioned at `pos` (world space). Always position emitters
## BEFORE they enter the tree: setting global_position afterwards made the first burst spawn at the
## world origin (sparks showed up mid-map instead of at the hit).
static func _emitter(parent: Node, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.position = parent.to_local(pos) if parent is Node3D else pos
	return p


static func _start(parent: Node, p: CPUParticles3D) -> void:
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func sparks(parent: Node, pos: Vector3, normal: Vector3, count := 8) -> void:
	var p := _emitter(parent, pos)
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.35
	p.direction = normal
	p.spread = 55.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.0, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.025
	bm.material = Mats.emissive(Color(1.0, 0.8, 0.3), 2.0)
	p.mesh = bm
	_start(parent, p)


## A billowing cloud of soft sprites. size = sprite diameter in metres.
static func cloud(parent: Node, pos: Vector3, color: Color, amount: int, size: float, lifetime: float, speed: float, rise := 0.1) -> void:
	var p := _emitter(parent, pos)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = Mats.puff()
	p.mesh = q
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 0.85
	p.randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.15
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.damping_min = 1.2
	p.damping_max = 2.2
	p.gravity = Vector3(0, rise, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	g.colors = PackedColorArray([
		Color(color.r, color.g, color.b, 0.0), Color(color.r, color.g, color.b, color.a),
		Color(color.r, color.g, color.b, color.a * 0.55), Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = g
	p.custom_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 10, 16))
	_start(parent, p)


## Fire-extinguisher powder: a big white cloud that hangs in the air for a few seconds.
static func powder(parent: Node, pos: Vector3, strength := 1.0) -> void:
	cloud(parent, pos, Color(0.96, 0.96, 0.98, 0.8), int(40 * strength) + 6, 2.6 * strength + 0.5, 4.5, 2.4 * strength + 0.4, 0.15)


static func smoke(parent: Node, pos: Vector3, strength := 1.0) -> void:
	cloud(parent, pos, Color(0.18, 0.18, 0.2, 0.7), int(14 * strength) + 4, 0.7 * strength + 0.2, 2.2, 0.9, 0.6)


static func splash(parent: Node, pos: Vector3) -> void:
	var p := _emitter(parent, pos)
	p.explosiveness = 1.0
	p.amount = 36
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.8
	p.gravity = Vector3(0, -9.8, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = Mats.emissive(Color(0.45, 0.7, 1.0), 0.6)
	p.mesh = sm
	_start(parent, p)


## A small red spray where a bullet hits a person (kept deliberately cartoonish).
static func blood(parent: Node, pos: Vector3, normal: Vector3, count := 12) -> void:
	var p := _emitter(parent, pos)
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.55
	p.direction = normal
	p.spread = 50.0 if count < 30 else 120.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0 if count < 30 else 6.0
	p.gravity = Vector3(0, -9.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.014
	sm.height = 0.028
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = Mats.solid(Color(0.55, 0.04, 0.04))
	p.mesh = sm
	_start(parent, p)


## A pulsing jet of blood (or anything red) from a stump; it parents to the body part so it moves with it.
## Position is local to `parent`; dir is a direction in the parent's space.
static func fountain(parent: Node3D, local_pos: Vector3, dir: Vector3, seconds := 6.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = local_pos
	p.local_coords = false
	p.one_shot = false
	p.amount = 60
	p.lifetime = 0.9
	p.direction = dir
	p.spread = 14.0
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 4.6
	p.gravity = Vector3(0, -9.8, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.016
	sm.height = 0.032
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = Mats.solid(Color(0.6, 0.03, 0.03))
	p.mesh = sm
	p.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	parent.add_child(p)
	p.emitting = true
	Fx._stop_later(parent.get_tree(), p, seconds)
	return p


static func _stop_later(tree: SceneTree, p: CPUParticles3D, seconds: float) -> void:
	await tree.create_timer(seconds).timeout
	if is_instance_valid(p):
		p.emitting = false
	await tree.create_timer(1.5).timeout
	if is_instance_valid(p):
		p.queue_free()


## A red cloud (a head that just turned to mist, a gibbed body).
static func red_mist(parent: Node, pos: Vector3, strength := 1.0) -> void:
	cloud(parent, pos, Color(0.62, 0.03, 0.03, 0.75), int(26 * strength) + 6, 0.9 * strength + 0.3, 1.8, 2.4 * strength + 0.4, 0.25)
	blood(parent, pos, Vector3.UP, int(40 * strength) + 10)


## Running water from a tap (continuous; free it with queue_free). local_pos is relative to parent.
static func water_stream(parent: Node3D, local_pos: Vector3, height := 0.25) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = local_pos
	p.local_coords = false
	p.one_shot = false
	p.amount = 36
	p.lifetime = 0.35
	p.direction = Vector3.DOWN
	p.spread = 3.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, -9.8, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.0075
	sm.height = 0.015
	sm.radial_segments = 5
	sm.rings = 3
	sm.material = Mats.emissive(Color(0.7, 0.85, 1.0), 0.8)
	p.mesh = sm
	parent.add_child(p)
	p.emitting = true
	return p


## A burst pipe: a tall jet of water that keeps going for a while and floods the floor.
static func geyser(parent: Node, pos: Vector3, seconds := 15.0) -> void:
	var p := _emitter(parent, pos)
	p.one_shot = false
	p.amount = 90
	p.lifetime = 1.0
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 3.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.8, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 5
	sm.rings = 3
	sm.material = Mats.emissive(Color(0.7, 0.85, 1.0), 0.8)
	p.mesh = sm
	p.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 10, 12))
	parent.add_child(p)
	p.emitting = true
	Fx._stop_later(parent.get_tree(), p, seconds)
	flood(parent, pos, 1.8, seconds)


## Water slowly spreading over the floor under `pos`.
static func flood(parent: Node, pos: Vector3, radius: float, seconds: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.5, 0), pos + Vector3(0, -3, 0), 1)
	var hit := parent.get_viewport().find_world_3d().direct_space_state.intersect_ray(q)
	var floor_y := 0.0 if hit.is_empty() else (hit.position as Vector3).y
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.cyl(1.0, 0.004, 24)
	mi.material_override = Mats.glass(Color(0.45, 0.65, 0.95, 0.45))
	mi.position = Vector3(pos.x, floor_y + 0.006, pos.z)
	mi.scale = Vector3(0.1, 1, 0.1)
	parent.add_child(mi)
	parent.get_tree().create_tween().tween_property(mi, "scale", Vector3(radius, 1, radius), seconds)


## A puddle that stays on the floor.
static func puddle(parent: Node, pos: Vector3, radius := 0.6, color := Color(0.45, 0.65, 0.95, 0.45)) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.cyl(radius, 0.004, 20)
	mi.material_override = Mats.glass(color)
	mi.position = parent.to_local(Vector3(pos.x, 0.004, pos.z)) if parent is Node3D else pos
	parent.add_child(mi)


## Bullet mark, parented to what was hit so it moves with it (e.g. a toppling desk).
static func bullet_hole(level: Node, target: Node3D, pos: Vector3, normal: Vector3) -> void:
	var holes := level.get_tree().get_nodes_in_group("bullet_hole")
	if holes.size() >= MAX_HOLES:
		holes[0].queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.quad(Vector2.ONE * 0.07)
	mi.material_override = Mats.solid(Color(0.05, 0.05, 0.05))
	mi.add_to_group("bullet_hole")
	target.add_child(mi)
	mi.global_position = pos + normal * 0.005
	var up := Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	mi.look_at(pos - normal, up)
