extends Node3D
## Level 1: one open-space office room. The geometry is assembled from code (see Build / Mats),
## so the whole map is readable and diffable as text. Player, HUD and pause menu are real scene nodes.

const W := 40.0  # X size
const D := 28.0  # Z size
const H := 3.2  # ceiling height
const T := 0.4  # wall thickness

const POD_X := [-14.0, -6.0, 2.0, 10.0]
const POD_Z := [-9.0, -2.0, 5.0]
const PILLAR_X := [-10.0, -2.0, 6.0]
const PILLAR_Z := [-5.5, 1.5]

var _rng := RandomNumberGenerator.new()
var _office: Node3D
var _total := 0
var _broken := 0

@onready var _hud: CanvasLayer = $HUD


func _ready() -> void:
	_rng.seed = 1993
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_office = Node3D.new()
	_office.name = "Office"
	add_child(_office)

	_build_environment()
	_build_shell()
	_build_lights()
	_build_windows()
	_build_pods()
	_build_pillars()
	_build_copy_corner()
	_build_meeting_room()
	_build_decor()

	var props := get_tree().get_nodes_in_group("destructible")
	_total = props.size()
	for p in props:
		p.destroyed.connect(_on_destroyed)
	_hud.set_progress(0, _total)


func _on_destroyed(_who: Destructible) -> void:
	_broken += 1
	_hud.set_progress(_broken, _total)


# --- environment, shell, lighting -------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.92)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_shell() -> void:
	var wall := Mats.wall()
	Build.box(_office, Vector3(0, -0.5, 0), Vector3(W + 2 * T, 1.0, D + 2 * T), Mats.carpet())
	Build.box(_office, Vector3(0, H + 0.5, 0), Vector3(W + 2 * T, 1.0, D + 2 * T), Mats.ceiling())
	Build.box(_office, Vector3(0, H / 2, -D / 2 - T / 2), Vector3(W + 2 * T, H, T), wall)
	Build.box(_office, Vector3(0, H / 2, D / 2 + T / 2), Vector3(W + 2 * T, H, T), wall)
	Build.box(_office, Vector3(-W / 2 - T / 2, H / 2, 0), Vector3(T, H, D), wall)
	Build.box(_office, Vector3(W / 2 + T / 2, H / 2, 0), Vector3(T, H, D), wall)


func _build_lights() -> void:
	var panel := Mats.emissive(Color(1.0, 0.98, 0.90), 1.2)
	for x in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for z in [-8.0, 0.0, 8.0]:
			Build.box(_office, Vector3(x, H - 0.02, z), Vector3(1.2, 0.04, 0.6), panel, false)
	# 8 real lights (the Compatibility renderer allows 8 per object)
	for x in [-14.0, -4.7, 4.7, 14.0]:
		for z in [-7.0, 7.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x, H - 0.6, z)
			l.light_color = Color(1.0, 0.96, 0.86)
			l.light_energy = 0.9
			l.omni_range = 16.0
			_office.add_child(l)


func _build_windows() -> void:
	for x in [-17.5, -12.5, -7.5, -2.5, 2.5, 7.5, 12.5, 17.5]:
		_window(Vector3(x, 1.75, -D / 2 + 0.02), false)
	for x in [-12.5, -7.5, -2.5, 2.5, 7.5, 12.5, 17.5]:
		_window(Vector3(x, 1.75, D / 2 - 0.02), false)
	for z in [-9.0, -3.0, 3.0, 9.0]:
		_window(Vector3(-W / 2 + 0.02, 1.75, z), true)
	# exit door + sign in the south wall
	Build.box(_office, Vector3(-17.5, 1.1, D / 2 - 0.03), Vector3(1.3, 2.2, 0.06), Mats.solid(Color(0.25, 0.18, 0.12)), false)
	Build.box(_office, Vector3(-17.5, 2.6, D / 2 - 0.04), Vector3(0.5, 0.18, 0.05), Mats.emissive(Color(0.2, 1.0, 0.3), 1.5), false)


