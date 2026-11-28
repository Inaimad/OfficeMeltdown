extends Node3D
## Level 1: one open-space office room. The geometry is assembled from code (see Build / Shapes / Mats),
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
@onready var _weapons: Weapons = $Player/Head/Camera3D/Weapons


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
	_weapons.weapon_changed.connect(_hud.set_weapon)
	_hud.set_weapon(_weapons.current().display_name)


func _process(_delta: float) -> void:
	_hud.set_crosshair(_weapons.crosshair_radius(get_viewport().get_visible_rect().size.y), _weapons.aim_amount)


func _on_destroyed(who: Node) -> void:
	if who.has_meta("light"):  # a ceiling fixture went out
		var l: OmniLight3D = who.get_meta("light")
		l.light_energy = maxf(l.light_energy - float(who.get_meta("dim")), 0.0)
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

	# skirting boards and a ceiling trim all around
	var skirt := Mats.solid(Color(0.30, 0.22, 0.16))
	var trim := Mats.solid(Color(0.92, 0.92, 0.90))
	for z in [-D / 2 + 0.02, D / 2 - 0.02]:
		Build.box(_office, Vector3(0, 0.07, z), Vector3(W, 0.14, 0.04), skirt, false)
		Build.box(_office, Vector3(0, H - 0.04, z), Vector3(W, 0.08, 0.06), trim, false)
	for x in [-W / 2 + 0.02, W / 2 - 0.02]:
		Build.box(_office, Vector3(x, 0.07, 0), Vector3(0.04, 0.14, D), skirt, false)
		Build.box(_office, Vector3(x, H - 0.04, 0), Vector3(0.06, 0.08, D), trim, false)


func _build_lights() -> void:
	# 8 real lights (the Compatibility renderer allows 8 per object)
	var omnis: Array[OmniLight3D] = []
	for x in [-14.0, -4.7, 4.7, 14.0]:
		for z in [-7.0, 7.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x, H - 0.6, z)
			l.light_color = Color(1.0, 0.96, 0.86)
			l.light_energy = 0.9
			l.omni_range = 16.0
			_office.add_child(l)
			omnis.append(l)
	# 15 ceiling fixtures you can shoot out; each one dims the nearest real light a bit
	var shares := {}
	var fixtures: Array[Destructible] = []
	for x in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for z in [-8.0, 0.0, 8.0]:
			var f := Destructible.create(Destructible.Kind.LIGHT)
			_place(_office, f, Vector3(x, H - 0.025, z))
			var best: OmniLight3D = omnis[0]
			for l in omnis:
				if Vector2(l.position.x - x, l.position.z - z).length() < Vector2(best.position.x - x, best.position.z - z).length():
					best = l
			f.set_meta("light", best)
			shares[best] = shares.get(best, 0) + 1
			fixtures.append(f)
	for f in fixtures:
		var l: OmniLight3D = f.get_meta("light")
		f.set_meta("dim", 0.9 / shares[l])


func _build_windows() -> void:
	for x in [-17.5, -12.5, -7.5, -2.5, 2.5, 7.5, 12.5, 17.5]:
		_window(Vector3(x, 1.75, -D / 2 + 0.02), 0.0)
	for x in [-12.5, -7.5, -2.5, 2.5, 7.5, 12.5, 17.5]:
		_window(Vector3(x, 1.75, D / 2 - 0.02), PI)
	for z in [-9.0, -3.0, 3.0, 9.0]:
		_window(Vector3(-W / 2 + 0.02, 1.75, z), PI / 2)

	# exit door with frame, handle and sign, in the south wall
	var door := Mats.solid(Color(0.25, 0.18, 0.12))
	var frame := Mats.solid(Color(0.85, 0.85, 0.82))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 1.05, 0), Vector3(1.1, 2.1, 0.06), door, 0.01),
		Shapes.pbox(Vector3(-0.6, 1.1, 0), Vector3(0.1, 2.2, 0.1), frame, 0.01),
		Shapes.pbox(Vector3(0.6, 1.1, 0), Vector3(0.1, 2.2, 0.1), frame, 0.01),
		Shapes.pbox(Vector3(0, 2.2, 0), Vector3(1.3, 0.1, 0.1), frame, 0.01),
		Shapes.pcyl(Vector3(0.4, 1.0, -0.06), 0.02, 0.1, Mats.solid(Color(0.7, 0.7, 0.72)), Vector3(PI / 2, 0, 0), false, 10),
		Shapes.pbox(Vector3(0, 2.5, -0.02), Vector3(0.5, 0.18, 0.05), Mats.emissive(Color(0.2, 1.0, 0.3), 1.5), 0.01),
	]
	Build.compound(_office, Vector3(-17.5, 0, D / 2 - 0.06), parts, 0.0, false)


