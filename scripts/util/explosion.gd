class_name Explosion
## A grenade blast: fireball, flash, boom, scorch mark, camera shake, and everything within the radius is
## torn apart. Targets are processed nearest-first, a few per frame, so the shockwave ripples outward instead
## of freezing the game while hundreds of fragments spawn. Walls stop the blast: a room next door is safe.

const RADIUS := 6.0

static var count := 0  # for tests
static var last_origin := Vector3.ZERO


static func detonate(level: Node, origin: Vector3, radius := RADIUS) -> void:
	count += 1
	last_origin = origin
	var tree := level.get_tree()
	_effects(level, origin)

	var space := level.get_viewport().find_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, origin)
	q.collision_mask = 3  # world + props + people hitboxes (layer 1) and loose debris (layer 2)
	var found := space.intersect_shape(q, 2048)

	var people := {}
	var blasts: Array = []  # [distance, node]
	var loose: Array = []
	for r in found:
		var c: Object = r.collider
		if c == null:
			continue
		if c is PersonHitbox:
			var pers: Person = (c as PersonHitbox).person
			if pers != null and not people.has(pers):
				people[pers] = true
		elif c.has_method("blast"):
			if not blasts.any(func(b): return b[1] == c):
				blasts.append([(c as Node3D).global_position.distance_to(origin), c])
		elif c is RigidBody3D:
			if not loose.any(func(b): return b == c):
				loose.append(c)

	# loose things (debris, corpses, released items) are simply flung away
	for b in loose:
		var rb := b as RigidBody3D
		if not is_instance_valid(rb):
			continue
		var d := rb.global_position.distance_to(origin)
		var power := clampf(1.0 - d / radius, 0.0, 1.0)
		rb.freeze = false
		rb.sleeping = false
		var dir := (rb.global_position - origin).normalized() + Vector3(0, 0.6, 0)
		rb.apply_central_impulse(dir.normalized() * (5.0 + 14.0 * power) * rb.mass)

	var queue: Array = []
	for pers in people:
		queue.append([(pers as Node3D).global_position.distance_to(origin) - 100.0, pers])  # people first: before their chairs can drop them
	queue.append_array(blasts)
	queue.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0
	for item in queue:
		var node: Node3D = item[1]
		if not is_instance_valid(node):
			continue
		var target := node.global_position + Vector3(0, 0.6, 0)
		if _walled_off(space, origin, target, node):
			continue
		var power := clampf(1.0 - maxf(float(item[0]), 0.0) / radius, 0.0, 1.0)
		if node is Person:
			(node as Person).gib(origin)
		else:
			node.call("blast", origin, power)
		n += 6 if node is Person else 1  # tearing a person apart is the expensive part: two per frame
		if n >= 12:
			n = 0
			await tree.process_frame
			if not is_instance_valid(level):
				return


## True if a solid wall or floor of the building stands between the blast and the target.
static func _walled_off(space: PhysicsDirectSpaceState3D, origin: Vector3, target: Vector3, node: Node) -> bool:
	var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 0.15, 0), target, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var c: Object = hit.collider
	return c != node and c is StaticBody3D and (c as Node).is_in_group("world") and not (c is PersonHitbox)


static func _effects(level: Node, origin: Vector3) -> void:
	Fx.cloud(level, origin + Vector3(0, 0.4, 0), Color(1.0, 0.7, 0.25, 0.9), 40, 3.4, 0.9, 8.0, 0.4)
	Fx.cloud(level, origin + Vector3(0, 0.3, 0), Color(0.16, 0.16, 0.18, 0.75), 34, 3.2, 3.6, 3.2, 0.9)
	Fx.sparks(level, origin, Vector3.UP, 45)
	Sfx.play_3d(level, Sfx.boom(), origin, 8.0, randf_range(0.9, 1.05))
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.72, 0.35)
	flash.light_energy = 7.0
	flash.omni_range = 14.0
	flash.position = origin + Vector3(0, 0.6, 0)  # the level sits at the world origin
	level.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.45)
	tw.tween_callback(flash.queue_free)
	# scorch mark on the floor below
	var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 0.3, 0), origin + Vector3(0, -3.0, 0), 1)
	var hit := level.get_viewport().find_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.cyl(1.3, 0.004, 24)
		mi.material_override = Mats.glass(Color(0.03, 0.03, 0.03, 0.8))
		mi.position = (hit.position as Vector3) + Vector3(0, 0.007, 0)
		level.add_child(mi)
	# the player feels it
	for p in level.get_tree().get_nodes_in_group("player"):
		var d := (p as Node3D).global_position.distance_to(origin)
		if p.has_method("shake"):
			p.shake(clampf(1.2 - d / 25.0, 0.0, 1.2))
