extends Node
## Grenade test: key 0, throwing, fuse, and the blast tears apart props, people, desks and glass.
##   SHOT_DIR=/some/dir godot --path . res://tests/explosion.tscn

var _failures := 0
var _out := ""


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)


func _live_within(group: String, origin: Vector3, r: float) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group(group):
		if n is Node3D and (n as Node3D).global_position.distance_to(origin) < r and not n.is_queued_for_deletion():
			if n is Person and (n as Person).dead:
				continue
			out.append(n)
	return out


func _run() -> void:
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	seed(11)
	var level: Node3D = load("res://scenes/levels/level_01.tscn").instantiate()
	level.armed_at_start = true
	add_child(level)
	await _wait(1.0)
	var player: Player = level.get_node("Player")
	var weapons: Weapons = player.get_node("Head/Camera3D/Weapons")

	# --- selecting and throwing
	_key(KEY_0)
	await _wait(0.5)
	_check(weapons.current() is GrenadeWeapon, "key 0 selects the grenade")
	var nade: GrenadeWeapon = weapons.current()
	_check(nade.ammo_text() == "GRENADES  5", "5 grenades to start with (%s)" % nade.ammo_text())
	player.global_position = Vector3(0, 0.05, 11.5)
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3(0.12, 0, 0)
	await _wait(0.3)
	var count0 := Explosion.count
	nade._cooldown = 0.0
	_check(nade.fire(), "the grenade can be thrown")
	await _wait(0.6)
	var live := level.get_tree().current_scene.find_children("*", "GrenadeProjectile", true, false)
	_check(live.size() == 1 and nade.reserve == 4, "a live grenade is flying (%d left)" % nade.reserve)
	var thrown_from: Vector3 = (live[0] as Node3D).global_position
	await _wait(2.6)
	_check(Explosion.count == count0 + 1 and level.find_children("*", "GrenadeProjectile", true, false).is_empty(), "it explodes after the fuse")
	_check(Explosion.last_origin.distance_to(Vector3(0, 0, 11.5)) > 3.0, "and was thrown a good distance (%.1f m)" % Explosion.last_origin.distance_to(Vector3(0, 0, 11.5)))

	# --- a blast in the middle of the workstations
	var origin := Vector3(2.0, 0.6, 2.8)
	var props0 := _live_within("destructible", origin, 4.0).filter(func(n): return not (n is Desk))
	var desks0 := _live_within("destructible", origin, 4.0).filter(func(n): return n is Desk)
	var people0 := _live_within("people", origin, 4.0)
	var ragdolls0 := get_tree().get_nodes_in_group("ragdoll").size()
	var joints0 := get_tree().get_nodes_in_group("ragdoll_joint").size()
	print("   in a 4 m radius: %d props, %d desks, %d people" % [props0.size(), desks0.size(), people0.size()])
	player.global_position = Vector3(2.0, 0.05, 9.5)
	player.look_at(Vector3(2.0, 0.05, 2.8))
	player.head.rotation.x = 0.0
	var t0 := Time.get_ticks_msec()
	Explosion.detonate(level, origin)
	await _wait(0.25)
	await _shot("40_blast")
	await _wait(3.5)
	await _shot("41_after_blast")
	var props_left := props0.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	var desks_up := desks0.filter(func(n): return is_instance_valid(n) and not n.toppled)
	var people_left := people0.filter(func(n): return is_instance_valid(n) and not n.dead)
	_check(props0.size() >= 15 and props_left.size() <= props0.size() * 0.1, "the blast destroys the equipment around it (%d of %d left)" % [props_left.size(), props0.size()])
	_check(desks0.size() >= 3 and desks_up.is_empty(), "every desk in range is thrown over (%d)" % desks0.size())
	_check(people0.size() >= 2 and people_left.is_empty(), "and the people are torn apart (%d)" % people0.size())
	var new_bodies := get_tree().get_nodes_in_group("ragdoll").size() - ragdolls0
	_check(new_bodies >= people0.size() * 11 and get_tree().get_nodes_in_group("ragdoll_joint").size() == joints0, "each body flew apart into 11 separate pieces (%d, no joints)" % new_bodies)
	_check(Time.get_ticks_msec() - t0 < 16000, "the whole thing took %d ms" % (Time.get_ticks_msec() - t0))

	# --- glass bursts and a table goes over
	var gl0 := _live_within("destructible", Vector3(13.0, 1.5, 8.5), 6.0).filter(func(n): return n is GlassPane)
	var tbl0 := _live_within("destructible", Vector3(16.5, 0.5, 9.0), 2.0).filter(func(n): return n is Desk)
	Explosion.detonate(level, Vector3(15.0, 0.8, 9.5))
	await _wait(3.0)
	var gl_left := gl0.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	_check(gl0.size() >= 1 and gl_left.is_empty(), "meeting-room glass is blown out (%d panes)" % gl0.size())
	_check(tbl0.size() == 1 and tbl0[0].toppled, "and the conference table is thrown over")

	# --- walls stop the blast: the south-west corner past the wall stays untouched
	var behind := _live_within("destructible", Vector3(-17.5, 1.0, 6.0), 6.0)
	var bin_before := behind.size()
	Explosion.detonate(level, Vector3(-17.5, 0.8, 18.0))  # outside the building
	await _wait(1.5)
	var after := _live_within("destructible", Vector3(-17.5, 1.0, 6.0), 6.0)
	_check(after.size() == bin_before, "walls stop the blast: nothing inside was hurt by one outside (%d -> %d)" % [bin_before, after.size()])

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
