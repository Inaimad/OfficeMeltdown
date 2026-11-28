class_name Ui
## Small UI helpers shared by intro, menus, HUD.

const FONT_PATH := "res://assets/fonts/DejaVuSansMono-Bold.ttf"
const COLOR_TEXT := Color(0.85, 0.80, 0.72)
const COLOR_ACCENT := Color(1.0, 0.55, 0.10)
const COLOR_TITLE := Color(0.90, 0.20, 0.12)

static var _font: Font


static func font() -> Font:
	if _font == null:
		if ResourceLoader.exists(FONT_PATH):
			_font = load(FONT_PATH)
		else:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Consolas", "Menlo", "Courier New", "monospace"])
			_font = sf
	return _font


static func fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func label(text: String, size: int, color: Color = COLOR_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Doom-style menu entry: plain text, "> NAME" marker on the focused one.
static func menu_button(text: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(260, 0)
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 36)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COLOR_TEXT)
	b.add_theme_color_override("font_hover_color", COLOR_ACCENT)
	b.add_theme_color_override("font_focus_color", COLOR_ACCENT)
	b.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	b.text = "  " + text
	b.focus_entered.connect(func(): b.text = "> " + text)
	b.focus_exited.connect(func(): b.text = "  " + text)
	b.mouse_entered.connect(b.grab_focus)
	return b
