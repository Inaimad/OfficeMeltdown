class_name Pistol
extends Node3D
## Hitscan pistol. Lives under the player's camera. Hold LMB to keep firing.

@export var damage := 1
@export var fire_interval := 0.28
@export var max_range := 100.0

const REST_POS := Vector3(0.20, -0.22, -0.42)

var _cooldown := 0.0
var _flash: Node3D
var _flash_time := 0.0


func _ready() -> void:
	scale = Vector3.ONE * 0.8
	position = REST_POS
	_build_model()


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _flash_time > 0.0:
		_flash_time -= delta
		if _flash_time <= 0.0:
			_flash.visible = false
	# recover from recoil
	var k := clampf(delta * 14.0, 0.0, 1.0)
	position = position.lerp(REST_POS, k)
	rotation.x = lerpf(rotation.x, 0.0, k)

	if Input.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		fire()


## Fires if the cooldown allows. Returns true when a shot was fired.
func fire() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = fire_interval

	position += Vector3(0, 0.01, 0.06)
	rotation.x += 0.12
	_flash.visible = true
	_flash_time = 0.05
	Sfx.play_2d(self, Sfx.shot(), -4.0)

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * max_range
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)  # layer 1 = world + props
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	var pos: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var collider: Node = hit.collider
	var level := get_tree().current_scene
	Fx.sparks(level, pos, normal)
	if collider.has_method("take_damage"):
		collider.take_damage(damage, pos, normal)
	elif collider.is_in_group("world"):
		Fx.bullet_hole(level, pos, normal)
	return true


func _build_model() -> void:
	var metal := Mats.solid(Color(0.17, 0.17, 0.19))
	var dark := Mats.solid(Color(0.08, 0.08, 0.09))
	var skin := Mats.solid(Color(0.85, 0.65, 0.50))
	var shirt := Mats.solid(Color(0.92, 0.92, 0.95))

	Build.part(self, Vector3(0, 0.03, -0.10), Vector3(0.05, 0.06, 0.26), metal, false)  # slide
	Build.part(self, Vector3(0, -0.01, -0.07), Vector3(0.045, 0.04, 0.20), dark, false)  # frame
	var grip := Build.part(self, Vector3(0, -0.08, 0.0), Vector3(0.04, 0.11, 0.055), dark, false)
	grip.rotation.x = -0.2
	Build.part(self, Vector3(0, -0.07, 0.03), Vector3(0.07, 0.08, 0.09), skin, false)  # hand
	var sleeve := Build.part(self, Vector3(0.02, -0.13, 0.20), Vector3(0.10, 0.10, 0.26), shirt, false)
	sleeve.rotation.x = 0.35

	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.03, -0.27)
	_flash.visible = false
	Build.part(_flash, Vector3.ZERO, Vector3(0.06, 0.06, 0.06), Mats.emissive(Color(1.0, 0.85, 0.4), 3.0), false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 2.0
	light.omni_range = 6.0
	_flash.add_child(light)
	add_child(_flash)
