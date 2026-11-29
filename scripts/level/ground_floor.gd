class_name GroundFloor
extends Node3D
## The ground floor of the building: lobby with reception and the lifts, a corridor with doors to the canteen,
## the toilets, a janitor's closet and an office. You start in the lobby; the lifts take you up to the open space.
## Local coordinates: x east, z south; the lobby is x 0..16, z 0..12 with the lifts in its north wall (z = 0).

const HG := 3.4  # ceiling height

var spawn_point := Vector3(8.0, 0.05, 10.2)
var elevators: Array[Elevator] = []
var doors: Array[Door] = []

var _lv: Node3D  # the level (we use its helpers: _place, _person, _fixture, _seats ...)
var _wall: Material


func build(level: Node3D) -> void:
	_lv = level
	_wall = Mats.wall()
	_floors_and_walls()
	_lobby()
	_corridor()
	_canteen()
	_toilets()
	_janitor()
	_office()


# --- shell ----------------------------------------------------------------------------------------

func _slab(x0: float, x1: float, z0: float, z1: float, mat: Material) -> void:
	Build.box(self, Vector3((x0 + x1) / 2.0, -0.5, (z0 + z1) / 2.0), Vector3(x1 - x0, 1.0, z1 - z0), mat)


func _w(a: Vector2, b: Vector2, gaps: Array = [], mat: Material = null) -> void:
	Build.wall(self, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), HG, mat if mat != null else _wall, gaps)


func _floors_and_walls() -> void:
	_slab(0, 16, 0, 12, Mats.marble())  # lobby
	_slab(-14, 0, 4.5, 7.5, Mats.carpet())  # corridor
	_slab(-12, 0, -4, 4.5, Mats.vinyl())  # canteen
	_slab(-10, 0, 7.5, 13, Mats.bath_tiles())  # toilets
	_slab(-13.6, -10, 7.5, 10.7, Mats.bath_tiles())  # janitor
	_slab(-19, -14, 2, 9, Mats.carpet())  # office
	Build.box(self, Vector3(-1.5, HG + 0.5, 4.5), Vector3(40, 1.0, 20), Mats.ceiling())

	# lobby
	_w(Vector2(0, 0), Vector2(16, 0), [{"at": 5.5, "w": 1.4, "h": 2.4}, {"at": 8.5, "w": 1.4, "h": 2.4}])  # lifts
	_w(Vector2(16, 0), Vector2(16, 12))
	_w(Vector2(0, 12), Vector2(16, 12), [{"at": 8.0, "w": 3.0, "h": 2.6}])  # entrance
	_w(Vector2(0, 0), Vector2(0, 12), [{"at": 6.0, "w": 3.0, "h": 2.6}])  # to the corridor
	# corridor
	_w(Vector2(-14, 4.5), Vector2(0, 4.5), [{"at": 8.0, "w": 1.0, "h": 2.1}])  # canteen door at x = -6
	_w(Vector2(-14, 7.5), Vector2(0, 7.5), [{"at": 9.0, "w": 1.0, "h": 2.1}, {"at": 2.0, "w": 1.0, "h": 2.1}])  # toilets x = -5, janitor x = -12
	_w(Vector2(-14, 4.5), Vector2(-14, 7.5), [{"at": 1.5, "w": 1.0, "h": 2.1}])  # office door
	# canteen
	_w(Vector2(-12, -4), Vector2(0, -4))
	_w(Vector2(-12, -4), Vector2(-12, 4.5))
	_w(Vector2(0, -4), Vector2(0, 0))
	# toilets (tiled walls)
	_w(Vector2(-10, 13), Vector2(0, 13), [], Mats.bath_tiles())
	_w(Vector2(-10, 7.5), Vector2(-10, 13), [], Mats.bath_tiles())
	_w(Vector2(0, 12), Vector2(0, 13), [], Mats.bath_tiles())
	# janitor
	_w(Vector2(-13.6, 10.7), Vector2(-10, 10.7))
	_w(Vector2(-13.6, 7.5), Vector2(-13.6, 10.7))
	# office
	_w(Vector2(-19, 2), Vector2(-14, 2))
	_w(Vector2(-19, 9), Vector2(-14, 9))
	_w(Vector2(-19, 2), Vector2(-19, 9))
	_w(Vector2(-14, 2), Vector2(-14, 4.5))
	_w(Vector2(-14, 7.5), Vector2(-14, 9))

	# doors
	_door(Vector3(-6.5, 0, 4.5), 0.0, 1.0, 2.1, false, true)  # canteen
	_door(Vector3(-5.5, 0, 7.5), 0.0, 1.0, 2.1, false, true)  # toilets
	_door(Vector3(-12.5, 0, 7.5), 0.0, 1.0, 2.1, false, true)  # janitor
	_door(Vector3(-14, 0, 5.5), -PI / 2, 1.0, 2.1, false, true, Color(0.4, 0.3, 0.2))  # office
	_door(Vector3(6.5, 0, 12), 0.0, 1.5, 2.6, true, true)  # entrance, two glass leaves
	_door(Vector3(9.5, 0, 12), 0.0, 1.5, 2.6, true, false)
	# signs above the corridor doors
	_sign("CANTEEN", Vector3(-6, 2.35, 4.4), 0.0)
	_sign("TOILETS", Vector3(-5, 2.35, 7.6), PI)
	_sign("JANITOR", Vector3(-12, 2.35, 7.6), PI)
	_sign("OFFICE", Vector3(-14.1, 2.35, 6), PI / 2)
	_sign("ELEVATORS", Vector3(7.0, 2.85, 0.12), 0.0, 0.0055)
	_sign("LOBBY", Vector3(8.0, 3.1, 11.9), PI, 0.006)


