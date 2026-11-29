extends Node
## Automated smoke test for level 1. Run (needs a display, e.g. xvfb on CI):
##   SHOT_DIR=/some/dir godot --path . res://tests/smoke.tscn
## Exit code 0 = all checks passed.

var _out := ""
var _failures := 0
var _level: Node3D
var _player: Player
var _weapons: Weapons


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


func _aim_at(target: Vector3) -> void:
	var eye := _player.global_position + Vector3(0, 1.55, 0)
	_player.look_at(Vector3(target.x, _player.global_position.y, target.z))
	var flat := Vector2(target.x - eye.x, target.z - eye.z).length()
	_player.head.rotation.x = atan2(target.y - eye.y, flat)


func _stand(pos: Vector3, look_at: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.05, pos.z)
	_player.velocity = Vector3.ZERO
	_aim_at(look_at)


func _debris_count() -> int:
	var n := 0
	for c in get_tree().current_scene.get_children():
		if c is Debris:
			n += 1
	return n


func _find(kind: Destructible.Kind, near: Vector3, max_dist := 1.5) -> Destructible:
	var best: Destructible = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("destructible"):
		var d := n as Destructible
		if d != null and d.kind == kind:
			var dist := d.global_position.distance_to(near)
			if dist < best_d:
				best_d = dist
				best = d
	return best


## Frees everything breakable within r of a point except `keep` (test convenience: clear the line of fire).
func _clear_around(point: Vector3, r: float, keep: Node) -> void:
	for n in get_tree().get_nodes_in_group("destructible"):
		if n != keep and n is Node3D and (n as Node3D).global_position.distance_to(point) < r:
			n.queue_free()


## Fires until the target is gone; returns the number of shots/blasts.
func _shoot_until_gone(weapon: Weapon, target, max_shots: int, wait := 0.3) -> int:
	var shots := 0
	while is_instance_valid(target) and not target.is_queued_for_deletion() and shots < max_shots:
		weapon.fire()
		await _wait(wait)
		shots += 1
	return shots


func _gone(n) -> bool:
	return not is_instance_valid(n) or n.is_queued_for_deletion()


func _clouds() -> int:
	var n := 0
	for c in get_tree().current_scene.get_children():
		if c is CPUParticles3D and (c as CPUParticles3D).amount >= 30:
			n += 1
	return n


