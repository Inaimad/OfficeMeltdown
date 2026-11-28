extends CanvasLayer
## Crosshair, destroyed-props counter, FPS, controls hint.

## Crosshair whose ticks sit on the circle the bullets can land in (so what you see is the accuracy).
class Crosshair extends Control:
	var radius := 8.0
	var alpha := 1.0

	func set_state(p_radius: float, p_alpha: float) -> void:
		if absf(p_radius - radius) > 0.1 or absf(p_alpha - alpha) > 0.01:
			radius = p_radius
			alpha = p_alpha
			queue_redraw()

	func _draw() -> void:
		var c := Color(1, 1, 1, 0.9 * alpha)
		var r := maxf(radius, 3.0)
		var tick := 7.0
		draw_rect(Rect2(-1, -1, 3, 3), Color(1, 1, 1, 0.9 * alpha))
		draw_rect(Rect2(-r - tick, -1, tick, 2), c)
		draw_rect(Rect2(r, -1, tick, 2), c)
		draw_rect(Rect2(-1, -r - tick, 2, tick), c)
		draw_rect(Rect2(-1, r, 2, tick), c)

var _cross: Crosshair
var _kills: Label
var _counter: Label
var _fps: Label
var _hint: Label
var _weapon: Label


func _ready() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Ui.fill(root)

	_cross = Crosshair.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cross)
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

	_counter = Ui.label("", 22, Ui.COLOR_ACCENT)
	root.add_child(_counter)
	_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)

	_kills = Ui.label("", 22, Color(0.9, 0.35, 0.3))
	root.add_child(_kills)
	_kills.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_kills.position.y += 30

	_fps = Ui.label("", 16, Color(0.6, 0.6, 0.6))
	root.add_child(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	_weapon = Ui.label("", 28, Ui.COLOR_ACCENT)
	root.add_child(_weapon)
	_weapon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)

	_hint = Ui.label("WASD - MOVE   SPACE - JUMP   LMB - SHOOT   RMB - AIM   1 / 2 - WEAPON   ESC - MENU", 18)
	root.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	var tw := create_tween()
	tw.tween_interval(10.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 1.5)


func _process(_delta: float) -> void:
	_fps.text = "%d FPS" % Engine.get_frames_per_second()


## Crosshair circle radius in canvas pixels; it fades out while aiming down the sights (the real sights take over).
func set_crosshair(radius: float, aim: float) -> void:
	_cross.set_state(radius, 1.0 - clampf(aim * 1.4, 0.0, 1.0))


func set_kills(n: int, total: int) -> void:
	_kills.text = "KO'D  %d / %d" % [n, total] if total > 0 else ""


func set_weapon(weapon_name: String) -> void:
	_weapon.text = weapon_name


func set_progress(destroyed: int, total: int) -> void:
	_counter.text = "DESTROYED  %d / %d" % [destroyed, total]