func _door(pos: Vector3, yaw: float, w: float, h: float, glass: bool, hinge_left: bool, color := Color(0.55, 0.38, 0.22)) -> Door:
	var d := Door.create(w, h, glass, hinge_left, color)
	d.position = pos
	d.rotation.y = yaw
	add_child(d)
	doors.append(d)
	return d


func _sign(text: String, pos: Vector3, yaw: float, size := 0.0042) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font()
	l.font_size = 36
	l.pixel_size = size
	l.modulate = Color(0.95, 0.9, 0.6)
	l.shaded = false
	l.position = pos
	l.rotation.y = yaw
	add_child(l)


func _light(pos: Vector3, range_m := 9.0, fixtures: Array = []) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.96, 0.86)
	l.light_energy = 0.9
	l.omni_range = range_m
	add_child(l)
	for fp in fixtures:
		_lv._fixture(self, fp, l, fixtures.size())


func _item(kind: Destructible.Kind, pos: Vector3, yaw := 0.0) -> Destructible:
	var d := Destructible.create(kind)
	_lv._place(self, d, pos, yaw)
	return d


# --- lobby ------------------------------------------------------------------------------------------

func _lobby() -> void:
	_light(Vector3(4.5, HG - 0.5, 4.0), 11.0, [Vector3(3, HG - 0.025, 3), Vector3(6, HG - 0.025, 9), Vector3(3, HG - 0.025, 9)])
	_light(Vector3(11.5, HG - 0.5, 7.0), 11.0, [Vector3(11, HG - 0.025, 3), Vector3(13, HG - 0.025, 8), Vector3(10, HG - 0.025, 10)])
	# the lifts
	for x in [5.5, 8.5]:
		var e := Elevator.create("LOBBY")
		e.position = Vector3(x, 0, 0)
		add_child(e)
		elevators.append(e)
	# reception
	_item(Destructible.Kind.COUNTER, Vector3(2.4, 0, 8.6))
	_item(Destructible.Kind.COUNTER, Vector3(4.0, 0, 8.6))
	var m := _item(Destructible.Kind.MONITOR, Vector3(2.6, 0.96, 8.55), PI)
	m.variant = 3
	_item(Destructible.Kind.PHONE, Vector3(3.6, 0.96, 8.5), PI)
	var rec: Person = _lv._person(self, "business", Person.Mode.STAND, "talk", Vector3(3.2, 0, 7.7), 0.0, _lv._rng)
	rec.npc_id = "reception"
	rec.npc_name = "RECEPTIONIST"
	# waiting area
	_item(Destructible.Kind.SOFA, Vector3(14.9, 0, 3.0), -PI / 2)
	_item(Destructible.Kind.SOFA, Vector3(14.9, 0, 9.0), -PI / 2)
	var table := Desk.create(1.0, 0.6, 0, false)
	table.position = Vector3(12.9, 0, 6.0)
	table.rotation.y = PI / 2
	add_child(table)
	_item(Destructible.Kind.VENDING, Vector3(15.5, 0, 6.0), -PI / 2)
	for p in [Vector3(3.1, 0, 1.2), Vector3(11.0, 0, 1.2), Vector3(1.0, 0, 11.0), Vector3(15.0, 0, 11.0)]:
		_item(Destructible.Kind.PLANT, p, _lv._rng.randf() * TAU)
	for p in [Vector3(0.6, 0, 3.0), Vector3(15.4, 0, 11.4)]:
		_item(Destructible.Kind.BIN, p)
	_item(Destructible.Kind.EXTINGUISHER, Vector3(12.4, 0.75, 0.1))
	_item(Destructible.Kind.CLOCK, Vector3(3.0, 2.6, 11.92), PI)
	for z in [3.0, 9.0]:
		_item(Destructible.Kind.POSTER, Vector3(15.92, 1.7, z + 3.0), -PI / 2)
	# glass in the south wall
	for x in [2.5, 13.5]:
		var g := GlassPane.create(2.4, 1.8)
		g.position = Vector3(x, 1.7, 11.95)
		add_child(g)
	# people
	var guard: Person = _lv._person(self, "guard", Person.Mode.STAND, "stand", Vector3(11.5, 0, 10.4), PI * 0.8, _lv._rng)  # security
	guard.add_tag("SECURITY", Color(1.0, 0.9, 0.35))
	Quest.guard = guard
	guard.killed.connect(Quest.guard_killed)
	_lv._person(self, "business", Person.Mode.STAND, "talk", Vector3(9.8, 0, 3.0), PI / 2 + 0.2, _lv._rng)
	_lv._person(self, "programmer", Person.Mode.STAND, "talk", Vector3(10.8, 0, 3.2), -PI / 2 - 0.1, _lv._rng)