func _nearest(group_class: Variant, to: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := 1e9
	for n in get_tree().get_nodes_in_group("destructible"):
		if is_instance_of(n, group_class):
			var d := (n as Node3D).global_position.distance_to(to)
			if d < best_d:
				best_d = d
				best = n
	return best


func _run() -> void:
	seed(123)
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	var t0 := Time.get_ticks_msec()
	_level = load("res://scenes/levels/level_01.tscn").instantiate()
	_level.armed_at_start = true
	_level.spawn_people = false  # props are tested here; people have their own test (people.tscn)
	add_child(_level)
	await _frames(10)
	print("level load + 10 frames: %d ms" % (Time.get_ticks_msec() - t0))

	_player = _level.get_node("Player")
	_weapons = _player.get_node("Head/Camera3D/Weapons")
	var pistol: Pistol = _weapons.get_node("Pistol")
	var shotgun: Shotgun = _weapons.get_node("Shotgun")
	_weapons.force_aim = true  # most checks need bullets to go exactly where aimed
	_weapons.infinite_ammo = true
	var total := get_tree().get_nodes_in_group("destructible").size()
	print("destructible things in level: ", total)
	_check(total > 200, "level contains many destructible things (%d)" % total)
	await _shot("01_spawn")

	# --- walking and jumping (aiming would slow you to a walk, so not aimed here)
	_weapons.force_aim = false
	var z0 := _player.global_position.z
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_check(_player.global_position.z < z0 - 3.0, "player walks forward (z %.1f -> %.1f)" % [z0, _player.global_position.z])
	_check(_player.step_count >= 3, "running makes footstep sounds (%d steps)" % _player.step_count)
	_weapons.force_aim = true
	await _wait(0.3)
	var y0 := _player.global_position.y
	var max_y := y0
	Input.action_press("jump")
	for i in 40:
		await get_tree().physics_frame
		max_y = maxf(max_y, _player.global_position.y)
	Input.action_release("jump")
	_check(max_y > y0 + 0.5, "player jumps (peak +%.2f m)" % (max_y - y0))
	_check(_player.jump_count >= 1 and Sfx.jump() != null and Sfx.land() != null and Sfx.step(0) != null, "jumping plays a sound (%d jumps)" % _player.jump_count)
	await _wait(1.0)

	# --- pistol: wall leaves a bullet hole
	_stand(Vector3(0, 0, 11.5), Vector3(0, 1.55, -14.0))
	await _frames(3)
	pistol.fire()
	await _frames(2)
	_check(get_tree().get_nodes_in_group("bullet_hole").size() >= 1, "pistol shot at the far wall leaves a bullet hole")
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 100.0, 1)
	var expected: Vector3 = _player.get_world_3d().direct_space_state.intersect_ray(ray).position
	var worst := 0.0
	for c in get_tree().current_scene.get_children():
		if c is CPUParticles3D:
			worst = maxf(worst, (c as Node3D).global_position.distance_to(expected))
	_check(worst < 0.05, "sparks appear at the impact point, not at the map centre (off by %.2f m)" % worst)

	# --- accuracy: hip fire lands anywhere inside the crosshair circle, aimed fire goes exactly where you aim
	_stand(Vector3(0, 0, 11.5), Vector3(0, 1.55, -14.0))
	_weapons.select(0)
	await _wait(0.6)
	var base_fov: float = _weapons._base_fov
	_weapons.force_aim = true
	_weapons.infinite_ammo = true
	await _wait(0.5)
	_check(_weapons.aim_amount > 0.99, "right-mouse aim reaches full aim (%.2f)" % _weapons.aim_amount)
	_check(cam.fov < base_fov * 0.9, "aiming zooms in slightly (fov %.0f -> %.0f)" % [base_fov, cam.fov])
	_check(pistol.position.distance_to(pistol.ads_pos) < 0.01, "pistol glides to the screen centre while aiming")
	await _shot("11_ads_pistol")
	_check(_weapons.crosshair_radius(720.0) < 1.0, "no spread cone while aiming (radius %.1f px)" % _weapons.crosshair_radius(720.0))
	var worst_ads := 0.0
	var fwd := -cam.global_transform.basis.z
	for i in 20:
		pistol._cooldown = 0.0
		pistol.fire()
		worst_ads = maxf(worst_ads, rad_to_deg(acos(clampf(pistol.last_dir.dot(fwd), -1.0, 1.0))))
	_check(worst_ads < 0.01, "aimed pistol shots go exactly where aimed (worst %.3f deg)" % worst_ads)
	_weapons.force_aim = false
	await _wait(0.6)
	_check(cam.fov > base_fov * 0.99, "zoom returns when the button is released")
	pistol._bloom = 0.0
	var hip_cone := pistol.current_spread_deg()
	var cross_px := _weapons.crosshair_radius(720.0)
	await _shot("12_hip_crosshair")
	_check(hip_cone > 1.8 and cross_px > 10.0, "hip fire has a real cone: %.1f deg = crosshair circle of %.0f px" % [hip_cone, cross_px])
	var worst_hip := 0.0
	var wide := 0
	var over := 0
	for i in 60:
		pistol._cooldown = 0.0
		pistol._bloom = 0.0
		pistol.fire()
		var ang := rad_to_deg(acos(clampf(pistol.last_dir.dot(fwd), -1.0, 1.0)))
		worst_hip = maxf(worst_hip, ang)
		wide += 1 if ang > 0.6 else 0
		over += 1 if ang > pistol.last_spread_deg + 0.01 else 0
	_check(over == 0, "no hip bullet leaves the crosshair circle (worst %.2f deg of %.2f)" % [worst_hip, hip_cone])
	_check(wide > 15 and worst_hip > hip_cone * 0.7, "hip bullets really scatter inside it (%d of 60 more than 0.6 deg off)" % wide)
	var still := pistol.current_spread_deg()
	_player.velocity = Vector3(_player.move_speed, 0, 0)
	var moving := pistol.current_spread_deg()
	_player.velocity = Vector3.ZERO
	_check(moving > still + 1.0, "running widens the crosshair (%.1f -> %.1f deg)" % [still, moving])
	pistol._bloom = 0.0
	pistol._cooldown = 0.0
	pistol.fire()
	pistol._cooldown = 0.0
	var after_shot := pistol.current_spread_deg()
	_check(after_shot > hip_cone + 0.5, "firing widens it (bloom: %.1f -> %.1f deg)" % [hip_cone, after_shot])
	await _wait(1.2)
	_check(pistol.current_spread_deg() < after_shot - 0.5, "and it settles again")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.action_press("aim")
		await _wait(0.5)
		_check(_weapons.aim_amount > 0.9, "holding the right mouse button aims (real input path)")
		Input.action_release("aim")
		await _wait(0.5)
		_check(_weapons.aim_amount < 0.1, "releasing it lowers the weapon")
	else:
		print("   (mouse capture unavailable in this environment: input-path aim test skipped)")
	_weapons.force_aim = true  # back to precise shooting for the rest
	await _wait(0.4)
	var monitor_variants := {}
	for n in get_tree().get_nodes_in_group("destructible"):
		var dd := n as Destructible
		if dd != null and dd.kind == Destructible.Kind.MONITOR:
			monitor_variants[dd.variant] = true
	_check(monitor_variants.size() == 5 and Mats.screen(0) != Mats.screen(1) and Mats.screen(3) != Mats.screen(4), "monitors show 5 different office apps (%s)" % [monitor_variants.keys()])

	# --- pistol: monitor destroyed, fragments stay forever
	var mon := _nearest(Destructible, Vector3(2.8, 0.74, 5.25)) as Destructible
	for n in get_tree().get_nodes_in_group("destructible"):
		var dd := n as Destructible
		if dd != null and dd.kind == Destructible.Kind.MONITOR and dd.global_position.distance_to(Vector3(2.8, 0.74, 5.25)) < 0.8:
			mon = dd
			break
	var broken_at_start: int = _level._broken
	var back := mon.global_transform.basis.z
	_stand(mon.global_position + back * 3.5, mon.global_position + Vector3(0, 0.39, 0))
	await _frames(3)
	var shots := 0
	while is_instance_valid(mon) and shots < 10:
		pistol.fire()
		await _wait(0.3)
		shots += 1
	_check(not is_instance_valid(mon) or mon.is_queued_for_deletion(), "monitor destroyed by pistol (%d shots)" % shots)
	_check(_level._broken == broken_at_start + 1, "counter registered it (%d -> %d)" % [broken_at_start, _level._broken])
	await _wait(1.5)
	var d1 := _debris_count()
	_check(d1 >= 5, "monitor left %d fragments" % d1)
	await _wait(8.0)
	var d2 := _debris_count()
	_check(d2 == d1, "fragments never disappear (%d after 1.5 s, %d after 9.5 s)" % [d1, d2])

	# --- weapon switching with the 2 key
	_weapons.select(0)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_2
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	_check(_weapons.current() == shotgun, "key 2 selects the shotgun")
	await _wait(0.6)

	# --- shotgun: one blast kills a copier up close, pellets spread
	var copier := _nearest(Destructible, Vector3(15.5, 0.4, -12.5)) as Destructible
	for n in get_tree().get_nodes_in_group("destructible"):
		var dd := n as Destructible
		if dd != null and dd.kind == Destructible.Kind.COPIER and dd.global_position.distance_to(Vector3(15.5, 0, -12.4)) < 0.5:
			copier = dd
	_stand(Vector3(15.5, 0, -9.5), copier.global_position + Vector3(0, 0.45, 0))
	await _frames(3)
	await _shot("02_shotgun_aim")
	var holes_before := get_tree().get_nodes_in_group("bullet_hole").size()
	var blasts := 0
	while is_instance_valid(copier) and blasts < 4:
		shotgun.fire()
		blasts += 1
		await _wait(1.0)
	_check(not is_instance_valid(copier) or copier.is_queued_for_deletion(), "copier destroyed by shotgun (%d blast(s), pistol needs 8 shots)" % blasts)
	_check(blasts <= 2, "shotgun does much more damage than the pistol")
	_check(shotgun.pellets > 1 and get_tree().get_nodes_in_group("bullet_hole").size() >= holes_before, "shotgun fires several pellets")
	await _shot("03_copier_destroyed")

	# --- glass: cracks first, then shatters
	_weapons.select(0)
	await _wait(0.5)
	var pane := _nearest(GlassPane, Vector3(16.5, 1.6, 4.0)) as GlassPane
	_stand(Vector3(16.5, 0, 0.5), pane.global_position)
	await _frames(3)
	var deb_before := _debris_count()
	pistol.fire()
	await _wait(0.35)
	_check(is_instance_valid(pane) and pane.get_child_count() >= 3, "1st shot: glass only cracks (cracks: %d)" % (pane.get_child_count() - 2))
	await _shot("04_glass_cracked")
	pistol.fire()
	await _wait(0.35)
	_check(is_instance_valid(pane) and not pane.is_queued_for_deletion(), "2nd shot: glass still stands, more cracks")
	pistol.fire()
	await _wait(0.5)
	_check(not is_instance_valid(pane) or pane.is_queued_for_deletion(), "3rd shot: glass shatters")
	await _wait(2.5)
	var shards := _debris_count() - deb_before
	_check(shards > 40, "shattered glass left %d shards on the floor" % shards)
	await _shot("05_glass_shattered")

	# --- desk: destroy one leg -> physics topples it, things on it fall
	var desk := _nearest(Desk, Vector3(10.85, 0.0, 5.45)) as Desk
	var items_before := desk.items.filter(func(i): return is_instance_valid(i)).size()
	var leg := 3
	var leg_pos := desk.leg_world_position(leg)
	_stand(leg_pos + Vector3(0, 0, 3.2), leg_pos)
	await _frames(3)
	var tries := 0
	while not desk.toppled and tries < 14:
		pistol.fire()
		await _wait(0.3)
		tries += 1
	_check(desk.toppled, "desk topples after its leg is shot off (%d shots)" % tries)
	_check(desk.legs.filter(func(l): return l.health <= 0).size() == 1, "exactly one leg destroyed")
	await _wait(3.0)
	var tilt := desk.global_transform.basis.y.dot(Vector3.UP)
	_check(tilt < 0.97, "desk physically tipped over (up-vector dot = %.2f)" % tilt)
	var released := desk.items.filter(func(i): return is_instance_valid(i) and not i.freeze).size()
	_check(released == items_before and items_before > 0, "everything on the desk was released (%d items)" % released)
	await _shot("06_toppled_desk")

	# --- chairs and the rest can be destroyed; the table too
	var chair := _nearest(Destructible, Vector3(0, 0.4, 0)) as Destructible
	for n in get_tree().get_nodes_in_group("destructible"):
		var dd := n as Destructible
		if dd != null and dd.kind == Destructible.Kind.CHAIR:
			chair = dd
			break
	var broken_before: int = _level._broken
	chair.take_damage(100, chair.global_position + Vector3(0, 0.5, 0), Vector3.UP)
	await _frames(2)
	_check(_level._broken == broken_before + 1, "chair can be destroyed")

	# --- overview screenshot of the mess
	_stand(Vector3(8.0, 0, 1.0), Vector3(14.0, 0.5, -4.0))
	await _frames(5)
	await _shot("07_overview")

	# --- fire extinguisher: shot -> powder cloud
	var ext := _find(Destructible.Kind.EXTINGUISHER, Vector3(-19.9, 0.9, -1.0))
	_stand(Vector3(-16, 0, -1), ext.global_position + Vector3(0, 0.35, 0))
	await _frames(3)
	var clouds_before := _clouds()
	var shots_e := await _shoot_until_gone(pistol, ext, 8)
	_check(_gone(ext), "fire extinguisher destroyed (%d shots)" % shots_e)
	await _frames(3)
	_check(_clouds() > clouds_before, "destroyed extinguisher releases a powder cloud")
	await _shot("09_powder_cloud")

	# --- keyboard
	var kb := _find(Destructible.Kind.KEYBOARD, Vector3(-13.15, 0.74, 5.65), 1.0)
	_clear_around(kb.global_position + kb.global_transform.basis.z * 1.0, 1.3, kb)
	_stand(kb.global_position + kb.global_transform.basis.z * 2.5, kb.global_position + Vector3(0, 0.03, 0))
	await _frames(3)
	var shots_k := await _shoot_until_gone(pistol, kb, 8)
	_check(_gone(kb), "keyboard destroyed (%d shots)" % shots_k)

	# --- computer: tough; panel flies off half way; totally destroyed only after many shots
	var pc := _find(Destructible.Kind.COMPUTER, Vector3(-5.5, 0.9, 5.5), 6.0)
	_clear_around(pc.global_position + pc.global_transform.basis.z * 1.0, 1.4, pc)
	_stand(pc.global_position + pc.global_transform.basis.z * 4.0, pc.global_position + Vector3(0, 0.22, 0))
	await _frames(3)
	for i in 3:
		pistol.fire()
		await _wait(0.3)
	_check(not _gone(pc) and pc.health > 7, "computer survives 3 pistol shots (health %d)" % pc.health)
	var shots_pc := 3
	var seen_damaged := false
	while not _gone(pc) and shots_pc < 24:
		pistol.fire()
		await _wait(0.3)
		shots_pc += 1
		if not _gone(pc) and pc._damaged:
			seen_damaged = true
	_check(seen_damaged, "computer was damaged (front panel off) before dying")
	_check(_gone(pc) and shots_pc >= 15, "computer finally destroyed after %d pistol shots" % shots_pc)
	_weapons.select(1)
	await _wait(0.6)
	var pc2 := _find(Destructible.Kind.COMPUTER, Vector3(2.5, 0.9, 5.5), 8.0)
	_clear_around(pc2.global_position + pc2.global_transform.basis.z * 1.0, 1.4, pc2)
	_stand(pc2.global_position + pc2.global_transform.basis.z * 2.2, pc2.global_position + Vector3(0, 0.22, 0))
	await _frames(3)
	var blasts_pc := await _shoot_until_gone(shotgun, pc2, 8, 1.0)
	_check(_gone(pc2) and blasts_pc >= 2 and blasts_pc <= 4, "computer needs ~2 shotgun blasts (%d)" % blasts_pc)
	_weapons.select(0)
	await _wait(0.5)

	# --- wall clock
	var clock := _find(Destructible.Kind.CLOCK, Vector3(-6, 2.5, -13.9))
	_stand(Vector3(-6, 0, -5.5), clock.global_position)
	await _frames(3)
	var shots_c := await _shoot_until_gone(pistol, clock, 8)
	_check(_gone(clock), "wall clock destroyed (%d shots)" % shots_c)

	# --- partition between workstations
	var part := _find(Destructible.Kind.PARTITION, Vector3(2.425, 1.0, 5.0))
	_clear_around(part.global_position + Vector3(0, 0.4, 2.0), 2.5, part)
	_stand(part.global_position + Vector3(0, 0, 4.0), part.global_position + Vector3(0, 0.3, 0))
	await _frames(3)
	var shots_p := await _shoot_until_gone(pistol, part, 14)
	_check(_gone(part), "workstation partition destroyed (%d shots)" % shots_p)
	await _shot("10_partition_gone")

	# --- window: cracks, then shatters
	var win := _nearest(GlassPane, Vector3(2.5, 1.75, -13.9)) as GlassPane
	_stand(Vector3(2.5, 0, -5.0), win.global_position)
	await _frames(3)
	var shots_w := await _shoot_until_gone(pistol, win, 6, 0.35)
	_check(_gone(win) and shots_w == 3, "window glass shatters on the 3rd shot (%d)" % shots_w)

	# --- ceiling light: shoot it out, the room gets darker
	var lamp := _find(Destructible.Kind.LIGHT, Vector3(0, 3.17, 0), 1.0)
	var omni: OmniLight3D = lamp.get_meta("light")
	var energy_before := omni.light_energy
	_stand(Vector3(0, 0, 3.0), lamp.global_position)
	await _frames(3)
	var shots_l := await _shoot_until_gone(pistol, lamp, 6)
	_check(_gone(lamp) and omni.light_energy < energy_before, "ceiling light shot out and its glow dims (%.2f -> %.2f)" % [energy_before, omni.light_energy])

	# --- everything else: bins, plants, posters, whiteboard, cooler, mug, mouse, papers
	var misc := {
		Destructible.Kind.BIN: Vector3(8.0, 0.3, -4.5), Destructible.Kind.PLANT: Vector3(12.2, 0.4, -5.0),
		Destructible.Kind.POSTER: Vector3(-19.9, 1.7, 6.0), Destructible.Kind.WHITEBOARD: Vector3(19.9, 1.5, 9.0),
		Destructible.Kind.COOLER: Vector3(19.3, 0.5, -3.0), Destructible.Kind.MUG: Vector3(11.0, 0.8, 5.5),
		Destructible.Kind.MOUSE: Vector3(11.0, 0.8, 5.6), Destructible.Kind.PAPERS: Vector3(11.4, 0.8, 5.6),
	}
	var broken_now: int = _level._broken
	var debris_before := _debris_count()
	var made := 0
	for k in misc:
		var thing := _find(k, misc[k], 4.0)
		if thing == null:
			print("   (no %s found)" % Destructible.Kind.keys()[k])
			continue
		thing.take_damage(1000, thing.global_position + Vector3(0, 0.1, 0), Vector3.UP)
		made += 1
	await _frames(3)
	_check(made == misc.size() and _level._broken == broken_now + made, "bins, plants, posters, whiteboard, cooler, mug, mouse, papers all breakable (%d)" % made)
	_check(_debris_count() > debris_before + 30, "and they leave debris (%d new pieces)" % (_debris_count() - debris_before))

	# --- pause menu
	var pause: CanvasLayer = _level.get_node("PauseMenu")
	pause.pause()
	await _frames(5)
	_check(get_tree().paused, "ESC menu pauses the game")
	var pos_paused := _player.global_position
	Input.action_press("move_forward")
	await _wait(0.3)
	Input.action_release("move_forward")
	_check(_player.global_position.is_equal_approx(pos_paused), "player frozen while paused")
	await _shot("08_pause_menu")
	pause.resume()
	await _frames(3)
	_check(not get_tree().paused, "RESUME unpauses the game")

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
