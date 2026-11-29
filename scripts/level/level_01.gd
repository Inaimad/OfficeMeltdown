extends Node3D
## Level 1: one open-space office room. The geometry is assembled from code (see Build / Shapes / Mats),
## so the whole map is readable and diffable as text. Player, HUD and pause menu are real scene nodes.

const W := 40.0  # X size
const D := 28.0  # Z size
const H := 3.2  # ceiling height
const T := 0.4  # wall thickness

const GROUND_OFFSET := Vector3(130, 0, 0)  # the ground floor is built far to the east

const POD_X := [-14.0, -6.0, 2.0, 10.0]
const POD_Z := [-9.0, -2.0, 5.0]
const PILLAR_X := [-10.0, -2.0, 6.0]
const PILLAR_Z := [-5.5, 1.5]
const MY_POD := Vector2(10.0, -9.0)  # the pod with your desk: east wing, back row

@export var spawn_people := true  # tests turn this off to keep the line of fire clear
@export var armed_at_start := false  # normally you have no weapon until the finale; tests start armed

var _rng := RandomNumberGenerator.new()
var _seats: Array[Dictionary] = []  # every chair a worker can sit on
var _people: Array[Person] = []
var _kills := 0
var ground: GroundFloor
var elevators: Array[Elevator] = []
var _office: Node3D
var _total := 0
var _was_unarmed := true
var _broken := 0

@onready var _hud: CanvasLayer = $HUD
@onready var _weapons: Weapons = $Player/Head/Camera3D/Weapons


func _ready() -> void:
	_rng.seed = 1993
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Quest.reset()
	Quest.set_armed(armed_at_start)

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
	_build_building()
	if spawn_people:
		_build_people()

	var props := get_tree().get_nodes_in_group("destructible")
	_total = props.size()
	for p in props:
		p.destroyed.connect(_on_destroyed)
	_hud.set_progress(0, _total)
	_hud.set_kills(0, _people.size())
	$Player.prompt_changed.connect(_hud.set_prompt)
	_weapons.weapon_changed.connect(_hud.set_weapon)
	_hud.set_weapon(_weapons.current().display_name)
	for ui in [DialogueUI.new(), SpreadsheetUI.new(), Finale.new()]:  # conversation box, the spreadsheet "work" game, the finale
		add_child(ui)
	Quest.changed.connect(_on_quest_changed)
	Quest.toast.connect(_hud.toast)
	_on_quest_changed()


func _on_quest_changed() -> void:
	_hud.set_objective(Quest.objective())
	if Quest.armed:
		_hud.set_weapon(_weapons.current().display_name)
		if _was_unarmed:
			_hud.set_hint("LMB SHOOT   RMB AIM   R RELOAD   1/2/0 WEAPON   E USE", 9.0)
	_was_unarmed = not Quest.armed


func _process(_delta: float) -> void:
	if not Quest.armed:  # empty-handed (or just the card)
		_hud.set_ammo("", false)
		_hud.set_crosshair(0.0, 1.0)
		_hud.set_weapon("ACCESS CARD" if Quest.has_card else "")
		return
	var w := _weapons.current()
	_hud.set_ammo(w.ammo_text(), w.mag_size > 0 and w.ammo <= 0 and not w.reloading)
	_hud.set_crosshair(_weapons.crosshair_radius(get_viewport().get_visible_rect().size.y), _weapons.aim_amount)


## The ground floor (far to the east) and the lifts that connect it to the open space.
func _build_building() -> void:
	ground = GroundFloor.new()
	ground.name = "GroundFloor"
	ground.position = GROUND_OFFSET
	add_child(ground)
	ground.build(self)
	var upper: Array[Elevator] = []
	for x in [-1.2, 1.2]:
		var e := Elevator.create("OPEN SPACE")
		e.position = Vector3(x, 0, D / 2 + T / 2)
		e.rotation.y = PI
		_office.add_child(e)
		upper.append(e)
	for i in 2:
		ground.elevators[i].link(upper[i])
		upper[i].link(ground.elevators[i])
	elevators = upper + ground.elevators
	# you arrive in the lobby
	var player: Node3D = $Player
	player.global_position = ground.to_global(ground.spawn_point)
	player.rotation = Vector3.ZERO


func _on_chair_destroyed(_chair: Node, person_id: int) -> void:
	var who := instance_from_id(person_id) as Person  # null if they were gibbed meanwhile
	if who != null and not who.dead and not who.fleeing:  # somebody who already ran off is not on it any more
		who.knock_down()


