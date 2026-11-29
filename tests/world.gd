extends Node
## The building: lobby, corridor, canteen, toilets, doors, lifts and everything you can use with E.
##   SHOT_DIR=/some/dir godot --path . res://tests/world.tscn

var _failures := 0
var _out := ""
var _level: Node3D
var _player: Player
var _ground: GroundFloor


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _g(v: Vector3) -> Vector3:
	return _ground.to_global(v)


func _stand(pos: Vector3, look_at: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.05, pos.z)
	_player.velocity = Vector3.ZERO
	var eye := _player.global_position + Vector3(0, 1.55, 0)
	_player.look_at(Vector3(look_at.x, _player.global_position.y, look_at.z))
	_player.head.rotation.x = atan2(look_at.y - eye.y, Vector2(look_at.x - eye.x, look_at.z - eye.z).length())


func _look() -> void:
	_player._update_interaction()


func _kinds(k: Destructible.Kind) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("destructible"):
		var d := n as Destructible
		if d != null and d.kind == k and d.global_position.x > 100.0:
			out.append(d)
	return out


func _run() -> void:
	seed(3)
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	var t0 := Time.get_ticks_msec()
	_level = load("res://scenes/levels/level_01.tscn").instantiate()
	_level.armed_at_start = true
	add_child(_level)
	await _frames(10)
	print("level load + 10 frames: %d ms" % (Time.get_ticks_msec() - t0))
	_player = _level.get_node("Player")
	_ground = _level.ground
	var weapons: Weapons = _player.get_node("Head/Camera3D/Weapons")
	weapons.infinite_ammo = true
	weapons.force_aim = false  # aiming slows you to a walk; the walking checks below need the normal pace
	var pistol: Pistol = weapons.get_node("Pistol")

	# --- the building exists and you start in the lobby
	_check(_player.global_position.x > 130.0 and _player.global_position.z > 8.0, "you start in the lobby (%s)" % _player.global_position)
	_check(_kinds(Destructible.Kind.TOILET).size() == 3 and _kinds(Destructible.Kind.URINAL).size() == 2 and _kinds(Destructible.Kind.SINK).size() >= 3, "toilets: 3 stalls, 2 urinals, sinks")
	_check(_kinds(Destructible.Kind.SOFA).size() == 2 and _kinds(Destructible.Kind.COUNTER).size() >= 6 and _kinds(Destructible.Kind.VENDING).size() >= 2, "lobby sofas, reception and canteen counters, vending machines")
	_check(_ground.elevators.size() == 2 and _level.elevators.size() == 4, "two lifts on each floor")
	await _shot("50_lobby")

	# --- walk from the entrance to the lifts, and from the lobby into the corridor
	_player.global_position = _g(Vector3(8.0, 0.05, 10.2))
	_player.rotation = Vector3.ZERO
	await _wait(0.3)
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	_check(_player.global_position.z < _g(Vector3(0, 0, 4.0)).z, "the lobby is open from the entrance to the lifts (z = %.1f)" % (_player.global_position.z - _g(Vector3.ZERO).z))
	_stand(_g(Vector3(9.0, 0, 6.0)), _g(Vector3(-4, 1.5, 6.0)))
	await _wait(0.3)
	Input.action_press("move_forward")
	await _wait(1.8)
	Input.action_release("move_forward")
	_check(_player.global_position.x < _g(Vector3(0, 0, 0)).x - 1.0, "and from the lobby into the corridor (x = %.1f)" % (_player.global_position.x - _g(Vector3.ZERO).x))

	# --- doors: look, E opens, E closes, walk through
	var canteen_door: Door = _ground.doors[0]
	_stand(_g(Vector3(-6.0, 0, 6.2)), _g(Vector3(-6.0, 1.2, 4.5)))
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] OPEN DOOR", "looking at a door shows its prompt (%s)" % _player._prompt)
	_player.interact()
	await _wait(0.8)
	_check(canteen_door.is_open and absf(canteen_door.rotation.y) > 1.2, "E opens the door (swung %.0f deg)" % rad_to_deg(canteen_door.rotation.y))
	_stand(_g(Vector3(-6.0, 0, 6.4)), _g(Vector3(-6.0, 1.2, 1.0)))
	await _wait(0.2)
	Input.action_press("move_forward")
	await _wait(1.3)
	Input.action_release("move_forward")
	_check(_player.global_position.z < _g(Vector3(0, 0, 3.8)).z, "and you can walk through it into the canteen (z = %.1f)" % (_player.global_position.z - _g(Vector3.ZERO).z))
	await _shot("51_canteen")
	var leaf: Vector3 = canteen_door._leaf.global_position
	_stand(leaf + Vector3(0.9, 0, 0), leaf)
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] CLOSE DOOR", "the open door can be closed again (%s)" % _player._prompt)
	_player.interact()
	await _wait(0.8)
	_check(not canteen_door.is_open, "E closes it")

	# --- a wooden door can be shot to splinters
	weapons.force_aim = true  # from here on only shooting
	var janitor: Door = _ground.doors[2]
	_stand(_g(Vector3(-12.5, 0, 6.2)), _g(Vector3(-12.0, 1.0, 7.5)))
	await _frames(3)
	var debris0 := get_tree().get_nodes_in_group("ragdoll").size()
	var shots := 0
	while not janitor.broken and shots < 30:
		pistol._cooldown = 0.0
		pistol.fire()
		await _wait(0.05)
		shots += 1
	_check(janitor.broken and shots >= 8, "a wooden door takes %d pistol shots to destroy" % shots)
	await _shot("52_door_gone")

	# --- the glass entrance doors
	var glass_door: Door = _ground.doors[4]
	_stand(_g(Vector3(7.2, 0, 10.4)), _g(Vector3(7.2, 1.3, 12.0)))
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] OPEN DOOR", "the glass door can be opened too")
	var gs := 0
	while not glass_door.broken and gs < 8:
		pistol._cooldown = 0.0
		pistol.fire()
		await _wait(0.05)
		gs += 1
	_check(glass_door.broken and gs == 3, "and shatters on the third shot (%d)" % gs)

	# --- toilets: flush, tap, mirror
	var toilet := _kinds(Destructible.Kind.TOILET)[0] as Destructible
	for tt in _kinds(Destructible.Kind.TOILET):  # the bowl must face the stall door (north), the tank the south wall
		_check((tt as Destructible).global_transform.basis.z.z < -0.9, "toilet at x=%.1f faces the stall door" % (tt as Destructible).global_position.x)
	_stand(toilet.global_position + Vector3(0, 0, -1.6), toilet.global_position)
	_ground.doors[6].interact(_player)  # open the first stall door (swings into the stall)
	await _wait(0.7)
	_stand(toilet.global_position + Vector3(0, 0, -0.95), toilet.global_position + Vector3(0, 0.4, 0))
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] FLUSH", "toilet prompt: %s" % _player._prompt)
	_player.interact()
	_check(toilet.flushes == 1, "E flushes the toilet")
	await _wait(0.5)
	await _shot("53b_toilet")
	var sink := _kinds(Destructible.Kind.SINK)[0] as Destructible
	_stand(sink.global_position + sink.global_transform.basis.z * 0.9, sink.global_position + Vector3(0, 0.95, 0))
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] TURN TAP ON", "sink prompt: %s" % _player._prompt)
	_player.interact()
	await _wait(0.4)
	_look()
	_check(sink._tap_on and _player._prompt == "[E] TURN TAP OFF", "E turns the tap on, water runs (%s)" % _player._prompt)
	await _shot("53_toilets")
	_player.interact()
	_check(not sink._tap_on, "E turns it off again")

	# --- vending machine and coffee
	var vend := _kinds(Destructible.Kind.VENDING)[0] as Destructible
	_stand(vend.global_position + vend.global_transform.basis.z * 1.4, vend.global_position + Vector3(0, 1.1, 0))
	await _frames(3)
	_look()
	var cans0 := get_tree().get_nodes_in_group("ragdoll").size()
	var d0 := 0
	for c in get_tree().current_scene.get_children():
		d0 += 1 if c is Debris else 0
	_check(_player._prompt == "[E] BUY A DRINK", "vending machine prompt: %s" % _player._prompt)
	_player.interact()
	await _frames(2)
	var d1 := 0
	for c in get_tree().current_scene.get_children():
		d1 += 1 if c is Debris else 0
	_check(d1 == d0 + 1 and vend._stock == 7, "a can drops out of the machine (%d left)" % vend._stock)
	var coffee := _kinds(Destructible.Kind.COFFEE)[0] as Destructible
	_stand(coffee.global_position + Vector3(0, 0.5, 1.0), coffee.global_position + Vector3(0, 0.3, 0))
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] MAKE COFFEE", "coffee machine prompt: %s" % _player._prompt)

	# --- a burst pipe: shoot the other toilet
	var t2 := _kinds(Destructible.Kind.TOILET)[1] as Destructible
	t2.take_damage(100, t2.global_position + Vector3(0, 0.4, 0.1), Vector3.UP)
	await _frames(3)
	var jets := 0
	for c in get_tree().current_scene.find_children("*", "CPUParticles3D", true, false):
		jets += 1 if (c as CPUParticles3D).amount == 90 and (c as CPUParticles3D).emitting else 0
	_check(jets >= 1, "a smashed toilet gushes water (%d jets)" % jets)

	# --- establishing shots of the new rooms
	_stand(_g(Vector3(-1.0, 0, 6.0)), _g(Vector3(-13.0, 1.6, 6.0)))
	await _wait(0.2)
	await _shot("57_corridor")
	_stand(_g(Vector3(-1.5, 0, 3.8)), _g(Vector3(-8.0, 1.0, -1.5)))
	await _wait(0.2)
	await _shot("58_canteen_wide")
	_stand(_g(Vector3(-1.2, 0, 8.2)), _g(Vector3(-8.0, 1.0, 11.5)))
	await _wait(0.2)
	await _shot("59_toilets_wide")
	_stand(_g(Vector3(12.0, 0, 11.0)), _g(Vector3(5.0, 1.5, 1.0)))
	await _wait(0.2)
	await _shot("60_lobby_wide")

	# --- the lifts: call, ride up, ride down
	var lift: Elevator = _ground.elevators[0]
	var call: Interactable = null
	for c in lift.get_children():
		if c is Interactable and (c as Interactable).prompt.contains("CALL"):
			call = c
	_stand(_g(Vector3(6.0, 0, 2.0)), call.global_position)
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] CALL ELEVATOR", "lift call button: %s" % _player._prompt)
	_player.interact()
	await _wait(0.6)
	_check(not lift.is_open, "without the access card the lift refuses (ACCESS DENIED)")
	Quest.give_card()
	_player.interact()
	await _wait(1.3)
	_check(lift.is_open, "the lift doors open")
	await _shot("54_lift_open")
	_player.global_position = lift.cab_position()
	_player.rotation.y = lift.global_rotation.y + PI
	var panel: Interactable = lift._panel_node
	_stand(lift.cab_position(), panel.global_position)
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] GO TO OPEN SPACE", "inside the cab the panel says where it goes (%s)" % _player._prompt)
	_player.interact()
	await _wait(1.2)
	_check(not lift.is_open, "the doors close")
	await _wait(5.5)
	var up: Elevator = lift.partner
	_check(_player.global_position.x < 50.0 and _player.global_position.distance_to(up.cab_position()) < 0.5, "you arrive in the lift on the open-space floor (%s)" % _player.global_position)
	_check(up.is_open, "and its doors open")
	await _shot("55_upstairs_lift")
	_player.global_position = _player.global_position + up.global_transform.basis.z * 2.5
	await _wait(0.4)
	_stand(Vector3(0.0, 0, 11.0), Vector3(0.0, 1.5, 6.0))
	await _wait(0.2)
	await _shot("56_open_space_from_lifts")
	# and back down
	_player.global_position = up.cab_position()
	_stand(up.cab_position(), up._panel_node.global_position)
	await _frames(3)
	_look()
	_check(_player._prompt == "[E] GO TO LOBBY", "the upstairs panel offers the lobby (%s)" % _player._prompt)
	_player.interact()
	await _wait(7.5)
	_check(_player.global_position.x > 100.0 and _player.global_position.distance_to(lift.cab_position()) < 0.5, "and takes you back down")

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
