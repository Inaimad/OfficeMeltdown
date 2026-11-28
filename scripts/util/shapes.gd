class_name Shapes
## Procedural mesh helpers: rounded boxes, cylinders, spheres, and merging many "parts"
## into one mesh (one surface per material) so detailed props stay cheap to draw.
##
## A "part" is a Dictionary: { mesh, xf (Transform3D), mat, col (bool: gets a collision shape) }.

static var _cache := {}


static func box(size: Vector3) -> Mesh:
	var key := "box_%s" % size
	if not _cache.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_cache[key] = bm
	return _cache[key]


## Box with rounded (bevelled) edges. radius <= 0 gives a plain box.
static func rbox(size: Vector3, radius := 0.01, segs := 2) -> Mesh:
	var r := minf(radius, minf(size.x, minf(size.y, size.z)) * 0.45)
	if r <= 0.0005:
		return box(size)
	var key := "rbox_%s_%s_%s" % [size, r, segs]
	if not _cache.has(key):
		_cache[key] = _build_rbox(size, r, segs)
	return _cache[key]


static func cyl(radius: float, height: float, segs := 16, top_radius := -1.0) -> Mesh:
	var key := "cyl_%s_%s_%s_%s" % [radius, height, segs, top_radius]
	if not _cache.has(key):
		var m := CylinderMesh.new()
		m.bottom_radius = radius
		m.top_radius = radius if top_radius < 0.0 else top_radius
		m.height = height
		m.radial_segments = segs
		m.rings = 1
		_cache[key] = m
	return _cache[key]


static func sphere(radius: float, segs := 12) -> Mesh:
	var key := "sph_%s_%s" % [radius, segs]
	if not _cache.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = segs
		m.rings = maxi(segs / 2, 4)
		_cache[key] = m
	return _cache[key]


static func torus(inner: float, outer: float, rings := 18, tube_segs := 6) -> Mesh:
	var key := "torus_%s_%s_%s_%s" % [inner, outer, rings, tube_segs]
	if not _cache.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = rings
		m.ring_segments = tube_segs
		_cache[key] = m
	return _cache[key]


static func quad(size: Vector2) -> Mesh:
	var key := "quad_%s" % size
	if not _cache.has(key):
		var m := QuadMesh.new()
		m.size = size
		_cache[key] = m
	return _cache[key]


# --- parts -----------------------------------------------------------------------------

static func _xf(pos: Vector3, rot: Vector3, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)


static func pbox(pos: Vector3, size: Vector3, mat: Material, r := 0.01, rot := Vector3.ZERO, col := false, segs := 2) -> Dictionary:
	return {"mesh": rbox(size, r, segs), "xf": _xf(pos, rot), "mat": mat, "col": col}


static func pcyl(pos: Vector3, radius: float, height: float, mat: Material, rot := Vector3.ZERO, col := false, segs := 16, top_radius := -1.0) -> Dictionary:
	return {"mesh": cyl(radius, height, segs, top_radius), "xf": _xf(pos, rot), "mat": mat, "col": col}


static func psph(pos: Vector3, radius: float, mat: Material, scl := Vector3.ONE, segs := 12, rot := Vector3.ZERO) -> Dictionary:
	return {"mesh": sphere(radius, segs), "xf": _xf(pos, rot, scl), "mat": mat, "col": false}


static func ptorus(pos: Vector3, inner: float, outer: float, mat: Material, rot := Vector3.ZERO) -> Dictionary:
	return {"mesh": torus(inner, outer), "xf": _xf(pos, rot), "mat": mat, "col": false}


static func pquad(pos: Vector3, size: Vector2, mat: Material, rot := Vector3.ZERO) -> Dictionary:
	return {"mesh": quad(size), "xf": _xf(pos, rot), "mat": mat, "col": false}


## An invisible collision-only box (e.g. to make a plant's foliage shootable).
static func pcol(pos: Vector3, size: Vector3) -> Dictionary:
	return {"mesh": box(size), "xf": Transform3D(Basis.IDENTITY, pos), "mat": null, "col": true, "hidden": true}


