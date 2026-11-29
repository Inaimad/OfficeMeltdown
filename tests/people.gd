extends Node
## People test: the crowd exists, looks varied, has hitboxes you can shoot, and dies into a lasting ragdoll.
##   SHOT_DIR=/some/dir godot --path . res://tests/people.tscn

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


func _stand(pos: Vector3, look_at: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.05, pos.z)
	_player.velocity = Vector3.ZERO
	var eye := _player.global_position + Vector3(0, 1.55, 0)
	_player.look_at(Vector3(look_at.x, _player.global_position.y, look_at.z))
	_player.head.rotation.x = atan2(look_at.y - eye.y, Vector2(look_at.x - eye.x, look_at.z - eye.z).length())


func _spot(p: Person, part: String, local := Vector3.ZERO) -> Vector3:
	return (p._pivots[part] as Node3D).to_global(local)


func _people() -> Array:
	return get_tree().get_nodes_in_group("people")


func _find(pose: String, near: Vector3, max_dist := 2.0) -> Person:
	var best: Person = null
	var best_d := max_dist
	for n in _level.find_children("*", "Person", true, false):
		var p := n as Person
		if p.pose == pose and not p.dead and p.global_position.distance_to(near) < best_d:
			best_d = p.global_position.distance_to(near)
			best = p
	return best


