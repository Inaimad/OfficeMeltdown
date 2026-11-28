class_name Weapons
extends Node3D
## Keeps the player's weapons and switches between them: keys 1 / 2 or the mouse wheel.

signal weapon_changed(display_name: String)

var _weapons: Array[Weapon] = []
var _index := 0


func _ready() -> void:
	for c in get_children():
		if c is Weapon:
			_weapons.append(c)
	select(0)


func current() -> Weapon:
	return _weapons[_index]


func select(i: int) -> void:
	if _weapons.is_empty():
		return
	i = wrapi(i, 0, _weapons.size())
	_index = i
	for k in _weapons.size():
		_weapons[k].active = (k == i)
		_weapons[k].visible = (k == i)
	_weapons[i].position = _weapons[i].rest_pos + Vector3(0, -0.35, 0)  # raise animation
	weapon_changed.emit(_weapons[i].display_name)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("weapon_1"):
		select(0)
	elif event.is_action_pressed("weapon_2"):
		select(1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(_index - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(_index + 1)
