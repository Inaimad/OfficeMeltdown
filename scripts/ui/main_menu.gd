extends Control
## Main menu: PLAY / QUIT. Mouse, arrow keys + Enter all work.


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.02, 0.02)
	add_child(bg)
	Ui.fill(bg)

	var center := CenterContainer.new()
	add_child(center)
	Ui.fill(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	var title := Ui.label(Logo.ART, 22, Ui.COLOR_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -3)
	box.add_child(title)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	box.add_child(gap)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 6)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(menu)

	var play := Ui.menu_button("PLAY")
	var quit := Ui.menu_button("QUIT")
	menu.add_child(play)
	menu.add_child(quit)
	play.pressed.connect(func(): Game.goto_scene(Game.SCENE_LEVEL_1))
	quit.pressed.connect(Game.quit_game)
	play.grab_focus()

	var ver := Ui.label("v" + Game.version(), 16, Color(0.5, 0.45, 0.4))
	add_child(ver)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
