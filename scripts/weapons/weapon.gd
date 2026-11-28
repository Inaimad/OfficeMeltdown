class_name Weapon
extends Node3D
## Base class for first-person hitscan weapons. Subclasses build their viewmodel and set stats.
## Lives under the player's camera; Weapons (the holder) decides which one is active and whether the
## player is aiming down the sights.
##
## Accuracy: shots from the hip land anywhere inside a cone whose size is shown by the crosshair
## (it grows when you move, jump and keep firing). Aiming down the sights (right mouse) makes
## bullets go where you aim.

@export var display_name := "WEAPON"
@export var damage := 1  # per bullet / pellet
@export var pellets := 1
@export var fire_interval := 0.3
@export var automatic := true  # false = one shot per click
@export var max_range := 100.0
@export var impulse := 2.0  # push applied to loose physics objects
@export var recoil_back := 0.06
@export var recoil_pitch := 0.12

# --- accuracy (degrees of half-angle of the cone the bullets can land in)
@export var hip_spread_deg := 2.0
@export var ads_spread_deg := 0.0
@export var move_spread_deg := 1.5  # added at full running speed (hip only)
@export var air_spread_deg := 2.5  # added while airborne (hip only)
@export var bloom_per_shot := 0.8  # each shot widens the cone...
@export var bloom_max := 2.5
@export var bloom_decay := 4.0  # ...and it settles by this many degrees per second

# --- aiming down the sights
@export var ads_fov_factor := 0.82  # camera zoom while aiming (smaller = more zoom)

var rest_pos := Vector3(0.12, -0.08, -0.32)  # hip pose
var ads_pos := Vector3(0.0, -0.03, -0.3)  # sights centred on the screen
var active := false

var last_dir := Vector3.ZERO  # for tests: direction of the last bullet
var last_spread_deg := 0.0  # for tests: cone half-angle used for the last shot

var _cooldown := 0.0
var _bloom := 0.0
var _flash: Node3D
var _flash_time := 0.0
var _holder: Weapons
var _player: Player


func _ready() -> void:
	_holder = get_parent() as Weapons
	var n := get_parent()
	while n != null and not n is Player:
		n = n.get_parent()
	_player = n as Player
	position = rest_pos
	_build_model()


func aim_amount() -> float:
	return _holder.aim_amount if _holder != null else 0.0


## Half-angle (degrees) of the cone the next bullet can land in. The crosshair draws exactly this.
func current_spread_deg() -> float:
	var a := aim_amount()
	var hip := hip_spread_deg + _bloom
	if _player != null:
		var speed := Vector2(_player.velocity.x, _player.velocity.z).length() / maxf(_player.move_speed, 0.1)
		hip += move_spread_deg * clampf(speed, 0.0, 1.0)
		if not _player.is_on_floor():
			hip += air_spread_deg
	var ads := ads_spread_deg  # aimed fire does not bloom: bullets go where you aim
	return lerpf(hip, ads, smoothstep(0.0, 1.0, a))


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_bloom = maxf(_bloom - bloom_decay * delta, 0.0)
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0 and _flash != null:
			_flash.visible = false
	# settle back after recoil / weapon swap, and glide between hip and aimed pose
	var k := clampf(delta * 14.0, 0.0, 1.0)
	position = position.lerp(rest_pos.lerp(ads_pos, smoothstep(0.0, 1.0, aim_amount())), k)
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

	var recoil_scale := lerpf(1.0, 0.45, aim_amount())
	position += Vector3(0, 0.008, recoil_back) * recoil_scale
	rotation.x += recoil_pitch * recoil_scale
	if _flash != null:
		_flash.visible = true
		_flash_time = 0.05
	_on_fire()

	var spread := current_spread_deg()
	last_spread_deg = spread
	_bloom = minf(_bloom + bloom_per_shot, bloom_max)

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	for i in pellets:
		var dir := fwd
		if spread > 0.0:
			# uniformly distributed inside the cone, i.e. inside the crosshair's circle
			var ang := randf() * TAU
			var rad := sqrt(randf()) * deg_to_rad(spread)
			dir = (fwd + (right * cos(ang) + up * sin(ang)) * tan(rad)).normalized()
		last_dir = dir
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