## Merges all parts into one ArrayMesh with one surface per material.
static func merge(parts: Array) -> ArrayMesh:
	var by_mat := {}
	var order: Array = []
	for p in parts:
		if p.get("hidden", false):
			continue
		var st: SurfaceTool = by_mat.get(p.mat)
		if st == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(p.mat)
			by_mat[p.mat] = st
			order.append(p.mat)
		st.append_from(p.mesh, 0, p.xf)
	var am := ArrayMesh.new()
	for m in order:
		(by_mat[m] as SurfaceTool).commit(am)
	return am


## Bounding box of all parts, in the parts' common space.
static func bounds(parts: Array) -> AABB:
	var out := AABB()
	for i in parts.size():
		var p: Dictionary = parts[i]
		var b: AABB = p.xf * p.mesh.get_aabb()
		out = b if i == 0 else out.merge(b)
	return out


## Collision shapes for parts flagged `col` as [{shape, xf}]. Shapes are shared per size.
static func colliders(parts: Array) -> Array:
	var out: Array = []
	for p in parts:
		if not p.col:
			continue
		var mesh: Mesh = p.mesh
		var xf: Transform3D = p.xf
		var aabb := mesh.get_aabb()
		var sh: Shape3D
		# only fat static columns get a true cylinder; thin parts use boxes (more reliable contacts)
		if mesh is CylinderMesh and (mesh as CylinderMesh).bottom_radius > 0.2 and xf.basis.is_equal_approx(Basis.IDENTITY):
			var key := "cylshape_%s_%s" % [(mesh as CylinderMesh).bottom_radius, mesh.height]
			if not _cache.has(key):
				var cs := CylinderShape3D.new()
				cs.radius = maxf((mesh as CylinderMesh).bottom_radius, (mesh as CylinderMesh).top_radius)
				cs.height = (mesh as CylinderMesh).height
				_cache[key] = cs
			sh = _cache[key]
		else:
			var key := "boxshape_%s" % aabb.size
			if not _cache.has(key):
				var bs := BoxShape3D.new()
				bs.size = aabb.size
				_cache[key] = bs
			sh = _cache[key]
		out.append({"shape": sh, "xf": xf * Transform3D(Basis.IDENTITY, aabb.get_center())})
	return out


# --- rounded box generator -----------------------------------------------------------------

static func _build_rbox(size: Vector3, r: float, segs: int) -> ArrayMesh:
	# Grid lines per axis: a few inside each bevel region, none across the flat middle.
	var lines: Array[PackedFloat32Array] = []
	for a in 3:
		var arr := PackedFloat32Array()
		for i in segs + 1:
			arr.append(r * float(i) / segs)
		for i in segs + 1:
			arr.append(size[a] - r + r * float(i) / segs)
		lines.append(arr)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size / 2.0
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		var nu := lines[u].size()
		var nv := lines[v].size()
		for side in 2:
			var pts: Array[Vector3] = []
			var nrm: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for i in nu:
				for j in nv:
					var p := Vector3.ZERO
					p[a] = size[a] * side
					p[u] = lines[u][i]
					p[v] = lines[v][j]
					var inner := Vector3(
						clampf(p.x, r, size.x - r),
						clampf(p.y, r, size.y - r),
						clampf(p.z, r, size.z - r))
					var n := (p - inner).normalized()
					pts.append(inner + n * r - half)
					nrm.append(n)
					uvs.append(Vector2(lines[u][i] / size[u], lines[v][j] / size[v]))
			for i in nu - 1:
				for j in nv - 1:
					var i00 := i * nv + j
					var i10 := (i + 1) * nv + j
					var i01 := i * nv + j + 1
					var i11 := (i + 1) * nv + j + 1
					var order: Array
					if side == 1:
						order = [i00, i01, i11, i00, i11, i10]
					else:
						order = [i00, i10, i11, i00, i11, i01]
					for idx in order:
						st.set_normal(nrm[idx])
						st.set_uv(uvs[idx])
						st.add_vertex(pts[idx])
	st.index()  # every part must be indexed, or merging with primitive meshes silently drops it
	return st.commit()
