extends Node
## Ammo and reloading: real magazine sizes, R to reload, shell-by-shell shotgun.
##   godot --path . res://tests/weapons.tscn

var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)


func _run() -> void:
	var level: Node3D = load("res://scenes/levels/level_01.tscn").instantiate()
	level.armed_at_start = true
	level.spawn_people = false
	add_child(level)
	await _wait(0.6)
	var player: Player = level.get_node("Player")
	var weapons: Weapons = player.get_node("Head/Camera3D/Weapons")
	var pistol: Pistol = weapons.get_node("Pistol")
	var shotgun: Shotgun = weapons.get_node("Shotgun")
	player.global_position = Vector3(0, 0.05, 11.5)
	weapons.force_aim = true  # fire at the far wall, nothing to hit nearby

	_check(pistol.mag_size == 17, "pistol magazine holds 17 rounds (Glock 17)")
	_check(shotgun.mag_size == 8, "shotgun tube holds 8 shells (Mossberg 590)")
	_check(pistol.ammo == 17 and pistol.reserve == 85, "pistol starts loaded with 5 spare magazines (%d / %d)" % [pistol.ammo, pistol.reserve])

	weapons.select(0)
	await _wait(0.4)
	for i in 17:
		pistol._cooldown = 0.0
		pistol.fire()
	_check(pistol.ammo == 0, "17 shots empty the magazine")
	pistol._cooldown = 0.0
	var fired := pistol.fire()
	_check(not fired and pistol.reloading, "an empty pistol just clicks and starts reloading")
	await _wait(0.5)
	_check(pistol.reloading and pistol.ammo_text() == "RELOADING", "reloading takes time (HUD shows RELOADING)")
	var fired_during := pistol.fire()
	_check(not fired_during, "you can't fire while the magazine is being swapped")
	await _wait(1.8)
	_check(not pistol.reloading and pistol.ammo == 17 and pistol.reserve == 68, "reload done: 17 rounds, 68 in reserve (%d / %d)" % [pistol.ammo, pistol.reserve])

	# R key on a half-empty magazine
	for i in 5:
		pistol._cooldown = 0.0
		pistol.fire()
	_key(KEY_R)
	await _wait(0.3)
	_check(pistol.reloading, "pressing R starts a reload")
	await _wait(2.0)
	_check(pistol.ammo == 17 and pistol.reserve == 63, "and tops the magazine up (%d / %d)" % [pistol.ammo, pistol.reserve])
	pistol.start_reload()
	_check(not pistol.reloading, "a full magazine doesn't reload")

	# shotgun: shell by shell, can be interrupted by firing
	weapons.select(1)
	await _wait(0.6)
	for i in 8:
		shotgun._cooldown = 0.0
		shotgun.fire()
	_check(shotgun.ammo == 0, "8 blasts empty the shotgun")
	_key(KEY_R)
	await _wait(1.5)
	_check(shotgun.reloading and shotgun.ammo >= 2 and shotgun.ammo <= 3, "shells go in one at a time (%d loaded after 1.5 s)" % shotgun.ammo)
	var before := shotgun.ammo
	shotgun._cooldown = 0.0
	var fired_mid := shotgun.fire()
	_check(fired_mid and not shotgun.reloading and shotgun.ammo == before - 1, "a loaded shell can be fired mid-reload, which stops the reload")
	_key(KEY_R)
	await _wait(6.0)
	_check(shotgun.ammo == 8 and not shotgun.reloading, "reloading goes on until the tube is full (%d)" % shotgun.ammo)
	_check(shotgun.reserve >= 20 and shotgun.reserve < 32, "reserve shells were used up accordingly (%d)" % shotgun.reserve)

	# running dry for good
	shotgun.reserve = 0
	shotgun.ammo = 1
	shotgun._cooldown = 0.0
	shotgun.fire()
	shotgun._cooldown = 0.0
	_check(not shotgun.fire() and shotgun.ammo_text() == "EMPTY", "no shells left: EMPTY")

	# switching weapons cancels a reload
	weapons.select(0)
	pistol.ammo = 3
	pistol.start_reload()
	weapons.select(1)
	_check(not pistol.reloading, "switching weapons cancels a reload")

	# aiming down the sights slows you to a walk
	weapons.select(0)
	var speeds := []
	for aimed in [true, false]:
		player.global_position = Vector3(0, 0.05, 11.5)
		player.rotation = Vector3.ZERO
		player.velocity = Vector3.ZERO
		weapons.force_aim = aimed
		await _wait(0.5)
		Input.action_press("move_forward")
		await _wait(0.7)
		speeds.append(Vector2(player.velocity.x, player.velocity.z).length())
		Input.action_release("move_forward")
		await _wait(0.2)
	_check(speeds[0] > 2.2 and speeds[0] < 3.6, "aiming: walking pace (%.1f m/s)" % speeds[0])
	_check(speeds[1] > 6.0, "not aiming: running pace (%.1f m/s)" % speeds[1])

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