func _window(pos: Vector3, along_z: bool) -> void:
	var size := Vector3(2.2, 1.5, 0.04)
	var bar := Vector3(0.06, 1.5, 0.05)
	if along_z:
		size = Vector3(0.04, 1.5, 2.2)
		bar = Vector3(0.05, 1.5, 0.06)
	Build.box(_office, pos, size, Mats.emissive(Color(0.70, 0.85, 1.0), 1.0), false)
	Build.box(_office, pos, bar, Mats.solid(Color(0.3, 0.3, 0.32)), false)


# --- desks ---------------------------------------------------------------------------

func _build_pods() -> void:
	var fabric := Mats.solid(Color(0.34, 0.40, 0.50))
	for px in POD_X:
		for pz in POD_Z:
			var c := Vector3(px, 0.0, pz)
			var part_body := Build.body(_office, c)
			Build.part(part_body, Vector3(0, 1.04, 0), Vector3(3.4, 0.6, 0.05), fabric)
			for side in [1, -1]:
				Build.part(part_body, Vector3(0, 0.94, side * 0.45), Vector3(0.04, 0.4, 0.7), fabric)
				for ix in [-1, 1]:
					_workstation(c + Vector3(ix * 0.85, 0.0, side * 0.45), 0.0 if side > 0 else PI)


## One desk with monitor, PC, phone, keyboard and chair. The person sits on local +Z.
func _workstation(pos: Vector3, rot_y: float) -> void:
	var ws := Node3D.new()
	ws.position = pos
	ws.rotation.y = rot_y
	_office.add_child(ws)

	var top := Mats.solid(Color(0.80, 0.72, 0.58))
	var frame := Mats.solid(Color(0.30, 0.30, 0.32))
	var dark := Mats.solid(Color(0.10, 0.10, 0.11))
	var desk := Build.body(ws, Vector3.ZERO)
	Build.part(desk, Vector3(0, 0.72, 0), Vector3(1.6, 0.04, 0.8), top)
	Build.part(desk, Vector3(-0.76, 0.35, 0), Vector3(0.04, 0.70, 0.76), frame)
	Build.part(desk, Vector3(0.76, 0.35, 0), Vector3(0.04, 0.70, 0.76), frame)
	Build.part(desk, Vector3(0, 0.6, -0.36), Vector3(1.5, 0.3, 0.03), frame)
	Build.part(desk, Vector3(0, 0.75, 0.2), Vector3(0.42, 0.02, 0.15), dark, false)  # keyboard
	Build.part(desk, Vector3(0.34, 0.7525, 0.2), Vector3(0.06, 0.025, 0.1), dark, false)  # mouse

	_place(ws, Destructible.create(Destructible.Kind.MONITOR), Vector3(0.05, 0.74, -0.2))
	if _rng.randf() < 0.9:
		_place(ws, Destructible.create(Destructible.Kind.PHONE), Vector3(0.62, 0.74, -0.05), _rng.randf_range(-0.3, 0.3))
	if _rng.randf() < 0.85:
		_place(ws, Destructible.create(Destructible.Kind.COMPUTER), Vector3(-0.65, 0.74, -0.12))
	_chair(ws, Vector3(0, 0, 0.95), _rng.randf_range(-0.5, 0.5))


func _chair(parent: Node, pos: Vector3, yaw: float) -> void:
	var seat_mat := Mats.solid(Color(0.18, 0.20, 0.28))
	var base_mat := Mats.solid(Color(0.10, 0.10, 0.11))
	var c := Build.body(parent, pos, yaw)
	Build.part(c, Vector3(0, 0.04, 0), Vector3(0.5, 0.04, 0.5), base_mat, false)
	Build.part(c, Vector3(0, 0.25, 0), Vector3(0.06, 0.4, 0.06), base_mat, false)
	Build.part(c, Vector3(0, 0.46, 0), Vector3(0.46, 0.06, 0.46), seat_mat)
	Build.part(c, Vector3(0, 0.75, 0.21), Vector3(0.44, 0.5, 0.05), seat_mat)


func _place(parent: Node, node: Node3D, pos: Vector3, rot_y := 0.0) -> void:
	node.position = pos
	node.rotation.y = rot_y
	parent.add_child(node)


# --- room features ---------------------------------------------------------------------