func _run() -> void:
	seed(5)
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	var t0 := Time.get_ticks_msec()
	_level = load("res://scenes/levels/level_01.tscn").instantiate()
	_level.armed_at_start = true
	add_child(_level)
	await _frames(10)
	print("level load + 10 frames: %d ms" % (Time.get_ticks_msec() - t0))
	_player = _level.get_node("Player")
	_weapons = _player.get_node("Head/Camera3D/Weapons")
	_weapons.force_aim = true
	_weapons.infinite_ammo = true
	var pistol: Pistol = _weapons.get_node("Pistol")
	var shotgun: Shotgun = _weapons.get_node("Shotgun")

	var all := _level.find_children("*", "Person", true, false)
	var fem := 0
	var prog := 0
	var heavy_prog := 0
	var sigs := {}
	var labels := 0
	var hoodies := 0
	for n in all:
		var p := n as Person
		fem += 1 if p.look.female else 0
		sigs[Look.signature(p.look)] = true
		labels += p._labels.size()
		if p.look.kind == "programmer":
			prog += 1
			heavy_prog += 1 if p.look.build >= 1.15 else 0
			hoodies += 1 if p.look.top == "hoodie" else 0
	print("people: %d  women: %d  programmers: %d  outfits: %d  slogans: %d" % [all.size(), fem, prog, sigs.size(), labels])
	_check(all.size() >= 40, "the office is full of people (%d)" % all.size())
	_check(fem >= 10 and all.size() - fem >= 10, "women and men (%d women)" % fem)
	_check(prog >= 8 and heavy_prog == prog, "a group of heavy-set programmers (%d, all big)" % prog)
	_check(sigs.size() >= 20, "random outfits: %d distinct" % sigs.size())
	_check(labels >= 3, "silly slogans on T-shirts (%d)" % labels)
	await _shot("20_people_spawn")

	# --- everyone has hitboxes on every body part
	var p0: Person = all[0]
	_check(p0._hitboxes.size() == 11, "each person has 11 hitboxes (head, torso, hips, arms, legs)")

	# --- damage zones: torso > legs; a headshot kills instantly
	var test := _find("talk", Vector3(18.4, 0, -2.5), 2.0)
	var from := test.global_position + Vector3(-4.5, 0, 0)
	var h0 := test.health
	_stand(from, _spot(test, "torso", Vector3(0, 0.3, test.look.height * 0.1)))
	await _frames(3)
	pistol._cooldown = 0.0
	pistol.fire()
	await _frames(2)
	var torso_dmg := h0 - test.health
	test.fleeing = false  # (a wounded person runs away; hold still for the next shots)
	test.pose = "talk"
	h0 = test.health
	_stand(from, _spot(test, "thigh_r", Vector3(0, -0.2, 0)))
	await _frames(3)
	pistol._cooldown = 0.0
	pistol.fire()
	await _frames(2)
	var leg_dmg := h0 - test.health
	test.fleeing = false
	test.pose = "talk"
	_check(torso_dmg > 0.5, "shooting the torso hurts (%.1f)" % torso_dmg)
	_check(leg_dmg > 0.5 and leg_dmg < torso_dmg, "legs hurt less than the torso (%.1f)" % leg_dmg)
	await _shot("21_after_hits")

	# --- a single headshot kills at once, then a lasting ragdoll
	var kills_before: int = _level._kills
	var corpse_at := test.global_position
	_stand(from, _spot(test, "head", Vector3(0, 0.1, 0)))
	await _frames(3)
	pistol._cooldown = 0.0
	pistol.fire()
	await _frames(3)
	_check(not is_instance_valid(test) or test.dead, "one pistol shot to the head kills at once")
	var bodies := get_tree().get_nodes_in_group("ragdoll")
	_check(bodies.size() == 11 and get_tree().get_nodes_in_group("ragdoll_joint").size() == 10, "they collapse into a ragdoll (%d bodies, %d joints)" % [bodies.size(), get_tree().get_nodes_in_group("ragdoll_joint").size()])
	_check(_level._kills == kills_before + 1, "the KO counter went up (%d)" % _level._kills)
	await _wait(3.5)
	var lowest := 9.0
	var vmax := 0.0
	var wmax := 0.0
	for b in get_tree().get_nodes_in_group("ragdoll"):
		lowest = minf(lowest, (b as Node3D).global_position.y)
		vmax = maxf(vmax, (b as RigidBody3D).linear_velocity.length())
		wmax = maxf(wmax, (b as RigidBody3D).angular_velocity.length())
	print("   ragdoll after 3.5 s: max speed %.3f m/s, max spin %.3f rad/s" % [vmax, wmax])
	_check(lowest > -0.06, "the body lies on the floor, not through it (lowest %.2f m)" % lowest)
	_check(vmax < 0.3 and wmax < 1.5, "and settles (max speed %.2f m/s)" % vmax)
	_stand(corpse_at + Vector3(-2.6, 0, 1.2), corpse_at + Vector3(0, 0.25, 0))
	await _frames(4)
	await _shot("22_ragdoll")
	var count_then := get_tree().get_nodes_in_group("ragdoll").size()
	await _wait(6.0)
	var frozen := 0
	for b in get_tree().get_nodes_in_group("ragdoll"):
		frozen += 1 if (b as RigidBody3D).freeze else 0
	_check(frozen >= 11, "a settled body is frozen in place (%d bodies)" % frozen)
	_check(get_tree().get_nodes_in_group("ragdoll").size() == count_then, "the body never disappears")

	# --- gore: the shotgun tears parts off (called directly so pellet scatter can't change the outcome)
	var alive: Array = []
	for n in _level.find_children("*", "Person", true, false):
		var pp := n as Person
		if not pp.dead and pp.mode != Person.Mode.SIT and pp.pose != "copier":
			alive.append(pp)
	var dirv := Vector3(1, 0, 0)
	var a: Person = alive[0]
	var bodies0 := get_tree().get_nodes_in_group("ragdoll").size()
	a.hit("fore_l", 1.0, _spot(a, "fore_l", Vector3(0, -0.1, 0)), Vector3.UP, dirv, true)
	_check(a._missing.has("fore_l") and not a.dead and a._stumps.size() == 1 and a._bleed > 0.0, "shotgun hit on a forearm: it falls off, blood fountain at the stump, person bleeds")
	_check(get_tree().get_nodes_in_group("ragdoll").size() == bodies0 + 1, "the severed forearm lies on the floor as its own body")
	a.hit("arm_r", 1.0, _spot(a, "arm_r", Vector3(0, -0.1, 0)), Vector3.UP, dirv, true)
	_check(a._missing.has("arm_r") and a._missing.has("fore_r") and not a.dead, "a whole arm comes off with its forearm")
	a.health = 5.0
	await _wait(1.5)
	_check(not is_instance_valid(a) or a.dead, "bleeding from a missing limb kills in the end")

	var joints0 := get_tree().get_nodes_in_group("ragdoll_joint").size()
	var b1: Person = alive[1]
	b1.hit("thigh_l", 1.0, _spot(b1, "thigh_l", Vector3(0, -0.2, 0)), Vector3.UP, dirv, true)
	await _frames(2)
	_check(not is_instance_valid(b1) or b1.dead, "a leg torn off drops the person")
	_check(get_tree().get_nodes_in_group("ragdoll_joint").size() == joints0 + 9, "the leg is not attached to the body any more (9 of 10 joints)")

	var fountains0 := 0
	for c in get_tree().current_scene.find_children("*", "CPUParticles3D", true, false):
		fountains0 += 1 if (c as CPUParticles3D).amount == 100 and (c as CPUParticles3D).emitting else 0
	joints0 = get_tree().get_nodes_in_group("ragdoll_joint").size()
	var clouds0 := 0
	for c in get_tree().current_scene.find_children("*", "CPUParticles3D", true, false):
		clouds0 += 1 if (c as CPUParticles3D).amount == 50 else 0
	var c1: Person = alive[2]
	var c1_pos := c1.global_position
	c1.hit("head", 1.0, _spot(c1, "head", Vector3(0, 0.1, 0)), Vector3.UP, dirv, true)
	await _frames(3)
	var fountains1 := 0
	var clouds1 := 0
	for c in get_tree().current_scene.find_children("*", "CPUParticles3D", true, false):
		fountains1 += 1 if (c as CPUParticles3D).amount == 100 and (c as CPUParticles3D).emitting else 0
		clouds1 += 1 if (c as CPUParticles3D).amount == 50 else 0
	_check(not is_instance_valid(c1) or c1.dead, "a shotgun headshot kills")
	_check(get_tree().get_nodes_in_group("ragdoll_joint").size() == joints0 + 9, "the head is torn off (9 of 10 joints)")
	_check(fountains1 > fountains0, "blood fountains from the neck (%d running)" % fountains1)
	_check(clouds1 > clouds0, "and a red mist where the head was")
	await _frames(2)
	_stand(c1_pos + Vector3(2.2, 0, 2.0), c1_pos + Vector3(0, 1.2, 0))
	await _wait(0.35)
	await _shot("25_decapitated")

	var j2 := get_tree().get_nodes_in_group("ragdoll_joint").size()
	var d1: Person = alive[3]
	d1.hit("torso", 1.0, _spot(d1, "torso", Vector3(0, 0.2, 0)), Vector3.UP, dirv, true)
	await _frames(2)
	_check((not is_instance_valid(d1) or d1.dead) and get_tree().get_nodes_in_group("ragdoll_joint").size() == j2 + 9, "a blast to the torso cuts the person in half")

	# the pistol never dismembers
	var e1: Person = alive[4]
	e1.hit("fore_l", 1.0, _spot(e1, "fore_l"), Vector3.UP, dirv, false)
	_check(not e1._missing.has("fore_l") and not e1.dead, "pistol bullets only wound, they don't tear parts off")

	# --- shotgun: close range kills in a blast or two
	_weapons.select(1)
	await _wait(0.6)
	var talker2 := _find("copier", Vector3(14.85, 0, -12.35), 2.0)
	var blasts := 0
	while is_instance_valid(talker2) and not talker2.dead and blasts < 5:
		_stand(talker2.global_position + Vector3(0, 0, 3.0), _spot(talker2, "torso", Vector3(0, 0.25, 0)))
		await _frames(2)
		shotgun._cooldown = 0.0
		shotgun.fire()
		blasts += 1
		await _wait(0.2)
	_check(blasts <= 2, "the shotgun drops a person in %d blast(s)" % blasts)
	_weapons.select(0)
	await _wait(0.5)

	# --- seated people fall when their chair is shot away
	var seated: Person = null
	for n in _level.find_children("*", "Person", true, false):
		var p := n as Person
		if p.pose == "sit" and not p.dead and p.look.kind == "business":
			seated = p
			break
	var chair_node: Destructible = null
	var best := 1.5
	for c in get_tree().get_nodes_in_group("destructible"):
		var d := c as Destructible
		if d != null and d.kind == Destructible.Kind.CHAIR and d.global_position.distance_to(seated.global_position) < best:
			best = d.global_position.distance_to(seated.global_position)
			chair_node = d
	var dead_before := get_tree().get_nodes_in_group("ragdoll").size()
	chair_node.take_damage(100, chair_node.global_position + Vector3(0, 0.4, 0), Vector3.UP)
	await _frames(3)
	_check((not is_instance_valid(seated) or seated.dead) and get_tree().get_nodes_in_group("ragdoll").size() == dead_before + 11, "shoot the chair away and the person sitting on it falls")

	# --- walkers really walk
	var walker: Person = null
	for n in _level.find_children("*", "Person", true, false):
		if (n as Person).mode == Person.Mode.WALK and not (n as Person).dead:
			walker = n
			break
	_player.global_position = Vector3(0, 0.05, 11.5)  # out of the way
	var wp := walker.global_position
	await _wait(2.0)
	_check(walker.global_position.distance_to(wp) > 1.2, "walkers pace the aisles (moved %.1f m in 2 s)" % walker.global_position.distance_to(wp))

	# --- a look at the crowd from the programmers' corner
	_stand(Vector3(-11.0, 0, 9.0), Vector3(-14.0, 1.0, 4.0))
	await _frames(5)
	await _shot("23_programmers_corner")
	_stand(Vector3(0.0, 0, 11.5), Vector3(0.0, 1.2, -6.0))
	await _frames(5)
	await _shot("24_office_crowd")

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
