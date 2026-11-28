extends Control
## Intro: just the game title as ASCII art, typed out line by line. Any key skips.

const TYPE_TIME := 1.4
const HOLD_TIME := 1.3
const FADE_TIME := 0.6

var _done := false
var _label: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	add_child(bg)
	Ui.fill(bg)

	var center := CenterContainer.new()
	add_child(center)
	Ui.fill(center)

	_label = Ui.label(Logo.ART, 30, Ui.COLOR_TITLE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_constant_override("line_spacing", -4)
	_label.visible_ratio = 0.0
	center.add_child(_label)

	var tw := create_tween()
	tw.tween_property(_label, "visible_ratio", 1.0, TYPE_TIME)
	tw.tween_interval(HOLD_TIME)
	tw.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tw.tween_callback(_finish)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton):
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	Game.goto_scene(Game.SCENE_MENU)
