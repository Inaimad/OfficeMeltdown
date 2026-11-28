class_name Hands
## Builds first-person hands and sleeves out of simple parts (see Shapes).
## A "limb" is a chain of spheres joined by cylinders; fingers, thumbs and forearms are all limbs.

const SKIN := Color(0.84, 0.64, 0.50)
const SKIN_SHADE := Color(0.74, 0.54, 0.42)
const SHIRT := Color(0.93, 0.93, 0.96)
const CUFF := Color(0.80, 0.82, 0.88)


static func skin() -> Material:
	return Mats.solid(SKIN)


## Chain of joints; radius may taper to end_radius at the last joint.
static func limb(points: Array, radius: float, mat: Material, segs := 8, end_radius := -1.0) -> Array:
	var out: Array = []
	for i in points.size():
		var r := radius if end_radius < 0.0 else lerpf(radius, end_radius, float(i) / maxf(points.size() - 1, 1))
		out.append(Shapes.psph(points[i], r, mat, Vector3.ONE, segs))
		if i > 0:
			var a: Vector3 = points[i - 1]
			var b: Vector3 = points[i]
			var d := b - a
			var length := d.length()
			if length < 0.0005:
				continue
			var dir := d / length
			var q := Quaternion(Vector3.UP, dir) if dir.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
			var rmid := lerpf(radius, end_radius, (float(i) - 0.5) / maxf(points.size() - 1, 1)) if end_radius >= 0.0 else radius
			out.append({"mesh": Shapes.cyl(rmid, length, segs), "xf": Transform3D(Basis(q), (a + b) * 0.5), "mat": mat, "col": false})
	return out


## Bare forearm from the wrist, then a shirt cuff and sleeve running toward the elbow.
static func forearm(wrist: Vector3, elbow: Vector3, with_watch := false, sleeve_scale := 1.0, skin_len := 0.045) -> Array:
	var dir := (elbow - wrist).normalized()
	var skin_mat := skin()
	var shirt := Mats.solid(SHIRT)
	var cuff := Mats.solid(CUFF)
	var cuff_start := wrist + dir * skin_len
	var parts: Array = []
	parts.append_array(limb([wrist, cuff_start], 0.0245, skin_mat, 10, 0.0245 if skin_len < 0.08 else 0.034))
	if with_watch:
		var strap := Mats.solid(Color(0.08, 0.08, 0.09))
		var face := Mats.solid(Color(0.75, 0.76, 0.8))
		var glass := Mats.emissive(Color(0.15, 0.18, 0.22), 0.3)
		var wpos := wrist + dir * 0.022
		var q := Quaternion(Vector3.UP, dir)
		parts.append({"mesh": Shapes.cyl(0.0275, 0.016, 12), "xf": Transform3D(Basis(q), wpos), "mat": strap, "col": false})
		var up := Vector3.UP.slide(dir).normalized() if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.BACK
		parts.append({"mesh": Shapes.cyl(0.0125, 0.007, 12), "xf": Transform3D(Basis(Quaternion(Vector3.UP, up)), wpos + up * 0.027), "mat": face, "col": false})
		parts.append({"mesh": Shapes.cyl(0.0105, 0.002, 12), "xf": Transform3D(Basis(Quaternion(Vector3.UP, up)), wpos + up * 0.0315), "mat": glass, "col": false})
	parts.append_array(limb([cuff_start, cuff_start + dir * 0.022], 0.0315 * sleeve_scale, cuff, 12))
	parts.append_array(limb([cuff_start + dir * 0.02, elbow], 0.034 * sleeve_scale, shirt, 12, 0.046 * sleeve_scale))
	return parts
