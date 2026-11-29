class_name Build
## Helpers for assembling the level out of detailed parts (see Shapes).


## A static body (group "world": bullets leave holes on it) at a position.
static func body(parent: Node, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = rot_y
	b.add_to_group("world")
	parent.add_child(b)
	return b


## Adds one box (rounded when radius > 0) with optional collision to a node.
static func part(node: Node3D, pos: Vector3, size: Vector3, mat: Material, collide := true, rot_y := 0.0, radius := 0.012) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rbox(size, radius)
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	node.add_child(mi)
	if collide and node is CollisionObject3D:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		cs.rotation.y = rot_y
		node.add_child(cs)
	return mi


## One flat box (walls, floor, ceiling): one static body, no bevel.
static func box(parent: Node, center: Vector3, size: Vector3, mat: Material, collide := true) -> Node3D:
	if collide:
		var b := body(parent, center)
		part(b, Vector3.ZERO, size, mat, true, 0.0, 0.0)
		return b
	return part(parent as Node3D, center, size, mat, false, 0.0, 0.0)


## Merges parts into ONE mesh instance (cheap to draw). Parts flagged `col` also become collision
## shapes of a static body (group "world"). Pass collide=false for purely visual decor.
static func compound(parent: Node, pos: Vector3, parts: Array, rot_y := 0.0, collide := true) -> Node3D:
	var root: Node3D
	if collide:
		root = body(parent, pos, rot_y)
	else:
		root = Node3D.new()
		root.position = pos
		root.rotation.y = rot_y
		parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.merge(parts)
	root.add_child(mi)
	if collide:
		for c in Shapes.colliders(parts):
			var cs := CollisionShape3D.new()
			cs.shape = c.shape
			cs.transform = c.xf
			root.add_child(cs)
	return root


## Visual-only merged model (e.g. a weapon viewmodel).
static func model(parent: Node3D, parts: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.merge(parts)
	parent.add_child(mi)
	return mi


## Axis-aligned wall from a to b (same x or same z) with door-sized gaps:
## gaps = [{"at": distance from a to the gap centre, "w": width, "h": height}].
static func wall(parent: Node, a: Vector3, b: Vector3, height: float, mat: Material, gaps: Array = [], thickness := 0.2) -> void:
	var along := b - a
	var length := along.length()
	var dir := along / length
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(g1, g2): return g1.at < g2.at)
	var cursor := 0.0
	for g in sorted:
		var g0: float = g.at - g.w / 2.0
		var g1: float = g.at + g.w / 2.0
		if g0 > cursor:
			_wall_piece(parent, a, dir, cursor, g0, 0.0, height, thickness, mat)
		if g.h < height:
			_wall_piece(parent, a, dir, g0, g1, g.h, height, thickness, mat)
		cursor = g1
	if cursor < length:
		_wall_piece(parent, a, dir, cursor, length, 0.0, height, thickness, mat)


static func _wall_piece(parent: Node, a: Vector3, dir: Vector3, t0: float, t1: float, y0: float, y1: float, thickness: float, mat: Material) -> void:
	var centre := a + dir * ((t0 + t1) * 0.5) + Vector3(0, (y0 + y1) * 0.5, 0)
	var size := Vector3(t1 - t0, y1 - y0, thickness) if absf(dir.x) > absf(dir.z) else Vector3(thickness, y1 - y0, t1 - t0)
	box(parent, centre, size, mat)
