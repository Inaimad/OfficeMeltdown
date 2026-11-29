class_name Finale
extends CanvasLayer
## After the work is done: a psychedelic wave floods the screen, the picture blurs, shakes and ripples, and a strange
## multi-coloured message appears. (Press Enter after a while to wake up.)

const TEXT := "ATTACK AND DETHRONE GOD"
const RAMP := 6.0  # seconds for the wave to take over
const TEXT_AT := 4.2
const MIN_TIME := 10.0  # before you may wake up

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float k = intensity;
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	float r = length(c);
	// the picture shakes ...
	uv += vec2(sin(TIME * 47.0), cos(TIME * 39.0)) * 0.007 * k;
	// ... and ripples outward in waves
	uv += normalize(c + vec2(0.0001)) * sin(r * 38.0 - TIME * 7.0) * 0.016 * k;
	uv += vec2(sin(uv.y * 17.0 + TIME * 3.1), cos(uv.x * 13.0 + TIME * 2.3)) * 0.018 * k;
	// blur: a ring of taps that widens
	float bl = (0.004 + 0.02 * k) * k;
	vec3 col = texture(screen_tex, uv).rgb * 2.0;
	float tot = 2.0;
	for (int i = 0; i < 14; i++) {
		float a = float(i) * 0.4488 + TIME * 0.6;
		float rad = bl * (0.4 + 0.6 * float(i % 4) / 3.0);
		col += texture(screen_tex, uv + vec2(cos(a), sin(a)) * rad).rgb;
		tot += 1.0;
	}
	col /= tot;
	// colour fringes
	col.r = mix(col.r, texture(screen_tex, uv + vec2(0.012, 0.0) * k).r, 0.7);
	col.b = mix(col.b, texture(screen_tex, uv - vec2(0.012, 0.0) * k).b, 0.7);
	// rainbow tide
	float h = TIME * 0.9 + r * 7.0 + sin(uv.y * 9.0 + TIME * 2.0) * 1.3 + sin(uv.x * 7.0 - TIME * 1.7);
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + h));
	float band = 0.5 + 0.5 * sin(r * 22.0 - TIME * 4.5);
	col = mix(col, col * rainbow * 2.2 + rainbow * 0.12, 0.55 * k);
	col += rainbow * band * 0.28 * k * k;
	// the edges melt to black
	col *= 1.0 - smoothstep(0.55, 0.95, r) * 0.55 * k;
	COLOR = vec4(col, 1.0);
}
"""

var active := false
var intensity := 0.0

var _t := 0.0
var _rect: ColorRect
var _mat: ShaderMaterial
var _text: RichTextLabel
var _ghost: RichTextLabel
var _hint: Label
var _player: Player
var _voice: AudioStreamPlayer
var _waking := false


func _ready() -> void:
	layer = 30
	add_to_group("finale")
	var shader := Shader.new()
	shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	Ui.fill(_rect)
	_ghost = _make_text(0.45, 66)
	_text = _make_text(1.0, 58)
	_hint = Ui.label("", 20, Color(1, 1, 1, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_voice = AudioStreamPlayer.new()
	_voice.stream = Sfx.psy()
	_voice.volume_db = -3.0
	add_child(_voice)
	visible = false


func _make_text(alpha: float, size: int) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.scroll_active = false
	t.fit_content = true
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", Ui.font())
	t.add_theme_font_override("bold_font", Ui.font())
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	var fx := "[center][font_size=%d][shake rate=22 level=7][wave amp=44 freq=5][rainbow freq=0.3 sat=1.0 val=1.0]%s[/rainbow][/wave][/shake][/font_size][/center]" % [size, TEXT]
	if alpha < 1.0:
		fx = "[center][font_size=%d][tornado radius=10 freq=3][rainbow freq=0.9 sat=1.0 val=1.0]%s[/rainbow][/tornado][/font_size][/center]" % [size, TEXT]
	t.text = fx
	t.modulate.a = 0.0
	add_child(t)
	t.anchor_left = 0.0
	t.anchor_right = 1.0
	t.anchor_top = 0.5
	t.anchor_bottom = 0.5
	t.offset_left = 0
	t.offset_right = 0
	t.offset_top = -60
	t.offset_bottom = 60
	t.pivot_offset = Vector2(640, 60)
	return t


func play(player: Player) -> void:
	if active:
		return
	active = true
	_waking = false
	_t = 0.0
	intensity = 0.0
	_player = player
	if _player != null:
		_player.locked = true
	visible = true
	_hint.text = ""
	_voice.play()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if not _waking:
		intensity = smoothstep(0.0, 1.0, clampf(_t / RAMP, 0.0, 1.0))
	_mat.set_shader_parameter("intensity", intensity)
	if _player != null and is_instance_valid(_player):
		_player.shake(0.25 + 0.75 * intensity)
	var ta := clampf((_t - TEXT_AT) / 1.5, 0.0, 1.0) if not _waking else _text.modulate.a
	_text.modulate.a = ta
	_ghost.modulate.a = ta * 0.55
	var s := 1.0 + 0.07 * sin(_t * 4.6) + 0.35 * (1.0 - ta)
	_text.scale = Vector2(s, s)
	_text.rotation = sin(_t * 1.9) * 0.05
	_ghost.scale = Vector2(s * 1.12, s * 1.12)
	_ghost.rotation = -sin(_t * 1.3) * 0.07
	if _t > MIN_TIME and not _waking:
		_hint.text = "[ENTER] WAKE UP"
		_hint.modulate.a = 0.5 + 0.5 * sin(_t * 5.0)


## Back to (relative) normality.
func wake() -> void:
	if not active or _waking:
		return
	_waking = true
	_hint.text = ""
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "intensity", 0.0, 2.5)
	tw.tween_property(_text, "modulate:a", 0.0, 2.0)
	tw.tween_property(_voice, "volume_db", -40.0, 2.5)
	await get_tree().create_timer(2.6).timeout
	_voice.stop()
	_voice.volume_db = -3.0
	visible = false
	active = false
	if _player != null and is_instance_valid(_player):
		_player.locked = false
	Quest.arm()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo and _t > MIN_TIME and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		wake()
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
