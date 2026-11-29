class_name Elevator
extends Node3D
## One lift door + cab. The doors sit in a wall (origin on the wall's centre line, doors face +Z, the cab is
## behind them on -Z). The outside call button (E) opens the doors, the panel inside sends you to the partner
## elevator on the other floor: doors close, short shaky ride in the dark, doors open upstairs.

const CAB_DEPTH := 2.3
const CAB_WIDTH := 1.9
const CAB_HEIGHT := 2.5
const DOOR_W := 1.4

var partner: Elevator
var floor_name := "LOBBY"
var is_open := false
var busy := false

var _slabs: Array[StaticBody3D] = []
var _panel_node: Interactable
var _tween: Tween


static func create(p_floor: String) -> Elevator:
	var e := Elevator.new()
	e.floor_name = p_floor
	e._build()
	return e


func _build() -> void:
	var steel := Mats.solid(Color(0.66, 0.68, 0.72))
	var trim := Mats.solid(Color(0.78, 0.79, 0.82))
	var inner := Mats.solid(Color(0.58, 0.46, 0.32))
	var dark := Mats.solid(Color(0.15, 0.15, 0.17))
	var glow := Mats.emissive(Color(1.0, 0.95, 0.8), 1.2)
	# sliding doors
	for sx in [-1.0, 1.0]:
		var slab := StaticBody3D.new()
		slab.collision_layer = 1
		slab.position = Vector3(sx * DOOR_W / 4.0, 1.1, 0)
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.rbox(Vector3(DOOR_W / 2.0, 2.2, 0.06), 0.006, 1)
		mi.material_override = steel
		slab.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(DOOR_W / 2.0, 2.2, 0.06)
		cs.shape = bs
		slab.add_child(cs)
		add_child(slab)
		_slabs.append(slab)
	# frame and floor indicator on the outside
	var frame: Array = [
		Shapes.pbox(Vector3(0, 2.32, 0.1), Vector3(DOOR_W + 0.34, 0.2, 0.08), trim, 0.01),
		Shapes.pbox(Vector3(-DOOR_W / 2.0 - 0.08, 1.2, 0.1), Vector3(0.16, 2.4, 0.08), trim, 0.01),
		Shapes.pbox(Vector3(DOOR_W / 2.0 + 0.08, 1.2, 0.1), Vector3(0.16, 2.4, 0.08), trim, 0.01),
		Shapes.pbox(Vector3(0, 2.62, 0.1), Vector3(0.42, 0.18, 0.05), dark, 0.006),
	]
	var fm := MeshInstance3D.new()
	fm.mesh = Shapes.merge(frame)
	add_child(fm)
	var sign3d := Label3D.new()
	sign3d.text = floor_name
	sign3d.font = Ui.font()
	sign3d.font_size = 28
	sign3d.pixel_size = 0.0034
	sign3d.modulate = Color(1.0, 0.6, 0.15)
	sign3d.shaded = false
	sign3d.position = Vector3(0, 2.62, 0.13)
	add_child(sign3d)
	# the call button
	var call := Interactable.create(Vector3(0.1, 0.18, 0.05), "[E] CALL ELEVATOR", _on_call, Mats.solid(Color(0.8, 0.8, 0.84)))
	call.position = Vector3(DOOR_W / 2.0 + 0.32, 1.1, 0.125)  # sticks out of the wall (which is 0.2 thick)
	add_child(call)
	var led := MeshInstance3D.new()
	led.mesh = Shapes.sphere(0.012, 8)
	led.material_override = Mats.emissive(Color(1.0, 0.7, 0.2), 2.0)
	led.position = Vector3(0, 0.03, 0.03)
	call.add_child(led)

	# the cab behind the doors (own floor, walls, ceiling, light)
	var z0 := -CAB_DEPTH / 2.0
	Build.box(self, Vector3(0, -0.04, z0), Vector3(CAB_WIDTH, 0.08, CAB_DEPTH), Mats.solid(Color(0.30, 0.30, 0.33)))
	Build.box(self, Vector3(0, CAB_HEIGHT + 0.04, z0), Vector3(CAB_WIDTH, 0.08, CAB_DEPTH), steel)
	Build.box(self, Vector3(-CAB_WIDTH / 2.0, CAB_HEIGHT / 2.0, z0), Vector3(0.08, CAB_HEIGHT, CAB_DEPTH), inner)
	Build.box(self, Vector3(CAB_WIDTH / 2.0, CAB_HEIGHT / 2.0, z0), Vector3(0.08, CAB_HEIGHT, CAB_DEPTH), inner)
	Build.box(self, Vector3(0, CAB_HEIGHT / 2.0, -CAB_DEPTH), Vector3(CAB_WIDTH, CAB_HEIGHT, 0.08), inner)
	var lamp := MeshInstance3D.new()
	lamp.mesh = Shapes.rbox(Vector3(0.9, 0.02, 0.9), 0.005, 1)
	lamp.material_override = glow
	lamp.position = Vector3(0, CAB_HEIGHT - 0.02, z0)
	add_child(lamp)
	var light := OmniLight3D.new()
	light.position = Vector3(0, CAB_HEIGHT - 0.3, z0)
	light.omni_range = 4.0
	light.light_energy = 0.9
	add_child(light)
	var rail := MeshInstance3D.new()  # handrail on the back wall
	rail.mesh = Shapes.rbox(Vector3(1.2, 0.04, 0.05), 0.01, 1)
	rail.material_override = Mats.solid(Color(0.7, 0.7, 0.74))
	rail.position = Vector3(0, 0.95, -CAB_DEPTH + 0.08)
	add_child(rail)
	var where := Label3D.new()
	where.text = floor_name
	where.font = Ui.font()
	where.font_size = 40
	where.pixel_size = 0.004
	where.modulate = Color(1.0, 0.6, 0.15)
	where.shaded = false
	where.position = Vector3(0, 2.1, -CAB_DEPTH + 0.05)
	add_child(where)
	# the panel on the right wall
	var panel := Interactable.create(Vector3(0.05, 0.34, 0.18), "[E] PRESS BUTTON", _on_panel, Mats.solid(Color(0.75, 0.76, 0.8)))
	panel.position = Vector3(CAB_WIDTH / 2.0 - 0.06, 1.2, -0.8)
	add_child(panel)
	_panel_node = panel
	var btn := MeshInstance3D.new()
	btn.mesh = Shapes.cyl(0.022, 0.012, 10)
	btn.material_override = Mats.emissive(Color(1.0, 0.85, 0.4), 1.6)
	btn.rotation = Vector3(0, 0, PI / 2)
	btn.position = Vector3(-0.03, 0.06, 0)
	panel.add_child(btn)