func _build_pillars() -> void:
	var mat := Mats.solid(Color(0.72, 0.70, 0.66))
	for x in PILLAR_X:
		for z in PILLAR_Z:
			Build.box(_office, Vector3(x, H / 2, z), Vector3(0.8, H, 0.8), mat)


func _build_copy_corner() -> void:
	for x in [14.2, 15.5, 16.8, 18.1]:
		_place(_office, Destructible.create(Destructible.Kind.COPIER), Vector3(x, 0, -D / 2 + 0.6))
	for x in [15.0, 17.0]:
		_place(_office, Destructible.create(Destructible.Kind.COPIER), Vector3(x, 0, -8.5), PI)
	# paper table
	Build.box(_office, Vector3(19.6, 0.4, -10.0), Vector3(0.6, 0.8, 2.5), Mats.solid(Color(0.80, 0.72, 0.58)))
	Build.box(_office, Vector3(19.6, 0.93, -10.5), Vector3(0.35, 0.26, 0.3), Mats.solid(Color(0.95, 0.95, 0.95)))
	Build.box(_office, Vector3(19.6, 0.93, -9.6), Vector3(0.35, 0.26, 0.3), Mats.solid(Color(0.95, 0.95, 0.95)))


func _build_meeting_room() -> void:
	var glass := Mats.glass(Color(0.6, 0.8, 0.9, 0.22))
	var frame := Mats.solid(Color(0.25, 0.25, 0.28))
	# glass walls: west side (with a door gap) and north side
	Build.box(_office, Vector3(13.0, H / 2, 5.5), Vector3(0.05, H, 3.0), glass)
	Build.box(_office, Vector3(13.0, H / 2, 11.3), Vector3(0.05, H, 5.4), glass)
	Build.box(_office, Vector3(16.5, H / 2, 4.0), Vector3(7.0, H, 0.05), glass)
	for z in [4.0, 7.0, 8.6, 14.0 - 0.05]:
		Build.box(_office, Vector3(13.0, H / 2, z), Vector3(0.08, H, 0.08), frame)
	# table and chairs
	var table := Build.body(_office, Vector3(16.5, 0, 9.0))
	Build.part(table, Vector3(0, 0.74, 0), Vector3(3.6, 0.05, 1.3), Mats.solid(Color(0.35, 0.22, 0.14)))
	Build.part(table, Vector3(-1.5, 0.36, 0), Vector3(0.1, 0.72, 1.0), frame)
	Build.part(table, Vector3(1.5, 0.36, 0), Vector3(0.1, 0.72, 1.0), frame)
	for x in [-1.2, 0.0, 1.2]:
		_chair(_office, Vector3(16.5 + x, 0, 9.0 + 1.1), _rng.randf_range(-0.3, 0.3))
		_chair(_office, Vector3(16.5 + x, 0, 9.0 - 1.1), PI + _rng.randf_range(-0.3, 0.3))
	_place(_office, Destructible.create(Destructible.Kind.PHONE), Vector3(16.5, 0.765, 9.0), 0.4)
	_place(_office, Destructible.create(Destructible.Kind.PHONE), Vector3(15.3, 0.765, 9.1), -0.5)
	# whiteboard on the east wall
	Build.box(_office, Vector3(W / 2 - 0.03, 1.5, 9.0), Vector3(0.05, 1.2, 2.6), Mats.solid(Color(0.95, 0.95, 0.97)), false)


func _build_decor() -> void:
	var pot := Mats.solid(Color(0.30, 0.18, 0.12))
	var leaf := Mats.solid(Color(0.15, 0.45, 0.20))
	for p in [Vector3(-19.0, 0, -13.0), Vector3(-19.0, 0, 13.0), Vector3(12.2, 0, -5.0), Vector3(12.2, 0, 14.0 - 0.8), Vector3(19.0, 0, 3.0)]:
		var b := Build.body(_office, p)
		Build.part(b, Vector3(0, 0.2, 0), Vector3(0.4, 0.4, 0.4), pot)
		Build.part(b, Vector3(0, 0.75, 0), Vector3(0.55, 0.7, 0.55), leaf, false, 0.8)