## A window: glowing pane with a frame and mullion. rot_y: 0 = north wall, PI = south, PI/2 = west.
func _window(pos: Vector3, rot_y: float) -> void:
	var frame := Mats.solid(Color(0.85, 0.85, 0.82))
	var sky := Mats.emissive(Color(0.70, 0.85, 1.0), 1.0)
	var parts: Array = [
		Shapes.pbox(Vector3.ZERO, Vector3(2.0, 1.4, 0.03), sky, 0.0),
		Shapes.pbox(Vector3(0, 0.75, 0.01), Vector3(2.3, 0.1, 0.08), frame, 0.01),
		Shapes.pbox(Vector3(0, -0.75, 0.01), Vector3(2.3, 0.1, 0.08), frame, 0.01),
		Shapes.pbox(Vector3(-1.1, 0, 0.01), Vector3(0.1, 1.6, 0.08), frame, 0.01),
		Shapes.pbox(Vector3(1.1, 0, 0.01), Vector3(0.1, 1.6, 0.08), frame, 0.01),
		Shapes.pbox(Vector3(0, 0, 0.02), Vector3(0.05, 1.4, 0.05), frame, 0.01),
		Shapes.pbox(Vector3(0, 0, 0.02), Vector3(2.0, 0.05, 0.05), frame, 0.01),
		Shapes.pbox(Vector3(0, -0.82, 0.07), Vector3(2.4, 0.04, 0.16), frame, 0.015),  # sill
	]
	Build.compound(_office, pos, parts, rot_y, false)
	# the glass itself: crack it, then it shatters and the bright "outside" shows through
	var glass := GlassPane.create(2.0, 1.4)
	glass.position = pos + Basis(Vector3.UP, rot_y) * Vector3(0, 0, 0.035)
	glass.rotation.y = rot_y
	_office.add_child(glass)


# --- desks ---------------------------------------------------------------------------

func _build_pods() -> void:
	for px in POD_X:
		for pz in POD_Z:
			var c := Vector3(px, 0.0, pz)
			# the low screen between the two rows: four sections + two side dividers, all breakable
			for i in 4:
				_place(_office, Destructible.create(Destructible.Kind.PARTITION), c + Vector3(-1.275 + i * 0.85, 0.74, 0))
			for side in [1, -1]:
				_place(_office, Destructible.create(Destructible.Kind.DIVIDER), c + Vector3(0, 0.74, side * 0.45))
			for side in [1, -1]:
				for ix in [-1, 1]:
					_workstation(c + Vector3(ix * 0.85, 0.0, side * 0.45), 0.0 if side > 0 else PI)


