class_name Debris
extends RigidBody3D
## A broken-off piece of something destroyed. It collides with the world only and is NEVER removed:
## it falls, settles, goes to sleep (costs almost nothing) and stays lying on the map.

static var _material: PhysicsMaterial


static func spawn(parent: Node, xform: Transform3D, mesh: Mesh, mat: Material, velocity: Vector3, spin: Vector3, shape: Shape3D = null) -> Debris:
	if _material == null:
		_material = PhysicsMaterial.new()
		_material.friction = 0.8
		_material.bounce = 0.15

	var d := Debris.new()
	d.collision_layer = 2  # debris
	d.collision_mask = 1  # world + props
	d.physics_material_override = _material
	d.linear_damp = 0.1
	d.angular_damp = 0.4
	d.can_sleep = true

	var aabb := mesh.get_aabb()
	d.mass = clampf(aabb.size.x * aabb.size.y * aabb.size.z * 300.0, 0.05, 20.0)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat != null:
		mi.material_override = mat
	d.add_child(mi)

	var cs := CollisionShape3D.new()
	if shape == null:
		var bs := BoxShape3D.new()
		bs.size = aabb.size.max(Vector3.ONE * 0.03)
		cs.shape = bs
		cs.position = aabb.get_center()
	else:
		cs.shape = shape
	d.add_child(cs)

	parent.add_child(d)
	d.global_transform = xform
	d.linear_velocity = velocity
	d.angular_velocity = spin
	return d
