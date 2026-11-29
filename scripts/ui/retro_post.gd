class_name RetroPost
extends CanvasLayer
## Doom-style look, applied as a post-process over the finished 3D view (HUD and menus are drawn above it):
##   * chunky pixels: the image is sampled on a coarse grid (about 200 rows, like 320x200 Doom)
##   * limited palette: 248 colours (6x6x6 cube + 32 greys) with a light ordered 4x4 dither, slightly desaturated and contrasty
##   * banded light: brightness is quantised into steps, and distance fog darkens the far end of the office
## F9 switches it on/off (to compare with the modern look), F10 cycles the pixel size.

const ROWS := [200.0, 144.0, 360.0]  # target number of pixel rows per preset
const ROW_NAMES := ["DOOM (200 rows)", "CHUNKY (144 rows)", "FINE (360 rows)"]

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float pixel_size = 4.0;
uniform float levels = 6.0;  // colour cube 6 x 6 x 6 = 216 colours ...
uniform float gray_levels = 32.0;  // ... plus 32 neutral greys = 248 colours
uniform float dither_amount = 0.22;
uniform float saturation = 0.88;
uniform float contrast = 1.1;
uniform float light_steps = 14.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / pixel_size);
	vec2 uv = (cell + 0.5) * pixel_size * SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, uv).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	// banded light: same hue, brightness in steps (like Doom's colormap light levels)
	float v = max(max(c.r, c.g), max(c.b, 0.0001));
	c *= (floor(v * light_steps + 0.5) / light_steps) / v;
	// ordered dither, then snap every channel to the palette cube
	int i = int(mod(cell.x, 4.0)) + 4 * int(mod(cell.y, 4.0));
	float d = (BAYER[i] / 16.0 - 0.47) * dither_amount;
	float mx = max(max(c.r, c.g), c.b);
	float mn = min(min(c.r, c.g), c.b);
	if ((mx - mn) < 0.045 * max(mx, 0.0001)) {  // (nearly) grey: use the grey ramp so greys stay neutral
		float g = floor(mx * (gray_levels - 1.0) + 0.5 + d * 0.5) / (gray_levels - 1.0);
		c = vec3(g);
	} else {
		c = floor(c * (levels - 1.0) + 0.5 + d) / (levels - 1.0);
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""

var _rect: ColorRect
var _mat: ShaderMaterial
var _env: Environment
var _modern := {}
var _toast: Label
var _toast_time := 0.0


func _ready() -> void:
	layer = -1  # above the 3D view, below the HUD
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_rect.material = _mat

	var top := CanvasLayer.new()  # a small message when you press F9 / F10
	top.layer = 60
	add_child(top)
	_toast = Ui.label("", 22, Color(1, 0.9, 0.4))
	top.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 60)
	get_window().size_changed.connect(_apply)
	_apply()


func setup(env: Environment) -> void:
	_env = env
	_modern = {"ambient": env.ambient_light_energy, "fog": env.fog_enabled}
	_apply()


func pixel_size() -> float:
	return maxf(1.0, roundf(float(get_window().size.y) / ROWS[Game.retro_preset % ROWS.size()]))


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_retro"):
		Game.retro = not Game.retro
		_apply()
		_say("RETRO LOOK " + ("ON" if Game.retro else "OFF"))
	elif event.is_action_pressed("retro_resolution"):
		Game.retro_preset = (Game.retro_preset + 1) % ROWS.size()
		Game.retro = true
		_apply()
		_say(ROW_NAMES[Game.retro_preset] + " - pixel %d px" % int(pixel_size()))


func _say(text: String) -> void:
	_toast.text = text
	_toast_time = 2.0


func _apply() -> void:
	if _rect == null:
		return
	_rect.visible = Game.retro
	_mat.set_shader_parameter("pixel_size", pixel_size())
	if _env != null:
		if Game.retro:  # dark far end of the room, a touch more ambient light, no soft glow
			_env.fog_enabled = true
			_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			_env.fog_light_color = Color(0.02, 0.02, 0.035)
			_env.fog_density = 0.03
			_env.ambient_light_energy = float(_modern.get("ambient", 0.55)) * 1.25
		else:
			_env.fog_enabled = bool(_modern.get("fog", false))
			_env.ambient_light_energy = float(_modern.get("ambient", 0.55))