## One desk with monitor, PC, phone and chair. The person sits on local +Z.
func _workstation(pos: Vector3, rot_y: float) -> void:
	var ws := Node3D.new()
	ws.position = pos
	ws.rotation.y = rot_y
	_office.add_child(ws)

	var desk := Desk.create(1.6, 0.8, _rng.randi() % 3, true)
	ws.add_child(desk)
	_item(ws, desk, Destructible.Kind.MONITOR, Vector3(0.05, 0.74, -0.2), 0.0, _rng.randi() % 5)
	_item(ws, desk, Destructible.Kind.KEYBOARD, Vector3(0.0, 0.74, 0.2))
	_item(ws, desk, Destructible.Kind.MOUSE, Vector3(0.34, 0.74, 0.2), _rng.randf_range(-0.3, 0.3))
	if _rng.randf() < 0.8:
		_item(ws, desk, Destructible.Kind.MUG, Vector3(-0.3, 0.74, 0.27), _rng.randf_range(-3.0, 3.0))
	if _rng.randf() < 0.7:
		_item(ws, desk, Destructible.Kind.PAPERS, Vector3(0.58, 0.74, 0.27), _rng.randf_range(-0.4, 0.4))
	if _rng.randf() < 0.9:
		_item(ws, desk, Destructible.Kind.PHONE, Vector3(0.62, 0.74, -0.05), _rng.randf_range(-0.3, 0.3))
	if _rng.randf() < 0.85:
		_item(ws, desk, Destructible.Kind.COMPUTER, Vector3(-0.65, 0.74, -0.12))
	_place(ws, Destructible.create(Destructible.Kind.CHAIR), Vector3(0, 0, 0.95), _rng.randf_range(-0.5, 0.5))


## Creates something that stands on a desk; it falls when the desk topples.
func _item(parent: Node3D, desk: Desk, kind: Destructible.Kind, pos: Vector3, rot_y := 0.0, variant := 0) -> void:
	var d := Destructible.create(kind, variant)
	_place(parent, d, pos, rot_y)
	desk.items.append(d)


func _place(parent: Node, node: Node3D, pos: Vector3, rot_y := 0.0) -> void:
	node.position = pos
	node.rotation.y = rot_y
	parent.add_child(node)


# --- room features ---------------------------------------------------------------------

func _build_pillars() -> void:
	var mat := Mats.solid(Color(0.74, 0.72, 0.68))
	var base := Mats.solid(Color(0.30, 0.22, 0.16))
	for x in PILLAR_X:
		for z in PILLAR_Z:
			var parts: Array = [
				Shapes.pcyl(Vector3(0, H / 2, 0), 0.36, H, mat, Vector3.ZERO, true, 28),
				Shapes.pcyl(Vector3(0, 0.07, 0), 0.42, 0.14, base, Vector3.ZERO, false, 28),
				Shapes.pcyl(Vector3(0, 0.17, 0), 0.38, 0.06, mat, Vector3.ZERO, false, 28),
				Shapes.pcyl(Vector3(0, H - 0.09, 0), 0.41, 0.18, mat, Vector3.ZERO, false, 28),
			]
			Build.compound(_office, Vector3(x, 0, z), parts)


func _build_copy_corner() -> void:
	for x in [14.2, 15.5, 16.8, 18.1]:
		_place(_office, Destructible.create(Destructible.Kind.COPIER), Vector3(x, 0, -D / 2 + 0.6))
	for x in [15.0, 17.0]:
		_place(_office, Destructible.create(Destructible.Kind.COPIER), Vector3(x, 0, -8.5), PI)
	# paper table with ream stacks
	var wood := Mats.wood()
	var paper := Mats.solid(Color(0.95, 0.95, 0.95))
	var frame := Mats.solid(Color(0.30, 0.30, 0.32))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.78, 0), Vector3(0.6, 0.04, 2.5), wood, 0.012, Vector3.ZERO, true),
		Shapes.pbox(Vector3(0, 0.38, -1.1), Vector3(0.5, 0.74, 0.05), frame, 0.01, Vector3.ZERO, true),
		Shapes.pbox(Vector3(0, 0.38, 1.1), Vector3(0.5, 0.74, 0.05), frame, 0.01, Vector3.ZERO, true),
	]
	for i in 5:
		parts.append(Shapes.pbox(Vector3(0.0, 0.84 + (i % 2) * 0.06, -0.9 + i * 0.4), Vector3(0.3, 0.06, 0.22), paper, 0.004, Vector3(0, 0.1 * i, 0)))
	Build.compound(_office, Vector3(19.6, 0, -10.0), parts)


