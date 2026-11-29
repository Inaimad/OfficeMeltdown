class_name Player
extends CharacterBody3D
## First-person controller: WASD move, mouse look, Space jump.

@export var move_speed := 7.0
@export var jump_velocity := 6.2
@export var gravity := 20.0
@export var ground_accel := 70.0
@export var air_accel := 12.0
@export var mouse_sensitivity := 0.0022

const STRIDE := 2.1  # metres per footstep
const LAND_SPEED := 4.5  # fall speed above which landing makes a thud

var step_count := 0  # for tests / stats
var jump_count := 0

var _stride := STRIDE * 0.6
var _was_on_floor := true
var _fall_speed := 0.0
var _shake := 0.0

@onready var head: Node3D = $Head
@onready var _weapons: Weapons = get_node_or_null("Head/Camera3D/Weapons")


func _ready() -> void:
	add_to_group("player")


## Camera shake (explosions, elevator rides); amount 0..1.2, fades by itself.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.4)
	var base := Vector3(0, 1.55, 0)
	head.position = base + (Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.06 if _shake > 0.0 else Vector3.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := mouse_sensitivity * lerpf(1.0, 0.7, _weapons.aim_amount if _weapons != null else 0.0)  # steadier while aiming
		rotate_y(-event.relative.x * sens)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * sens, -1.55, 1.55)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# click back into the window to re-capture the mouse
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var accel := ground_accel if is_on_floor() else air_accel

	velocity.x = move_toward(velocity.x, dir.x * move_speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * move_speed, accel * delta)

	if is_on_floor():
		if Input.is_action_pressed("jump"):
			velocity.y = jump_velocity
			jump_count += 1
			Sfx.play_2d(self, Sfx.jump(), -3.0)
	else:
		velocity.y -= gravity * delta

	_fall_speed = minf(velocity.y, 0.0)
	move_and_slide()
	_footsteps(delta)


func _footsteps(delta: float) -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed < -LAND_SPEED:
		Sfx.play_2d(self, Sfx.land(), -4.0)
	_was_on_floor = on_floor
	var speed := Vector2(velocity.x, velocity.z).length()
	if on_floor and speed > 1.5:
		_stride += speed * delta
		if _stride >= STRIDE:
			_stride -= STRIDE
			step_count += 1
			Sfx.play_2d(self, Sfx.step(step_count), -9.0)
	else:
		_stride = maxf(_stride, STRIDE * 0.6)  # the first step lands soon after you start moving
