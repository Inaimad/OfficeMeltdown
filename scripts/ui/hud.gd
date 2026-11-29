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
var _ammo: Label
var _prompt: Label
var _fade: ColorRect
var _objective: Label
var _toast: Label
var _toast_time := 0.0
var _hint_tween: Tween


func _ready() -> void:
	add_to_group("hud")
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

	_ammo = Ui.label("", 40, Color(1.0, 0.8, 0.3))
	root.add_child(_ammo)
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # text grows leftward from the corner
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)

	_prompt = Ui.label("", 26, Color(1, 1, 0.7))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 0)
	_prompt.position.y += 90

	_objective = Ui.label("", 19, Color(1.0, 0.85, 0.35))
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(620, 0)
	root.add_child(_objective)
	_objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_objective.position.y += 64
	_toast = Ui.label("", 30, Color(0.6, 1.0, 0.6))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_toast.position.y += 70

	_hint = Ui.label("WASD - MOVE   SPACE - JUMP   E - USE / TALK", 18)
	root.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	set_hint(_hint.text, 10.0)


## The controls line at the bottom; fades out after a while.
func set_hint(text: String, seconds := 10.0) -> void:
	_hint.text = text
	_hint.modulate.a = 1.0
	if _hint_tween != null:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 1.5)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)


func _process(delta: float) -> void:
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)


## The current mission goal (top centre).
func set_objective(text: String) -> void:
	_objective.text = ("OBJECTIVE: " + text) if text != "" else ""


## A short message in big letters ("ACCESS CARD ACQUIRED").
func toast(text: String, seconds := 3.5) -> void:
	_toast.text = text
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_toast.position.y += 70
	_toast_time = seconds
	_toast.modulate.a = 1.0


## Crosshair circle radius in canvas pixels; it fades out while aiming down the sights (the real sights take over).
func set_crosshair(radius: float, aim: float) -> void:
	_cross.set_state(radius, 1.0 - clampf(aim * 1.4, 0.0, 1.0))


func set_kills(n: int, total: int) -> void:
	_kills.text = "KO'D  %d / %d" % [n, total] if total > 0 else ""


func set_ammo(text: String, low: bool) -> void:
	_ammo.text = text
	_ammo.modulate = Color(1, 0.35, 0.3) if low else Color.WHITE


## What you can interact with right now ("[E] OPEN DOOR"), empty when nothing.
func set_prompt(text: String) -> void:
	_prompt.text = text


## Screen fade for elevator rides (0 = clear, 1 = black).
func fade_to(alpha: float, time: float) -> void:
	if _fade == null:
		_fade = ColorRect.new()
		_fade.color = Color.BLACK
		_fade.modulate.a = 0.0
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fade)
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	create_tween().tween_property(_fade, "modulate:a", alpha, time)


func set_weapon(weapon_name: String) -> void:
	_weapon.text = weapon_name


func set_progress(destroyed: int, total: int) -> void:
	_counter.text = "DESTROYED  %d / %d" % [destroyed, total]
