extends CanvasLayer
## Crosshair, destroyed-props counter, FPS, controls hint.

class Crosshair extends Control:
	func _draw() -> void:
		var c := Color(1, 1, 1, 0.85)
		draw_rect(Rect2(-1, -1, 3, 3), c)
		draw_rect(Rect2(-12, -1, 6, 2), c)
		draw_rect(Rect2(7, -1, 6, 2), c)
		draw_rect(Rect2(-1, -12, 2, 6), c)
		draw_rect(Rect2(-1, 7, 2, 6), c)

var _counter: Label
var _fps: Label
var _hint: Label
var _weapon: Label


func _ready() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Ui.fill(root)

	var cross := Crosshair.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

	_counter = Ui.label("", 22, Ui.COLOR_ACCENT)
	root.add_child(_counter)
	_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)

	_fps = Ui.label("", 16, Color(0.6, 0.6, 0.6))
	root.add_child(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	_weapon = Ui.label("", 28, Ui.COLOR_ACCENT)
	root.add_child(_weapon)
	_weapon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)

	_hint = Ui.label("WASD - MOVE   SPACE - JUMP   LMB - SHOOT   1 / 2 - WEAPON   ESC - MENU", 18)
	root.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	var tw := create_tween()
	tw.tween_interval(10.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 1.5)


func _process(_delta: float) -> void:
	_fps.text = "%d FPS" % Engine.get_frames_per_second()


func set_weapon(weapon_name: String) -> void:
	_weapon.text = weapon_name


func set_progress(destroyed: int, total: int) -> void:
	_counter.text = "DESTROYED  %d / %d" % [destroyed, total]