func _on_killed(_who: Node) -> void:
	_kills += 1
	_hud.set_kills(_kills, _people.size())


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
	var post := RetroPost.new()  # the Doom-style look (F9 toggles it)
	add_child(post)
	post.setup(env)


func _build_shell() -> void:
	var wall := Mats.wall()
	Build.box(_office, Vector3(0, -0.5, 0), Vector3(W + 2 * T, 1.0, D + 2 * T), Mats.carpet())
	Build.box(_office, Vector3(0, H + 0.5, 0), Vector3(W + 2 * T, 1.0, D + 2 * T), Mats.ceiling())
	Build.box(_office, Vector3(0, H / 2, -D / 2 - T / 2), Vector3(W + 2 * T, H, T), wall)
	# the south wall has two lift doors (x = -1.2 and +1.2)
	Build.wall(_office, Vector3(-W / 2 - T, 0, D / 2 + T / 2), Vector3(W / 2 + T, 0, D / 2 + T / 2), H, wall, [{"at": W / 2 + T - 1.2, "w": 1.4, "h": 2.4}, {"at": W / 2 + T + 1.2, "w": 1.4, "h": 2.4}], T)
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


## A ceiling light fixture you can shoot out; it dims `light` when it goes (share = fixtures on that light).
func _fixture(parent: Node3D, pos: Vector3, light: OmniLight3D, share: int) -> void:
	var f := Destructible.create(Destructible.Kind.LIGHT)
	_place(parent, f, pos)
	f.set_meta("light", light)
	f.set_meta("dim", light.light_energy / maxf(share, 1))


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
	for x in [-12.5, -7.5, 7.5, 12.5, 17.5]:  # (no windows where the lifts are)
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
			var mine_pod: bool = px == MY_POD.x and pz == MY_POD.y
			# the low screen between the two rows: four sections + two side dividers, all breakable
			for i in 4:
				_place(_office, Destructible.create(Destructible.Kind.PARTITION), c + Vector3(-1.275 + i * 0.85, 0.74, 0))
			for side in [1, -1]:
				_place(_office, Destructible.create(Destructible.Kind.DIVIDER), c + Vector3(0, 0.74, side * 0.45))
			for side in [1, -1]:
				for ix in [-1, 1]:
					_workstation(c + Vector3(ix * 0.85, 0.0, side * 0.45), 0.0 if side > 0 else PI, null, mine_pod and ix == 1 and side == -1)


## One desk with monitor, PC, phone and chair. The person sits on local +Z.
func _workstation(pos: Vector3, rot_y: float, parent: Node3D = null, mine := false) -> void:
	var ws := Node3D.new()
	ws.position = pos
	ws.rotation.y = rot_y
	(parent if parent != null else _office).add_child(ws)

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
	var chair := Destructible.create(Destructible.Kind.CHAIR)
	var yaw := _rng.randf_range(-0.5, 0.5)
	_place(ws, chair, Vector3(0, 0, 0.95), yaw)
	if mine:  # YOUR desk: a cactus, a pink sticky note on the monitor, nobody sits here; look at it and press E to work
		_mark_my_desk(ws, desk)
	else:
		_seats.append({"parent": ws, "chair": chair, "pos": Vector3(0, 0, 0.95), "yaw": yaw, "pose": "sit", "pod": ws.position})


func _mark_my_desk(ws: Node3D, desk: Desk) -> void:
	Quest.desk = ws
	_item(ws, desk, Destructible.Kind.CACTUS, Vector3(-0.52, 0.74, 0.16))
	var note := Destructible.create(Destructible.Kind.NOTE)
	_place(ws, note, Vector3(0.31, 1.27, -0.181))
	desk.items.append(note)
	var l := Label3D.new()
	l.text = "HELLO\nNEW HIRE!\n:)"
	l.font = Ui.font()
	l.font_size = 22
	l.pixel_size = 0.00075
	l.modulate = Color(0.45, 0.05, 0.25)
	l.shaded = false
	l.position = Vector3(0, 0, 0.004)
	note.add_child(l)
	var spot := Interactable.create(Vector3(0.9, 0.6, 0.74), "", func(p): Quest.start_work(p), null, 4)
	spot.prompt_fn = func(): return "[E] START WORKING" if Quest.can_work() else ""
	spot.position = Vector3(0.0, 1.05, 0.18)
	ws.add_child(spot)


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
		for side in [1, -1]:
			var mc := Destructible.create(Destructible.Kind.CHAIR)
			var myaw: float = (0.0 if side == 1 else PI) + _rng.randf_range(-0.3, 0.3)
			var mpos := Vector3(16.5 + x, 0, 9.0 + side * 1.1)
			_place(_office, mc, mpos, myaw)
			_seats.append({"parent": _office, "chair": mc, "pos": mpos, "yaw": myaw, "pose": "sit_idle", "pod": Vector3(999, 0, 999)})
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


