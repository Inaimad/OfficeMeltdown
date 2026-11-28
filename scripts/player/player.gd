class_name Player
extends CharacterBody3D
## First-person controller: WASD move, mouse look, Space jump.

@export var move_speed := 7.0
@export var jump_velocity := 6.2
@export var gravity := 20.0
@export var ground_accel := 70.0
@export var air_accel := 12.0
@export var mouse_sensitivity := 0.0022

@onready var head: Node3D = $Head


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity, -1.55, 1.55)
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
	else:
		velocity.y -= gravity * delta

	move_and_slide()