# --- corridor ---------------------------------------------------------------------------------------

func _corridor() -> void:
	_light(Vector3(-7, HG - 0.5, 6.0), 10.0, [Vector3(-3, HG - 0.025, 6), Vector3(-7, HG - 0.025, 6), Vector3(-11, HG - 0.025, 6)])
	_item(Destructible.Kind.EXTINGUISHER, Vector3(-1.5, 0.75, 7.4), PI)
	_item(Destructible.Kind.BIN, Vector3(-8.6, 0, 7.2))
	_item(Destructible.Kind.PLANT, Vector3(-13.2, 0, 7.0), 1.0)
	_item(Destructible.Kind.POSTER, Vector3(-9.0, 1.6, 4.4), 0.0)


# --- canteen ----------------------------------------------------------------------------------------

func _canteen() -> void:
	_light(Vector3(-6, HG - 0.5, 0.0), 10.0, [Vector3(-9, HG - 0.025, -1), Vector3(-3, HG - 0.025, -1), Vector3(-9, HG - 0.025, 3), Vector3(-3, HG - 0.025, 3)])
	# the serving counter along the north wall
	for i in 4:
		_item(Destructible.Kind.COUNTER, Vector3(-10.4 + i * 1.62, 0, -3.3))
	_item(Destructible.Kind.COFFEE, Vector3(-10.4, 0.96, -3.3))
	_item(Destructible.Kind.COFFEE, Vector3(-8.8, 0.96, -3.3))
	_item(Destructible.Kind.FRIDGE, Vector3(-3.6, 0, -3.5))
	_item(Destructible.Kind.FRIDGE, Vector3(-2.8, 0, -3.5))
	_item(Destructible.Kind.VENDING, Vector3(-11.4, 0, 1.6), PI / 2)
	_lv._person(self, "business", Person.Mode.STAND, "stand", Vector3(-9.6, 0, -2.4), PI, _lv._rng)  # at the coffee machine
	# tables with chairs; some seats are taken
	var spots := [Vector3(-8.5, 0, 0.0), Vector3(-4.2, 0, 0.0), Vector3(-2.6, 0, 2.6)]  # the lane in front of the door (x -6.5..-5.5) stays free
	for sp in spots:
		var t := Desk.create(1.6, 0.9, 0, false)
		t.position = sp
		add_child(t)
		for sx in [-0.45, 0.45]:
			for side in [1, -1]:
				var chair := Destructible.create(Destructible.Kind.CHAIR)
				var yaw: float = (0.0 if side == 1 else PI) + _lv._rng.randf_range(-0.2, 0.2)
				var cpos: Vector3 = sp + Vector3(sx, 0, side * 0.85)
				_lv._place(self, chair, cpos, yaw)
				_lv._seats.append({"parent": self, "chair": chair, "pos": cpos, "yaw": yaw, "pose": "sit_idle", "pod": Vector3(999, 0, 999), "chance": 0.4})
		var mug := Destructible.create(Destructible.Kind.MUG)
		_lv._place(self, mug, sp + Vector3(0.2, 0.74, 0.1))
		t.items.append(mug)
		var papers := Destructible.create(Destructible.Kind.PAPERS)
		_lv._place(self, papers, sp + Vector3(-0.4, 0.74, -0.1))
		t.items.append(papers)
	for p in [Vector3(-1.0, 0, 3.8), Vector3(-11.3, 0, -3.4)]:
		_item(Destructible.Kind.BIN, p)
	_item(Destructible.Kind.PLANT, Vector3(-0.8, 0, -3.2), 0.5)
	_item(Destructible.Kind.CLOCK, Vector3(-6.0, 2.6, -3.9))
	_item(Destructible.Kind.EXTINGUISHER, Vector3(-11.9, 0.75, 3.6), PI / 2)
	_item(Destructible.Kind.POSTER, Vector3(-11.92, 1.7, -1.0), PI / 2)