# --- people ----------------------------------------------------------------------------------

func _person(parent: Node3D, kind: String, mode: Person.Mode, pose: String, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Person:
	var p := Person.create(Look.random(rng, kind), mode, pose)
	p.position = pos
	p.rotation.y = yaw
	parent.add_child(p)
	_people.append(p)
	p.killed.connect(_on_killed)
	match kind:  # everybody has something to say (E)
		"guard":
			p.npc_id = "guard"
			p.npc_name = "SECURITY GUARD"
		"programmer":
			p.npc_id = "programmer"
			p.npc_name = _name_for(p)
		_:
			p.npc_id = "worker"
			p.npc_name = _name_for(p)
	return p


func _name_for(p: Person) -> String:
	var names: Array = ["ANNA", "KASIA", "MAGDA", "EWA", "OLA", "BASIA", "ZOSIA", "KAROLINA"] if p.look.female else ["MAREK", "TOMEK", "PIOTR", "ADAM", "KUBA", "WOJTEK", "MICHAL", "BARTEK"]
	return names[absi(hash(Vector3i(p.position * 10.0))) % names.size()]


func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# workers at their desks (about two thirds of the desks are occupied) and around the meeting table
	for seat in _seats:
		var pod: Vector3 = seat.pod
		var cluster := absf(pod.x + 14.0) < 2.0 and (absf(pod.z - 5.0) < 1.6 or absf(pod.z + 2.0) < 1.6)  # the programmers' corner
		var meeting: bool = seat.pose == "sit_idle"
		if not cluster and not meeting and rng.randf() > 0.65:
			continue
		if meeting and rng.randf() > float(seat.get("chance", 1.0)):
			continue
		var kind := "programmer" if (cluster or rng.randf() < 0.1) else "business"
		var yaw: float = seat.yaw
		var pos: Vector3 = seat.pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.03)
		var who := _person(seat.parent, kind, Person.Mode.SIT, seat.pose, pos, yaw + PI, rng)
		var chair: Destructible = seat.chair
		chair.destroyed.connect(_on_chair_destroyed.bind(who.get_instance_id()))
	# by the copiers, at the water cooler, at the whiteboard, chatting in an aisle
	_person(_office, "business", Person.Mode.STAND, "copier", Vector3(14.85, 0, -12.35), PI, rng)
	_person(_office, "programmer", Person.Mode.STAND, "copier", Vector3(17.45, 0, -12.35), PI + 0.2, rng)
	_person(_office, "business", Person.Mode.STAND, "talk", Vector3(18.4, 0, -2.5), PI / 2, rng)
	_person(_office, "programmer", Person.Mode.STAND, "talk", Vector3(18.45, 0, -3.6), PI / 2 + 0.5, rng)
	_person(_office, "business", Person.Mode.STAND, "board", Vector3(19.05, 0, 9.4), PI / 2, rng)
	_person(_office, "business", Person.Mode.STAND, "talk", Vector3(8.0, 0, 0.6), PI / 2 + 0.3, rng)
	_person(_office, "programmer", Person.Mode.STAND, "talk", Vector3(8.9, 0, 0.9), -PI / 2 - 0.2, rng)
	# walkers pacing the aisles (they pause when you get close)
	var routes := [
		[Vector3(-17, 0, -4.4), Vector3(12.4, 0, -4.4)], [Vector3(-17, 0, 0.5), Vector3(6.5, 0, 0.5)],
		[Vector3(-8.5, 0, -12.5), Vector3(-8.5, 0, 12.0)], [Vector3(4.6, 0, -12.5), Vector3(4.6, 0, 12.0)],
	]
	for r in routes:
		var w := _person(_office, "programmer" if rng.randf() < 0.25 else "business", Person.Mode.WALK, "walk", (r[0] as Vector3).lerp(r[1], rng.randf()), 0.0, rng)
		w.path = r
		w._path_i = 1
