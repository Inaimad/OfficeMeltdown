class_name Fx
## Cheap one-shot visual effects.

const MAX_HOLES := 400


static func sparks(parent: Node, pos: Vector3, normal: Vector3, count := 8) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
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
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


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