# --- toilets ----------------------------------------------------------------------------------------

func _toilets() -> void:
	_light(Vector3(-5, HG - 0.5, 10.2), 8.0, [Vector3(-7, HG - 0.025, 9.5), Vector3(-3, HG - 0.025, 10)])
	for x in [-2.0, -3.1]:  # urinals on the north wall
		_item(Destructible.Kind.URINAL, Vector3(x, 0, 7.62))
	# sinks with mirrors on the east wall
	for z in [9.2, 10.5]:
		_item(Destructible.Kind.SINK, Vector3(-0.55, 0, z), -PI / 2)
		var mirror := GlassPane.create(0.9, 0.9)
		mirror.position = Vector3(-0.13, 1.55, z)
		mirror.rotation.y = -PI / 2
		add_child(mirror)
	# three stalls along the south wall, each with a toilet, side panels and a little door
	for i in 4:
		_item(Destructible.Kind.STALL, Vector3(-9.6 + i, 0, 12.0), PI / 2)
	for i in 3:
		_item(Destructible.Kind.TOILET, Vector3(-9.1 + i, 0, 12.55), PI)  # tank against the south wall, bowl faces the stall door
		var stall_door := Door.create(0.9, 1.75, false, true, Color(0.78, 0.82, 0.84))
		stall_door.position = Vector3(-9.55 + i, 0, 11.45)
		add_child(stall_door)
		doors.append(stall_door)
	_item(Destructible.Kind.BIN, Vector3(-1.0, 0, 12.4))
	_item(Destructible.Kind.CLOCK, Vector3(-5.0, 2.5, 12.9), PI)
	_lv._person(self, "business", Person.Mode.STAND, "talk", Vector3(-1.5, 0, 9.9), PI / 2, _lv._rng)


# --- janitor and office -----------------------------------------------------------------------------

func _janitor() -> void:
	_light(Vector3(-11.8, HG - 0.5, 9.0), 5.0, [Vector3(-11.8, HG - 0.025, 9.0)])
	_item(Destructible.Kind.SINK, Vector3(-13.3, 0, 9.0), PI / 2)
	_item(Destructible.Kind.BIN, Vector3(-12.0, 0, 10.2))
	_item(Destructible.Kind.BIN, Vector3(-10.8, 0, 10.2))
	_item(Destructible.Kind.EXTINGUISHER, Vector3(-10.1, 0.75, 8.2), -PI / 2)


func _office() -> void:
	_light(Vector3(-16.5, HG - 0.5, 5.5), 7.0, [Vector3(-17, HG - 0.025, 4), Vector3(-17, HG - 0.025, 7.5)])
	_lv._workstation(Vector3(-17.0, 0, 3.4), 0.0, self)
	_item(Destructible.Kind.PLANT, Vector3(-18.4, 0, 8.3), 2.0)
	_item(Destructible.Kind.BIN, Vector3(-15.0, 0, 8.4))
	_item(Destructible.Kind.CLOCK, Vector3(-18.92, 2.4, 6.0), PI / 2)
	_item(Destructible.Kind.POSTER, Vector3(-16.5, 1.7, 8.92), PI)