## Called once both lifts exist: the panel says where it goes.
func link(other: Elevator) -> void:
	partner = other
	_panel_node.prompt = "[E] GO TO " + other.floor_name


func _on_call(_player: Node) -> void:
	if busy:
		return
	if not Quest.has_card:  # the lifts need the access card from the guard
		Sfx.play_3d(get_tree().current_scene, Sfx.denied(), to_global(Vector3(1.0, 1.1, 0.2)), -2.0)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null:
			hud.toast("ACCESS DENIED - YOU NEED AN ACCESS CARD", 3.0)
		return
	if not is_open:
		open_doors()


func _on_panel(player: Node) -> void:
	ride(player)


func _slide(open: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var target := sx * (DOOR_W / 4.0 + (DOOR_W / 2.0 + 0.02 if open else 0.0))
		_tween.tween_property(_slabs[i], "position:x", target, 0.9).set_trans(Tween.TRANS_SINE)
	Sfx.play_3d(get_tree().current_scene, Sfx.door(), to_global(Vector3(0, 1.0, 0)), -6.0, 1.3)


func open_doors() -> void:
	if is_open:
		return
	is_open = true
	_slide(true)
	Sfx.play_3d(get_tree().current_scene, Sfx.ding(), to_global(Vector3(0, 2.4, 0)), -4.0)


func close_doors() -> void:
	if not is_open:
		return
	is_open = false
	_slide(false)


func cab_position() -> Vector3:
	return to_global(Vector3(0, 0.05, -CAB_DEPTH / 2.0))


## Doors close, a shaky ride in the dark, doors open on the other floor.
func ride(player: Node) -> void:
	if busy or partner == null or partner.busy:
		return
	busy = true
	partner.busy = true
	var p := player as Player
	var hud := get_tree().get_first_node_in_group("hud")
	close_doors()
	await get_tree().create_timer(1.0).timeout
	if hud != null:
		hud.fade_to(1.0, 0.5)
	Sfx.play_2d(p, Sfx.rumble(), -4.0)
	p.shake(0.5)
	await get_tree().create_timer(0.6).timeout
	p.global_position = partner.cab_position()
	p.velocity = Vector3.ZERO
	p.rotation.y = partner.global_rotation.y + PI  # face the doors
	p.head.rotation.x = 0.0
	for k in 6:  # rumble a while longer
		p.shake(0.4)
		await get_tree().create_timer(0.3).timeout
	partner.open_doors()
	if hud != null:
		hud.fade_to(0.0, 0.6)
	await get_tree().create_timer(0.8).timeout
	busy = false
	partner.busy = false
