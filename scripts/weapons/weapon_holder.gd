class_name Weapons
extends Node3D
## Keeps the player's weapons, switches between them (keys 1 / 2 or the mouse wheel) and handles
## aiming down the sights (hold the right mouse button): the weapon glides to the centre of the
## screen and the camera zooms in slightly.
## Until the mission hands you the weapons (Quest.armed) all of them stay put away; you hold the access card instead.

signal weapon_changed(display_name: String)

const AIM_SPEED := 7.0  # aim_amount units per second (about 0.15 s to go up)

var aim_amount := 0.0  # 0 = hip, 1 = fully aimed
var force_aim := false  # tests / debugging
var infinite_ammo := false  # tests / debugging

var _weapons: Array[Weapon] = []
var _index := 0
var _camera: Camera3D
var _base_fov := 72.0
var _card: CardView
var _was_armed := false
var _had_card := false


func _ready() -> void:
	_camera = get_parent() as Camera3D
	if _camera != null:
		_base_fov = _camera.fov
	for c in get_children():
		if c is Weapon:
			_weapons.append(c)
	_card = CardView.new()
	add_child(_card)
	Quest.changed.connect(_on_quest_changed)
	select(0)


func _on_quest_changed() -> void:
	_apply()


## Shows the right thing in your hands: nothing, the access card, or the selected weapon.
func _apply() -> void:
	if _weapons.is_empty():
		return
	var on := Quest.armed
	for k in _weapons.size():
		_weapons[k].active = on and k == _index
		_weapons[k].visible = on and k == _index
	var card_on := not on and Quest.has_card
	if card_on and not _had_card:
		_card.raise()
	_card.visible = card_on
	_had_card = card_on
	if on and not _was_armed:
		_weapons[_index].position = _weapons[_index].rest_pos + Vector3(0, -0.35, 0)  # the weapon is brought up
	_was_armed = on


func _process(delta: float) -> void:
	aim_amount = move_toward(aim_amount, 1.0 if _aim_wanted() else 0.0, delta * AIM_SPEED)
	if _camera != null and not _weapons.is_empty():
		_camera.fov = lerpf(_base_fov, _base_fov * current().ads_fov_factor, smoothstep(0.0, 1.0, aim_amount))


func _aim_wanted() -> bool:
	return force_aim or (Quest.armed and Input.is_action_pressed("aim") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)


func current() -> Weapon:
	return _weapons[_index]


## Radius of the crosshair circle in canvas pixels = the cone the next bullet can land in.
func crosshair_radius(canvas_height: float) -> float:
	if _camera == null or _weapons.is_empty():
		return 0.0
	var half_fov := deg_to_rad(_camera.fov) * 0.5
	return tan(deg_to_rad(current().current_spread_deg())) / tan(half_fov) * canvas_height * 0.5


func select(i: int) -> void:
	if _weapons.is_empty():
		return
	i = wrapi(i, 0, _weapons.size())
	if _weapons[_index] != null:
		_weapons[_index].cancel_reload()
	_index = i
	_apply()
	_weapons[i].position = _weapons[i].rest_pos + Vector3(0, -0.35, 0)  # raise animation
	weapon_changed.emit(_weapons[i].display_name)


func _unhandled_input(event: InputEvent) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if (player != null and player.locked) or not Quest.armed:
		return
	if event.is_action_pressed("weapon_1"):
		select(0)
	elif event.is_action_pressed("weapon_2"):
		select(1)
	elif event.is_action_pressed("weapon_0") and _weapons.size() > 2:
		select(2)
	elif event.is_action_pressed("reload"):
		current().start_reload()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(_index - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(_index + 1)
