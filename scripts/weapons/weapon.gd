class_name Weapon
extends Node3D
## Base class for first-person hitscan weapons. Subclasses build their viewmodel and set stats.
## Lives under the player's camera; Weapons (the holder) decides which one is active.

@export var display_name := "WEAPON"
@export var damage := 1  # per bullet / pellet
@export var pellets := 1
@export var spread_deg := 0.0
@export var fire_interval := 0.3
@export var automatic := true  # false = one shot per click
@export var max_range := 100.0
@export var impulse := 2.0  # push applied to loose physics objects
@export var recoil_back := 0.06
@export var recoil_pitch := 0.12

var rest_pos := Vector3(0.19, -0.17, -0.40)
var active := false

var _cooldown := 0.0
var _flash: Node3D
var _flash_time := 0.0


func _ready() -> void:
	position = rest_pos
	_build_model()


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0 and _flash != null:
			_flash.visible = false
	# settle back after recoil / weapon swap
	var k := clampf(delta * 14.0, 0.0, 1.0)
	position = position.lerp(rest_pos, k)
	rotation.x = lerpf(rotation.x, 0.0, k)

	if not active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var wants := Input.is_action_pressed("fire") if automatic else Input.is_action_just_pressed("fire")
	if wants:
		fire()


## Fires if the cooldown allows. Returns true when a shot was fired.
func fire() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = fire_interval

	position += Vector3(0, 0.01, recoil_back)
	rotation.x += recoil_pitch
	if _flash != null:
		_flash.visible = true
		_flash_time = 0.05
	_on_fire()

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	for i in pellets:
		var dir := fwd
		if spread_deg > 0.0:
			var ang := randf() * TAU
			var rad := sqrt(randf()) * deg_to_rad(spread_deg)
			dir = (fwd + (right * cos(ang) + up * sin(ang)) * tan(rad)).normalized()
		_shoot_ray(origin, dir)
	return true


func _shoot_ray(origin: Vector3, dir: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range, 1)  # layer 1 = world + props
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var pos: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var collider: Node3D = hit.collider
	var level := get_tree().current_scene
	Fx.sparks(level, pos, normal, 4 if pellets > 1 else 8)
	if collider is RigidBody3D and not (collider as RigidBody3D).freeze:
		(collider as RigidBody3D).apply_impulse(dir * impulse, pos - collider.global_position)
	if collider.has_method("take_damage"):
		collider.take_damage(damage, pos, normal)
	if is_instance_valid(collider) and collider.is_in_group("world"):
		Fx.bullet_hole(level, collider, pos, normal)


## Subclass hooks
func _build_model() -> void:
	pass


func _on_fire() -> void:
	pass
