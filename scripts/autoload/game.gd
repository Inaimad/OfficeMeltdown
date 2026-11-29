extends Node
## Global helpers: input map registration, scene switching, quitting.

const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_LEVEL_1 := "res://scenes/levels/level_01.tscn"

const GAME_NAME := "Office Meltdown"

## Doom-style look (low-res, palette, dither, fog). F9 toggles it in-game, F10 cycles the pixel size.
var retro := true
var retro_preset := 0


func _ready() -> void:
	_register_inputs()


func goto_scene(path: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(path)


func quit_game() -> void:
	get_tree().quit()


func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


# Inputs are registered in code so they are easy to read, diff and later rebind.
func _register_inputs() -> void:
	_key("move_forward", [KEY_W, KEY_UP])
	_key("move_back", [KEY_S, KEY_DOWN])
	_key("move_left", [KEY_A, KEY_LEFT])
	_key("move_right", [KEY_D, KEY_RIGHT])
	_key("jump", [KEY_SPACE])
	_key("weapon_1", [KEY_1, KEY_KP_1])
	_key("weapon_2", [KEY_2, KEY_KP_2])
	_key("weapon_0", [KEY_0, KEY_KP_0])
	_key("reload", [KEY_R])
	_key("interact", [KEY_E])
	_key("pause", [KEY_ESCAPE])
	_key("toggle_retro", [KEY_F9])
	_key("retro_resolution", [KEY_F10])
	_mouse("fire", MOUSE_BUTTON_LEFT)
	_mouse("aim", MOUSE_BUTTON_RIGHT)


func _key(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)


func _mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
