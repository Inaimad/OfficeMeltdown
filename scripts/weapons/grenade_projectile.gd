class_name GrenadeProjectile
extends RigidBody3D
## A thrown fragmentation grenade: bounces around for a couple of seconds, then goes off.

const FUSE := 2.4

var _t := 0.0
var _last_thud := 0.0


func _init() -> void:
	collision_layer = 2  # not hit by bullets, doesn't block the player
	collision_mask = 1
	mass = 0.45
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 0.05
	angular_damp = 0.4
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.38
	pm.friction = 0.7
	physics_material_override = pm


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.merge(model_parts())
	add_child(mi)
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.04
	cs.shape = ss
	add_child(cs)
	body_entered.connect(_on_touch)


## The grenade itself, also used for the first-person model.
static func model_parts() -> Array:
	var body := Mats.solid(Color(0.26, 0.29, 0.16))
	var band := Mats.solid(Color(0.17, 0.19, 0.10))
	var steel := Mats.solid(Color(0.5, 0.5, 0.54))
	var parts: Array = [Shapes.psph(Vector3.ZERO, 1.0, body, Vector3(0.034, 0.046, 0.034), 12)]
	for y in [-0.022, 0.0, 0.022]:
		parts.append(Shapes.psph(Vector3(0, y, 0), 1.0, band, Vector3(0.0352, 0.0032, 0.0352), 12))
	parts.append(Shapes.pcyl(Vector3(0, 0.052, 0), 0.0115, 0.022, steel, Vector3.ZERO, false, 10))
	parts.append(Shapes.pbox(Vector3(0.026, 0.028, 0), Vector3(0.006, 0.064, 0.014), steel, 0.0015, Vector3(0, 0, -0.12)))  # lever
	parts.append(Shapes.ptorus(Vector3(-0.013, 0.058, 0), 0.007, 0.011, steel, Vector3(0, 0, 0)))  # pin ring
	return parts


func _on_touch(_b: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_thud > 0.12 and linear_velocity.length() > 1.0:
		_last_thud = now
		Sfx.play_3d(get_tree().current_scene, Sfx.thud(), global_position, -6.0, randf_range(0.9, 1.2))


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= FUSE:
		set_physics_process(false)
		Explosion.detonate(get_tree().current_scene, global_position)
		queue_free()
