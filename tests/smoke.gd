extends Node
## Automated smoke test for level 1. Run (needs a display, e.g. xvfb on CI):
##   SHOT_DIR=/some/dir godot --path . res://tests/smoke.tscn
## Exit code 0 = all checks passed.

var _out := ""
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _aim_at(player: Player, target: Vector3) -> void:
	var eye := player.global_position + Vector3(0, 1.55, 0)
	player.look_at(Vector3(target.x, player.global_position.y, target.z))
	var flat := Vector2(target.x - eye.x, target.z - eye.z).length()
	player.head.rotation.x = atan2(target.y - eye.y, flat)


func _run() -> void:
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	var level: Node3D = load("res://scenes/levels/level_01.tscn").instantiate()
	add_child(level)
	await _frames(10)

	var player: Player = level.get_node("Player")
	var pistol: Pistol = player.get_node("Head/Camera3D/Pistol")
	var props := get_tree().get_nodes_in_group("destructible")
	print("destructible props in level: ", props.size())
	_check(props.size() > 50, "level contains many destructible props")
	await _shot("01_spawn")

	# --- walking
	var z0 := player.global_position.z
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_check(player.global_position.z < z0 - 3.0, "player walks forward (z %.1f -> %.1f)" % [z0, player.global_position.z])

	# --- jumping
	await _wait(0.3)
	var y0 := player.global_position.y
	var max_y := y0
	Input.action_press("jump")
	for i in 40:
		await get_tree().physics_frame
		max_y = maxf(max_y, player.global_position.y)
	Input.action_release("jump")
	_check(max_y > y0 + 0.5, "player jumps (peak +%.2f m)" % (max_y - y0))
	await _wait(1.0)

	# --- shooting a wall leaves a bullet hole
	player.global_position = Vector3(0, 0.05, 11.5)
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	await _frames(3)
	pistol.fire()
	await _frames(2)
	_check(get_tree().get_nodes_in_group("bullet_hole").size() >= 1, "shot at the far wall leaves a bullet hole")

	# --- shooting a monitor until it is destroyed
	var target: Destructible = null
	var best := 1e9
	for p in props:
		var d := p as Destructible
		if d.kind == Destructible.Kind.MONITOR:
			var dist := d.global_position.distance_to(Vector3(2.8, 0.74, 5.25))
			if dist < best:
				best = dist
				target = d
	var screen := target.global_position + Vector3(0, 0.38, 0)
	var back := target.global_transform.basis.z
	player.global_position = Vector3(target.global_position.x + back.x * 3.5, 0.05, target.global_position.z + back.z * 3.5)
	_aim_at(player, screen)
	await _frames(3)
	await _shot("02_aiming_at_monitor")

	var start_health := target.health
	var tries := 0
	while is_instance_valid(target) and tries < 10:
		pistol.fire()
		await _wait(0.3)
		tries += 1
	_check(not is_instance_valid(target) or target.is_queued_for_deletion(), "monitor destroyed after %d shots (health was %d)" % [tries, start_health])
	_check(level._broken == 1, "HUD counter registered the destruction (%d)" % level._broken)
	var debris := 0
	for c in get_tree().current_scene.get_children():
		if c is Debris:
			debris += 1
	_check(debris > 0, "debris spawned (%d pieces)" % debris)
	await _shot("03_destroyed")

	# --- copier and phone take damage too
	for kind in [Destructible.Kind.COPIER, Destructible.Kind.PHONE, Destructible.Kind.COMPUTER]:
		for p in get_tree().get_nodes_in_group("destructible"):
			var d := p as Destructible
			if d.kind == kind:
				d.take_damage(100, d.global_position + Vector3(0, 0.3, 0), Vector3.UP)
				break
	await _frames(2)
	_check(level._broken == 4, "copier, phone and computer can be destroyed (%d total)" % level._broken)

	# --- walk to the copy corner for a screenshot
	player.global_position = Vector3(10.0, 0.05, -4.0)
	_aim_at(player, Vector3(16.0, 0.6, -11.0))
	await _frames(5)
	await _shot("04_copy_corner")

	# --- pause menu
	var pause: CanvasLayer = level.get_node("PauseMenu")
	pause.pause()
	await _frames(5)
	_check(get_tree().paused, "ESC menu pauses the game")
	var pos_paused := player.global_position
	Input.action_press("move_forward")
	await _wait(0.3)
	Input.action_release("move_forward")
	_check(player.global_position.is_equal_approx(pos_paused), "player frozen while paused")
	await _shot("05_pause_menu")
	pause.resume()
	await _frames(3)
	_check(not get_tree().paused, "RESUME unpauses the game")

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
