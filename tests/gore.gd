extends Node
## Blood: stains on walls and props, wounds on the people who were shot, bleeding pieces after a grenade.
##   SHOT_DIR=/some/dir godot --path . res://tests/gore.tscn

var _failures := 0
var _out := ""
var _rng := RandomNumberGenerator.new()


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


func _splats() -> int:
	return Fx.splat_total  # every stain made (most live in the batched BloodLayer)


func _person(pos: Vector3, yaw := 0.0) -> Person:
	var p := Person.create(Look.random(_rng, "business"), Person.Mode.STAND, "stand")
	p.position = pos
	p.rotation.y = yaw
	add_child(p)
	return p


func _splats_on(pred: Callable) -> int:
	var n := 0
	for s in get_tree().get_nodes_in_group("blood_splat"):
		if pred.call(s.get_parent()):
			n += 1
	return n


func _view(pos: Vector3, look: Vector3) -> Camera3D:
	var cam := get_viewport().get_camera_3d()
	cam.global_position = pos
	cam.look_at(look)
	return cam


func _run() -> void:
	_rng.seed = 5
	seed(7)  # the stains use the global random generator
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	var level: Node3D = load("res://scenes/levels/level_01.tscn").instantiate()
	level.armed_at_start = true
	level.spawn_people = false
	add_child(level)
	await _wait(0.5)
	var player: Player = level.get_node("Player")
	player.global_position = Vector3(138, 0.05, 10.2)  # parked in the lobby; the camera is moved by hand
	var cam := player.get_node("Head/Camera3D") as Camera3D
	cam.fov = 70.0
	# the north wall of the open space is at z = -14; a bin stands right beside the victim
	var wall_z := -13.8
	var victim := _person(Vector3(0, 0, -12.6), PI)
	var bin := Destructible.create(Destructible.Kind.BIN)
	bin.position = Vector3(0.9, 0, -12.9)
	add_child(bin)
	await _wait(0.3)

	# --- a pistol hit leaves a wound on the body
	var n0 := _splats()
	var torso: Node3D = victim._pivots.torso
	victim.hit("torso", 1.0, torso.global_position + Vector3(0, 0, 0.2), Vector3(0, 0, 1), Vector3(0, 0, -1), false)
	_check(victim._wounds.size() == 1 and not victim.dead, "a pistol hit leaves a wound on the body part (%d)" % victim._wounds.size())
	_check(_splats() > n0, "and sprays a little blood behind the victim (%d new stains)" % (_splats() - n0))

	# --- a shotgun blast sprays the wall and the things beside
	var n1 := _splats()
	var hit_pos: Vector3 = (victim._pivots.fore_l as Node3D).global_position + Vector3(0, 0, 0.1)
	victim.hit("fore_l", 3.0, hit_pos, Vector3(0, 0, 1), Vector3(0, 0, -1), true)
	await _wait(0.3)
	_check(_splats() - n1 >= 6, "tearing off an arm throws blood around (%d new stains)" % (_splats() - n1))
	_check(Fx.static_splats >= 1 and get_tree().get_nodes_in_group("blood_layer").size() == 1, "some of it lands on the wall (batched in one layer)")
	var n2 := _splats()
	await _wait(2.0)
	_check(_splats() > n2, "the stump keeps spurting: blood keeps landing on the wall and floor (+%d)" % (_splats() - n2))
	_view(Vector3(0.5, 1.5, -8.8), Vector3(0.3, 1.0, -13.5))
	await _wait(0.2)
	await _shot("70_wall_splatter")

	# --- wounds stay on the corpse
	var v3 := _person(Vector3(4, 0, -12.5), PI)
	v3.hit("torso", 1.0, (v3._pivots.torso as Node3D).global_position + Vector3(0, 0, 0.2), Vector3(0, 0, 1), Vector3(0, 0, -1), false)
	v3.hit("head", 1.0, (v3._pivots.head as Node3D).global_position + Vector3(0, 0, 0.1), Vector3(0, 0, 1), Vector3(0, 0, -1), false)
	var died: bool = v3.dead
	await _wait(0.3)
	var stains := 0
	for b in get_tree().get_nodes_in_group("ragdoll"):
		for c in b.get_children():
			if c is MeshInstance3D and c.mesh is QuadMesh:
				stains += 1
	_check(died and stains >= 2, "the wounds are still on the body after it falls (%d stains on the ragdoll)" % stains)

	# --- a grenade: every torn-off piece keeps bleeding, and the surroundings are sprayed
	var v2 := _person(Vector3(-4, 0, -12.5), PI)
	var bin2 := Destructible.create(Destructible.Kind.COPIER)  # something big beside the victim
	bin2.position = Vector3(-3.1, 0, -12.5)
	add_child(bin2)
	await _wait(0.3)
	var g0 := _splats()
	v2.gib(Vector3(-4, 0.3, -11.0))
	await _wait(0.5)
	var jets := 0
	for b in get_tree().get_nodes_in_group("ragdoll"):
		for c in b.get_children():
			if c is CPUParticles3D and (c as CPUParticles3D).emitting:
				jets += 1
	_check(jets >= 4, "the big pieces torn off by the explosion bleed (%d jets)" % jets)
	var g1 := _splats()
	_check(g1 - g0 >= 20, "the blast sprays blood over the surroundings (%d stains)" % (g1 - g0))
	_check(_splats_on(func(p): return p is Destructible) >= 1, "including the furniture next to it")
	_check(get_tree().get_nodes_in_group("blood_splat").size() <= Fx.MAX_SPLATS + 20, "only stains on moving things are single nodes (%d)" % get_tree().get_nodes_in_group("blood_splat").size())
	await _wait(2.5)
	_check(_splats() > g1 + 4, "and the flying pieces keep leaving stains where they land (+%d)" % (_splats() - g1))
	_view(Vector3(-4, 1.6, -9.0), Vector3(-4, 0.8, -13))
	await _wait(0.2)
	await _shot("71_grenade_gore")

	# --- the wounded run away from the player
	player.global_position = Vector3(0, 0.05, -4.0)
	player.velocity = Vector3.ZERO
	var runner := _person(Vector3(0, 0, -7.0), PI)
	var sitter := Person.create(Look.random(_rng, "business"), Person.Mode.SIT, "sit")
	sitter.position = Vector3(6, 0, -6.5)
	add_child(sitter)
	var lopped := _person(Vector3(-6, 0, -6.5), PI)
	await _wait(0.4)
	var d0 := runner.global_position.distance_to(player.global_position)
	runner.hit("torso", 1.0, (runner._pivots.torso as Node3D).global_position + Vector3(0, 0, -0.2), Vector3(0, 0, -1), Vector3(0, 0, 1), false)
	sitter.hit("torso", 1.0, (sitter._pivots.torso as Node3D).global_position + Vector3(0, 0, -0.2), Vector3(0, 0, -1), Vector3(0, 0, 1), false)
	lopped.hit("fore_l", 3.0, (lopped._pivots.fore_l as Node3D).global_position + Vector3(0, 0, -0.1), Vector3(0, 0, -1), Vector3(0, 0, 1), true)
	_check(runner.fleeing and runner.pose == "run" and not runner.dead, "a wounded person starts running")
	_check(sitter.fleeing and lopped.fleeing and not lopped.dead, "so does one who was sitting, and one who just lost an arm")
	var floor_before := _splats()
	await _wait(1.6)
	var d1 := runner.global_position.distance_to(player.global_position)
	_check(d1 > d0 + 3.5, "they run away from the player (%.1f m -> %.1f m)" % [d0, d1])
	_check((sitter._pivots.hips as Node3D).position.y > Person.SEAT_HIP_Y + 0.15, "the one who was sitting has stood up")
	_check(_splats() > floor_before + 5, "leaving a trail of blood")
	_view(Vector3(1.0, 1.7, -4.5), Vector3(-1.0, 0.9, -13.0))
	await _wait(0.1)
	await _shot("72_fleeing")
	await _wait(5.0)
	_check(runner.global_position.z > -13.85 and runner.global_position.z < 0.0 and absf(runner.global_position.x) < 20.0, "and they run along the walls, not through them (%s)" % runner.global_position)
	_check(runner.global_position.distance_to(Vector3(0, 0, -7.0)) > 7.0, "they covered a lot of ground, steering round the corners (%.0f m from the start)" % runner.global_position.distance_to(Vector3(0, 0, -7.0)))

	# --- they run facing the way they run, also when the parent node (a workstation) is turned round
	var holder := Node3D.new()
	holder.rotation.y = PI
	holder.position = Vector3(8, 0, -6.5)
	add_child(holder)
	var turned := Person.create(Look.random(_rng, "business"), Person.Mode.STAND, "stand")
	holder.add_child(turned)
	await _wait(0.3)
	turned.hit("torso", 1.0, (turned._pivots.torso as Node3D).global_position + Vector3(0, 0, 0.2), Vector3(0, 0, 1), Vector3(0, 0, -1), false)
	await _wait(0.7)
	var p_a := turned.global_position
	await _wait(0.3)
	var step := turned.global_position - p_a
	var fwd := turned.global_transform.basis.z
	_check(step.length() > 0.5 and fwd.dot(step.normalized()) > 0.9, "a runner faces the way they run (dot %.2f)" % fwd.dot(step.normalized()))

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
