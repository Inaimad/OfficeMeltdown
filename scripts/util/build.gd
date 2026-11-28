class_name Build
## Tiny helpers for assembling the level out of boxes.


## A static body (group "world": bullets leave holes on it) at a position.
static func body(parent: Node, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = rot_y
	b.add_to_group("world")
	parent.add_child(b)
	return b


## Adds a box mesh (and optionally a matching collision box) to a node.
static func part(node: Node3D, pos: Vector3, size: Vector3, mat: Material, collide := true, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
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


## One solid box = one static body.
static func box(parent: Node, center: Vector3, size: Vector3, mat: Material, collide := true) -> Node3D:
	if collide:
		var b := body(parent, center)
		part(b, Vector3.ZERO, size, mat)
		return b
	var mi := part(parent as Node3D, center, size, mat, false)
	return mi
