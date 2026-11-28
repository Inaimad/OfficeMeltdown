extends CanvasLayer
## ESC menu: game is frozen and greyed out; RESUME / QUIT.

const DIM_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g) * 0.45, 1.0);
}
"""

var _root: Control
var _resume: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the tree is paused
	layer = 20

	_root = Control.new()
	add_child(_root)
	Ui.fill(_root)

	var dim := ColorRect.new()
	var shader := Shader.new()
	shader.code = DIM_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	dim.material = mat
	_root.add_child(dim)
	Ui.fill(dim)

	var center := CenterContainer.new()
	_root.add_child(center)
	Ui.fill(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var title := Ui.label("PAUSED", 56, Ui.COLOR_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 20)
	box.add_child(gap)

	_resume = Ui.menu_button("RESUME")
	var quit := Ui.menu_button("QUIT")
	for b in [_resume, quit]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(b)
	_resume.pressed.connect(resume)
	quit.pressed.connect(Game.quit_game)

	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused:
			resume()
		else:
			pause()
		get_viewport().set_input_as_handled()


func pause() -> void:
	get_tree().paused = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume.grab_focus()


func resume() -> void:
	get_tree().paused = false
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