func _build_meeting_room() -> void:
	var frame := Mats.solid(Color(0.25, 0.25, 0.28))
	# glass walls (can be shot out): west side with a door gap, and north side
	_glass(Vector3(13.0, H / 2, 5.5), 3.0, PI / 2)
	_glass(Vector3(13.0, H / 2, 11.3), 5.4, PI / 2)
	_glass(Vector3(16.5, H / 2, 4.0), 7.0, 0.0)
	for z in [4.0, 7.0, 8.6, 14.0 - 0.05]:
		Build.box(_office, Vector3(13.0, H / 2, z), Vector3(0.08, H, 0.08), frame, true)
	Build.box(_office, Vector3(13.0, H - 0.04, 9.0), Vector3(0.08, 0.08, 10.0), frame, false)
	Build.box(_office, Vector3(16.5, H - 0.04, 4.0), Vector3(7.0, 0.08, 0.08), frame, false)
	Build.box(_office, Vector3(13.0, 0.04, 9.0), Vector3(0.08, 0.08, 10.0), frame, false)
	Build.box(_office, Vector3(16.5, 0.04, 4.0), Vector3(7.0, 0.08, 0.08), frame, false)

	# table (a sturdy Desk: shoot a leg and it tips over), chairs, phones
	var table := Desk.create(3.6, 1.3, 0, false)
	table.position = Vector3(16.5, 0, 9.0)
	_office.add_child(table)
	for x in [-1.2, 0.0, 1.2]:
		_place(_office, Destructible.create(Destructible.Kind.CHAIR), Vector3(16.5 + x, 0, 9.0 + 1.1), _rng.randf_range(-0.3, 0.3))
		_place(_office, Destructible.create(Destructible.Kind.CHAIR), Vector3(16.5 + x, 0, 9.0 - 1.1), PI + _rng.randf_range(-0.3, 0.3))
	_item(_office, table, Destructible.Kind.PHONE, Vector3(16.5, 0.74, 9.0), 0.4)
	_item(_office, table, Destructible.Kind.PHONE, Vector3(15.3, 0.74, 9.1), -0.5)

	# whiteboard on the east wall
	_place(_office, Destructible.create(Destructible.Kind.WHITEBOARD), Vector3(W / 2 - 0.04, 1.5, 9.0), -PI / 2)


func _glass(pos: Vector3, width: float, rot_y: float) -> void:
	var g := GlassPane.create(width, H)
	g.position = pos
	g.rotation.y = rot_y
	_office.add_child(g)


func _build_decor() -> void:
	for p in [Vector3(-19.0, 0, -13.0), Vector3(-19.0, 0, 13.0), Vector3(12.2, 0, -5.0), Vector3(12.2, 0, 13.2), Vector3(19.0, 0, 3.0)]:
		_place(_office, Destructible.create(Destructible.Kind.PLANT), p, _rng.randf() * TAU)
	for p in [Vector3(-17.5, 0, -9.0), Vector3(-17.5, 0, 5.0), Vector3(8.0, 0, -4.5), Vector3(8.0, 0, 8.5), Vector3(-9.0, 0, 11.5)]:
		_place(_office, Destructible.create(Destructible.Kind.BIN), p)
	_place(_office, Destructible.create(Destructible.Kind.COOLER), Vector3(19.3, 0, -3.0), -PI / 2)
	# wall things (their local +Z faces into the room)
	_place(_office, Destructible.create(Destructible.Kind.EXTINGUISHER), Vector3(-W / 2 + 0.09, 0.75, -1.0), PI / 2)
	_place(_office, Destructible.create(Destructible.Kind.EXTINGUISHER), Vector3(W / 2 - 0.09, 0.75, 12.5), -PI / 2)
	_place(_office, Destructible.create(Destructible.Kind.CLOCK), Vector3(-6.0, 2.5, -D / 2 + 0.04))
	_place(_office, Destructible.create(Destructible.Kind.CLOCK), Vector3(4.0, 2.5, D / 2 - 0.04), PI)
	for z in [-6.0, 6.0]:
		_place(_office, Destructible.create(Destructible.Kind.POSTER), Vector3(-W / 2 + 0.03, 1.7, z), PI / 2)
