class_name BloodLayer
extends Node3D
## All blood stains on the (static) building live here as MultiMesh instances: a few draw calls instead of thousands.
## A ring buffer per stain shape; when it is full the oldest stain is overwritten.

const CAP := 450  # per variant (4 variants)

var _mm: Array[MultiMesh] = []
var _next: Array[int] = []
var _count: Array[int] = []


func _init() -> void:
	name = "BloodLayer"
	add_to_group("blood_layer")
	for v in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Shapes.quad(Vector2.ONE)
		mm.instance_count = CAP
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-60, -6, -60), Vector3(280, 16, 120))  # the office and the ground floor
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Mats.blood(v)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mm.append(mm)
		_next.append(0)
		_count.append(0)


func add(variant: int, world_xf: Transform3D) -> void:
	var v := absi(variant) % 4
	var i := _next[v]
	_mm[v].set_instance_transform(i, global_transform.affine_inverse() * world_xf)
	_next[v] = (i + 1) % CAP
	_count[v] = mini(_count[v] + 1, CAP)
	_mm[v].visible_instance_count = _count[v]


func total() -> int:
	return _count[0] + _count[1] + _count[2] + _count[3]
