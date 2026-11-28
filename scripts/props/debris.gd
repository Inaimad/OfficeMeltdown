class_name Debris
extends RigidBody3D
## A broken-off piece of a destroyed prop. Collides with the world only, removes itself after a few seconds.


static func spawn(parent: Node, xform: Transform3D, size: Vector3, mat: Material, velocity: Vector3, spin: Vector3, lifetime := 6.0) -> Debris:
	var d := Debris.new()
	d.collision_layer = 2  # debris
	d.collision_mask = 1  # world only
	d.mass = clampf(size.x * size.y * size.z * 400.0, 0.05, 20.0)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	d.add_child(mi)

	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size.max(Vector3.ONE * 0.03)
	cs.shape = sh
	d.add_child(cs)

	var t := Timer.new()
	t.wait_time = lifetime
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(d.queue_free)
	d.add_child(t)

	parent.add_child(d)
	d.global_transform = xform
	d.linear_velocity = velocity
	d.angular_velocity = spin
	return d
