class_name Person
extends Node3D
## An office worker: animated body made of parts, hitboxes you can shoot, and a ragdoll when they fall.
##
## Poses: "sit" (typing at a desk), "sit_idle" (hands on the table), "stand", "talk", "copier", "board", "walk".
## Shot zones: head hurts most, then torso, then arms / legs. When health runs out (or the chair under them
## is destroyed) the body turns into a physics ragdoll that stays on the floor for good.

enum Mode { SIT, STAND, WALK }

signal killed(who: Node)

const DMG_SCALE := 6.0  # weapon damage -> person health
const ZONE_MULT := {"head": 3.0, "torso": 1.0, "arm": 0.5, "leg": 0.6}
const SEAT_HIP_Y := 0.60
const FLEE_SPEED := 4.6  # a panicked run, m/s
const ZONES := {
	"hips": "torso", "torso": "torso", "head": "head",
	"arm_l": "arm", "fore_l": "arm", "arm_r": "arm", "fore_r": "arm",
	"thigh_l": "leg", "shin_l": "leg", "thigh_r": "leg", "shin_r": "leg",
}
const PARENTS := {
	"torso": "hips", "head": "torso", "arm_l": "torso", "fore_l": "arm_l", "arm_r": "torso", "fore_r": "arm_r",
	"thigh_l": "hips", "shin_l": "thigh_l", "thigh_r": "hips", "shin_r": "thigh_r",
}
const MASSES := {"hips": 12.0, "torso": 22.0, "head": 5.0, "arm_l": 2.5, "fore_l": 2.0, "arm_r": 2.5, "fore_r": 2.0, "thigh_l": 8.0, "shin_l": 5.0, "thigh_r": 8.0, "shin_r": 5.0}

var look: Dictionary
var mode: Mode = Mode.STAND
var pose := "stand"
var health := 60.0
var dead := false
var path: Array = []  # world-space waypoints for walkers (ping-pong)
var walk_speed := 1.1

var _model: Dictionary
var _pivots := {}
var _meshes := {}
var _hitboxes: Array[PersonHitbox] = []
var _labels: Array[Label3D] = []
var _t := randf() * 10.0
var _phase := randf() * TAU
var _flinch := 0.0
var _grunt_cd := 0.0
var _path_i := 0
var _path_dir := 1
var _walk_k := 0.0
var _gait := 0.0
var _player: Node3D
var _missing := {}  # severed parts
var _stumps: Array[Dictionary] = []  # blood fountains {node, parent}
var _bleed := 0.0  # health lost per second after losing a limb
var npc_id := ""  # which conversation tree this person has (empty = silent)
var npc_name := ""
var talking := false  # in conversation with the player: stands still and faces them
var fleeing := false  # was hurt: runs away from the player
var _tag: Label3D
var _flee_dir := Vector3.ZERO
var _flee_t := 0.0
var _scream_cd := 0.0
var _trail_cd := 0.0
var _wounds: Array[Dictionary] = []  # blood stains on the body {part, pos, normal, size, variant}


static func create(p_look: Dictionary, p_mode: Mode, p_pose: String) -> Person:
	var p := Person.new()
	p.look = p_look
	p.mode = p_mode
	p.pose = p_pose
	p._build()
	return p


func _ready() -> void:
	add_to_group("people")
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _pivot(key: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = key
	n.position = pos
	parent.add_child(n)
	_pivots[key] = n
	return n


func _build() -> void:
	_model = PersonModel.build(look)
	var d: Dictionary = _model.dims
	var s: float = d.s
	var hips := _pivot("hips", self, Vector3(0, d.hip_y, 0))
	var torso := _pivot("torso", hips, Vector3(0, 0.07 * s, 0))
	_pivot("head", torso, Vector3(0, 0.55 * s, 0))
	var arm_l := _pivot("arm_l", torso, Vector3(d.shoulder_x, 0.42 * s, 0))
	_pivot("fore_l", arm_l, Vector3(0, -d.upper, 0))
	var arm_r := _pivot("arm_r", torso, Vector3(-d.shoulder_x, 0.42 * s, 0))
	_pivot("fore_r", arm_r, Vector3(0, -d.upper, 0))
	var thigh_l := _pivot("thigh_l", hips, Vector3(d.hip_x, -0.03 * s, 0))
	_pivot("shin_l", thigh_l, Vector3(0, -d.thigh, 0))
	var thigh_r := _pivot("thigh_r", hips, Vector3(-d.hip_x, -0.03 * s, 0))
	_pivot("shin_r", thigh_r, Vector3(0, -d.thigh, 0))

	for key in PersonModel.PARTS:
		var piv: Node3D = _pivots[key]
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.merge(_model.parts[key])
		piv.add_child(mi)
		_meshes[key] = mi
		var box: Dictionary = _model.boxes[key]
		var hb := PersonHitbox.new()
		hb.person = self
		hb.zone = ZONES[key]
		hb.part = key
		hb.collision_layer = 1
		hb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box.size
		cs.shape = bs
		cs.position = box.center
		hb.add_child(cs)
		piv.add_child(hb)
		_hitboxes.append(hb)

	for lab in _model.labels:
		var l := Label3D.new()
		l.text = lab.text
		l.font = Ui.font()
		l.font_size = 40
		var longest := 1
		for line in str(lab.text).split("\n"):
			longest = maxi(longest, line.length())
		l.pixel_size = minf(lab.width / (longest * 40.0 * 0.62), 0.0024)
		l.modulate = lab.color
		l.shaded = false
		l.double_sided = false
		l.outline_size = 0
		l.position = lab.pos
		torso.add_child(l)
		_labels.append(l)
	_apply_pose(0.0)


# --- animation ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_flinch = move_toward(_flinch, 0.0, delta * 3.0)
	_grunt_cd -= delta
	if _bleed > 0.0:  # losing blood from a missing limb
		health -= _bleed * delta
		if health <= 0.0:
			_die(Vector3.ZERO, global_position + Vector3(0, 1.0, 0))
			return
	if talking and mode != Mode.SIT and _player != null and is_instance_valid(_player):
		var to := _player.global_position - global_position
		global_rotation.y = lerp_angle(global_rotation.y, atan2(to.x, to.z), delta * 4.0)
	if fleeing:
		_flee(delta)
	elif mode == Mode.WALK and not talking:
		_walk(delta)
	_apply_pose(delta)
	_track_player(delta)


func _rot(key: String, x: float, y := 0.0, z := 0.0) -> void:
	var n = _pivots.get(key)  # untyped: a severed arm's pivot is a freed instance
	if n != null and is_instance_valid(n):
		(n as Node3D).rotation = Vector3(x, y, z)


func _apply_pose(_delta: float) -> void:
	var d: Dictionary = _model.dims
	var s: float = d.s
	var breathe := sin(_t * 1.7 + _phase)
	var hips: Node3D = _pivots.hips
	var flinch := _flinch
	match pose:
		"sit", "sit_idle":
			hips.position = Vector3(0, SEAT_HIP_Y, 0)
			hips.rotation = Vector3.ZERO
			_rot("torso", 0.12 + breathe * 0.012 - flinch * 0.35)
			_rot("thigh_l", -1.33, 0.0, 0.05)
			_rot("thigh_r", -1.33, 0.0, -0.05)
			_rot("shin_l", 1.25)
			_rot("shin_r", 1.25)
			if pose == "sit":  # typing
				_rot("arm_l", -0.55, 0.0, 0.1)
				_rot("arm_r", -0.55, 0.0, -0.1)
				_rot("fore_l", -1.35 + sin(_t * 9.0 + _phase) * 0.05)
				_rot("fore_r", -1.35 + sin(_t * 8.3 + _phase * 2.0) * 0.05)
			else:  # hands resting on the table
				_rot("arm_l", -0.7, 0.0, 0.12)
				_rot("arm_r", -0.7, 0.0, -0.12)
				_rot("fore_l", -0.95)
				_rot("fore_r", -0.95)
		"walk":
			var ph := _gait
			var k := _walk_k
			hips.position = Vector3(0, d.hip_y + absf(sin(ph)) * 0.015 * s * k, 0)
			hips.rotation = Vector3(0, sin(ph) * 0.06 * k, 0)
			_rot("torso", 0.04 * k + breathe * 0.01 - flinch * 0.35, -sin(ph) * 0.07 * k)
			_rot("thigh_l", sin(ph) * 0.55 * k)
			_rot("thigh_r", -sin(ph) * 0.55 * k)
			_rot("shin_l", 0.08 + maxf(0.0, -sin(ph + 0.6)) * 0.85 * k)
			_rot("shin_r", 0.08 + maxf(0.0, sin(ph + 0.6)) * 0.85 * k)
			_rot("arm_l", -sin(ph) * 0.45 * k, 0.0, 0.07)
			_rot("arm_r", sin(ph) * 0.45 * k, 0.0, -0.07)
			_rot("fore_l", -0.25 - maxf(0.0, sin(ph)) * 0.3 * k)
			_rot("fore_r", -0.25 - maxf(0.0, -sin(ph)) * 0.3 * k)
		"run":  # panicked sprint: leaning forward, knees high, arms pumping
			var ph := _gait
			hips.position = Vector3(0, d.hip_y - 0.05 * s + absf(sin(ph)) * 0.05 * s, 0)
			hips.rotation = Vector3(0, sin(ph) * 0.12, 0)
			_rot("torso", 0.3 + breathe * 0.01 - flinch * 0.2, -sin(ph) * 0.14)
			_rot("thigh_l", sin(ph) * 1.0)
			_rot("thigh_r", -sin(ph) * 1.0)
			_rot("shin_l", 0.2 + maxf(0.0, -sin(ph + 0.6)) * 1.5)
			_rot("shin_r", 0.2 + maxf(0.0, sin(ph + 0.6)) * 1.5)
			_rot("arm_l", -sin(ph) * 0.95, 0.0, 0.12)
			_rot("arm_r", sin(ph) * 0.95, 0.0, -0.12)
			_rot("fore_l", -1.15 - maxf(0.0, sin(ph)) * 0.4)
			_rot("fore_r", -1.15 - maxf(0.0, -sin(ph)) * 0.4)
		_:  # standing variants
			hips.position = Vector3(0, d.hip_y, 0)
			hips.rotation = Vector3(0, 0, sin(_t * 0.7 + _phase) * 0.018)
			_rot("torso", breathe * 0.01 - flinch * 0.35, sin(_t * 0.4 + _phase) * 0.05)
			_rot("thigh_l", 0.02 + sin(_t * 0.7 + _phase) * 0.02, 0.0, 0.03)
			_rot("thigh_r", 0.02, 0.0, -0.03)
			_rot("shin_l", 0.04)
			_rot("shin_r", 0.04)
			match pose:
				"talk":
					_rot("arm_l", -0.2, 0.0, 0.12)
					_rot("fore_l", -0.7 + sin(_t * 1.9 + _phase) * 0.25)
					_rot("arm_r", -0.5 + sin(_t * 1.3) * 0.15, 0.0, -0.2)
					_rot("fore_r", -1.0 + sin(_t * 2.6 + _phase) * 0.3)
				"copier":  # waiting for the printout, arms folded-ish
					_rot("arm_l", -0.4, 0.0, 0.05)
					_rot("fore_l", -1.5)
					_rot("arm_r", -0.4, 0.0, -0.05)
					_rot("fore_r", -1.5)
				"board":  # writing on the whiteboard
					_rot("arm_r", -1.55 + sin(_t * 1.1) * 0.05, 0.0, -0.1)
					_rot("fore_r", -0.25 + sin(_t * 3.4) * 0.12)
					_rot("arm_l", 0.05, 0.0, 0.1)
					_rot("fore_l", -0.4)
				_:
					_rot("arm_l", sin(_t * 0.9 + _phase) * 0.05, 0.0, 0.08)
					_rot("fore_l", -0.22 + sin(_t * 1.1) * 0.04)
					_rot("arm_r", -sin(_t * 0.9 + _phase) * 0.05, 0.0, -0.08)
					_rot("fore_r", -0.22 + sin(_t * 1.0) * 0.04)


func _walk(delta: float) -> void:
	if path.size() < 2:
		return
	var target: Vector3 = path[_path_i]
	var to := target - global_position
	to.y = 0.0
	var blocked := false
	if _player != null:
		var tp := _player.global_position - global_position
		tp.y = 0.0
		var fwd := to.normalized()
		blocked = tp.length() < 1.7 and tp.normalized().dot(fwd) > 0.3  # wait for the player to move away
	_walk_k = move_toward(_walk_k, 0.0 if blocked else 1.0, delta * 3.0)
	if to.length() < 0.15:
		_path_i += _path_dir
		if _path_i >= path.size() or _path_i < 0:
			_path_dir = -_path_dir
			_path_i += 2 * _path_dir
		return
	var dir := to.normalized()
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	if not blocked:
		global_position += dir * walk_speed * delta
	_gait += delta * walk_speed * 4.2 * (1.0 if not blocked else 0.0)


func _track_player(delta: float) -> void:
	var head: Node3D = _pivots.head
	var yaw := 0.0
	if _player != null and is_instance_valid(_player):
		var local := to_local(_player.global_position + Vector3(0, 1.5, 0)) - (_pivots.torso as Node3D).position
		if local.length() < 7.0 and local.z > -0.5:
			yaw = clampf(atan2(local.x, local.z), -0.9, 0.9)
	head.rotation.y = lerp_angle(head.rotation.y, yaw, delta * 3.0)
	head.rotation.x = lerpf(head.rotation.x, 0.12 if pose == "sit" else 0.0, delta * 3.0)


# --- panic -------------------------------------------------------------------------------------

## Hurt but alive: jump up and run away from the player (steering around walls, furniture and other people).
func _panic() -> void:
	if fleeing or dead:
		return
	fleeing = true
	talking = false
	pose = "run"
	_flee_t = 0.0
	_gait = 0.0
	_scream_cd = 0.2


func _flee(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var away := global_position - _player.global_position
	away.y = 0.0
	if away.length() > 40.0:  # far enough: catch your breath
		fleeing = false
		pose = "stand"
		mode = Mode.STAND
		return
	_flee_t -= delta
	if _flee_t <= 0.0:
		_flee_t = 0.2
		_flee_dir = _pick_flee_dir(away.normalized() if away.length() > 0.05 else Vector3.BACK)
	global_rotation.y = lerp_angle(global_rotation.y, atan2(_flee_dir.x, _flee_dir.z), delta * 12.0)  # (global: the parent - a workstation - may be rotated)
	global_position += _flee_dir * FLEE_SPEED * delta
	_gait += delta * FLEE_SPEED * 2.4
	var level := get_tree().current_scene
	_scream_cd -= delta
	if _scream_cd <= 0.0:
		_scream_cd = randf_range(1.6, 3.0)
		Sfx.play_3d(level, Sfx.grunt(), global_position + Vector3(0, 1.5, 0), -1.0, _voice() * randf_range(1.5, 1.85))
	_trail_cd -= delta
	if _trail_cd <= 0.0 and (_wounds.size() > 0 or _bleed > 0.0):  # a trail of blood on the floor
		_trail_cd = 0.3
		Fx.splatter(level, global_position + Vector3(0, 0.4, 0), Vector3.DOWN, 2, 1.1, 25.0, 0.3)


## The heading closest to "straight away from the player" that is not blocked.
func _pick_flee_dir(base: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = []
	for hb in _hitboxes:
		if is_instance_valid(hb):
			excl.append(hb.get_rid())
	var side := 1.0 if sin(_phase) > 0.0 else -1.0
	var best := base
	var best_free := -1.0
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, 3.14]:
		var dir := base.rotated(Vector3.UP, a * side)
		var free := _free_distance(space, excl, dir)
		if free >= 1.6:
			return dir
		if free > best_free:
			best_free = free
			best = dir
	return best


func _free_distance(space: PhysicsDirectSpaceState3D, excl: Array[RID], dir: Vector3) -> float:
	var worst := 2.0
	var side := dir.cross(Vector3.UP).normalized() * 0.28
	for h in [0.45, 1.05]:
		for off in [Vector3.ZERO, side, -side]:
			var from: Vector3 = global_position + Vector3(0, h, 0) + off
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2.0, 1)
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				worst = minf(worst, from.distance_to(hit.position))
	return worst


# --- talking ------------------------------------------------------------------------------------

func interact_prompt() -> String:
	if dead or npc_id == "":
		return ""
	return "[E] TALK TO " + npc_name if npc_name != "" else "[E] TALK"


func interact(player: Node) -> void:
	if dead or npc_id == "":
		return
	var ui := get_tree().get_first_node_in_group("dialogue") as DialogueUI
	if ui != null:
		ui.start(npc_id, npc_name if npc_name != "" else "COLLEAGUE", self, player as Player)


## A floating name tag (billboard) above the head, e.g. so you can tell who the security guard is.
func add_tag(text: String, color: Color) -> void:
	_tag = Label3D.new()
	_tag.text = text
	_tag.font = Ui.font()
	_tag.font_size = 40
	_tag.pixel_size = 0.0042
	_tag.modulate = color
	_tag.outline_size = 10
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.shaded = false
	_tag.position = Vector3(0, 2.18 * look.height, 0)
	add_child(_tag)


# --- damage -------------------------------------------------------------------------------------

## part = which body part was hit. A headshot kills at once; dismember = a shotgun blast tears the part off.
func hit(part: String, amount: float, pos: Vector3, normal: Vector3, dir := Vector3.ZERO, dismember := false) -> void:
	if dead:
		return
	var zone: String = ZONES[part]
	var level := get_tree().current_scene
	Fx.blood(level, pos, normal, 30 if dismember else 18)
	Fx.splatter(level, pos, dir if dir.length() > 0.01 else -normal, 36 if dismember else 11, 5.0 if dismember else 3.5, 40.0, 0.46 if dismember else 0.3)
	_flinch = 1.0
	if _grunt_cd <= 0.0:
		_grunt_cd = 0.45
		Sfx.play_3d(level, Sfx.grunt(), pos, -3.0, _voice() * randf_range(0.92, 1.08))
	if dismember:
		Sfx.play_3d(level, Sfx.splat(), pos, 0.0, randf_range(0.8, 1.2))
		_dismember(part, pos, dir)
		return
	_add_wound(part, pos, normal, randf_range(0.08, 0.14) * (1.0 + amount * 0.04))
	health -= amount * DMG_SCALE * ZONE_MULT[zone]
	if zone == "head" or health <= 0.0:
		_die(-normal * 3.0, pos)
	else:
		_panic()  # wounded: run for it


## A permanent blood stain on the body part that was hit (it follows the animation, and stays on the corpse).
func _add_wound(part: String, pos: Vector3, normal: Vector3, size: float) -> void:
	var piv = _pivots.get(part)
	if piv == null or not is_instance_valid(piv) or _wounds.size() > 40 or normal.length() < 0.01:
		return
	var node := piv as Node3D
	var w := {"part": part, "pos": node.to_local(pos), "normal": (node.global_transform.basis.inverse() * normal).normalized(), "size": size, "variant": randi() % 4}
	_wounds.append(w)
	Fx.wound(node, w.pos, w.normal, size, w.variant)


func _voice() -> float:
	return 1.45 if look.female else 0.85


## The shotgun tears off whatever it hits, with blood spurting from the stump.
func _dismember(part: String, pos: Vector3, dir: Vector3) -> void:
	var push := dir.normalized() * 5.0 + Vector3.UP * 2.0
	match ZONES[part]:
		"head":
			_decapitate(pos, push)
		"arm":
			_sever_arm(part, push)
		"leg":  # a leg gone: down they go
			var parent_key: String = PARENTS[part]
			_add_stump(parent_key, part)
			var bodies := _die(push, pos, [part])
			if bodies.has(part):
				Fx.fountain(bodies[part], Vector3.ZERO, Vector3.UP, 5.0, 44)
		_:  # torso / hips: cut in half at the waist
			_add_stump_at("hips", (_pivots.torso as Node3D).position, Vector3.UP)
			_add_stump_at("torso", Vector3.ZERO, Vector3.DOWN)
			_die(push, pos, ["torso"])


## The head comes off, red mist where it was and a fountain from the neck.
func _decapitate(pos: Vector3, push: Vector3) -> void:
	var level := get_tree().current_scene
	var head: Node3D = _pivots.head
	Fx.red_mist(level, head.global_position + Vector3(0, 0.1 * look.height, 0), 1.0)
	Fx.splatter(level, head.global_position, Vector3.UP, 42, 4.5, 85.0, 0.5)  # sprays the ceiling and walls
	_add_stump("torso", "head", 12.0)
	var bodies := _die(push, pos, ["head"])
	if bodies.has("head"):
		Fx.fountain(bodies.head, Vector3.ZERO, Vector3.DOWN, 4.0, 44)  # the head bleeds from the neck too
		(bodies.head as RigidBody3D).linear_velocity = push * 1.4 + Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1))
		(bodies.head as RigidBody3D).angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))


## An arm (or just the forearm) falls off; the person stays up but bleeds.
func _sever_arm(key: String, push: Vector3) -> void:
	var level := get_tree().current_scene
	var keys := Person._subtree(key)
	_add_stump(PARENTS[key], key)
	var bodies := {}
	for k in keys:
		bodies[k] = _make_body(k, level)
	for k in keys:
		if PARENTS.get(k, "") in bodies:
			_pin(level, bodies[PARENTS[k]], bodies[k], (_pivots[k] as Node3D).global_position)
	for k in keys:
		_missing[k] = true
	(_pivots[key] as Node3D).queue_free()
	(bodies[key] as RigidBody3D).linear_velocity = push
	(bodies[key] as RigidBody3D).angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	Fx.fountain(bodies[key], Vector3.ZERO, Vector3.UP, 5.0, 44)  # the severed arm bleeds as it tumbles
	Person._freeze_later(get_tree(), bodies.values())
	_bleed += 6.0
	health -= 8.0
	if health <= 0.0:
		_die(push, global_position + Vector3(0, 1.0, 0))
	else:
		_panic()


## A grenade: every part flies off in a different direction.
func gib(origin: Vector3) -> void:
	if dead:
		return
	var level := get_tree().current_scene
	var centre := global_position + Vector3(0, 1.0 * look.height, 0)
	Fx.red_mist(level, centre, 1.6)
	Fx.splatter(level, centre, Vector3.ZERO, 90, 8.0, 180.0, 0.7)  # the whole neighbourhood gets sprayed
	Sfx.play_3d(level, Sfx.splat(), centre, 3.0, 0.7)
	Fx.puddle(level, Vector3(global_position.x, 0, global_position.z), 1.6, Color(0.42, 0.03, 0.03, 0.85), 6.0)
	killed.emit(self)
	var bodies := _ragdoll(Vector3.ZERO, PARENTS.keys())
	var bleeders: Array = ["torso", "head", "hips"]  # only some of the pieces get a jet (they are many)
	var others: Array = ["arm_l", "fore_l", "arm_r", "fore_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
	others.shuffle()
	bleeders.append_array(others.slice(0, 2))
	for k in bodies:
		var b: RigidBody3D = bodies[k]
		var away := (b.global_position - origin)
		away.y = 0.0
		b.linear_velocity = away.normalized() * randf_range(4.0, 9.0) + Vector3(0, randf_range(2.5, 6.0), 0)
		b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		if k in bleeders:
			Fx.fountain(b, (_model.boxes[k] as Dictionary).center, Vector3.UP, 4.0, 30)  # torn-off pieces spurt blood as they fly


static func _subtree(key: String) -> Array:
	var out := [key]
	for k in PARENTS:
		if PARENTS[k] == key:
			out.append_array(Person._subtree(k))
	return out


## Blood fountain at the point where `child` joined `parent` (pointing away from the body).
func _add_stump(parent_key: String, child_key: String, seconds := 9.0) -> void:
	var child: Node3D = _pivots[child_key]
	var dir := child.transform.basis * (Vector3.UP if child_key == "head" else Vector3.DOWN)
	_add_stump_at(parent_key, child.position, dir.normalized(), seconds)


func _add_stump_at(parent_key: String, local_pos: Vector3, dir: Vector3, seconds := 9.0) -> void:
	var parent: Node3D = _pivots[parent_key]
	var em := Fx.fountain(parent, local_pos, dir, seconds)
	_stumps.append({"node": em, "parent": parent_key})


func _die(push: Vector3, pos: Vector3, cuts: Array = []) -> Dictionary:
	var level := get_tree().current_scene
	Fx.puddle(level, Vector3(global_position.x, 0, global_position.z), 1.05, Color(0.42, 0.03, 0.03, 0.85), 5.0)
	Fx.splatter(level, global_position + Vector3(0, 0.6, 0), Vector3.ZERO, 24, 2.6, 180.0, 0.42)
	Sfx.play_3d(level, Sfx.grunt(), pos, 0.0, _voice() * 0.8)
	killed.emit(self)
	return _ragdoll(push, cuts)


## Falls over without being hurt (e.g. the chair was shot out from under them).
func knock_down() -> void:
	if dead:
		return
	_ragdoll(Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)))


func _make_body(key: String, level: Node) -> RigidBody3D:
	var piv: Node3D = _pivots[key]
	var box: Dictionary = _model.boxes[key]
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1
	rb.mass = MASSES[key] * (0.6 + 0.4 * look.build)
	rb.linear_damp = 0.4
	rb.angular_damp = 3.0
	rb.can_sleep = true
	var mi := MeshInstance3D.new()
	mi.mesh = (_meshes[key] as MeshInstance3D).mesh
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.center
	rb.add_child(cs)
	level.add_child(rb)
	rb.global_transform = piv.global_transform
	rb.add_to_group("ragdoll")
	for w in _wounds:
		if w.part == key:
			Fx.wound(rb, w.pos, w.normal, w.size, w.variant)
	return rb


func _pin(level: Node, a: Node, b: Node, pos: Vector3) -> void:
	var j := PinJoint3D.new()
	level.add_child(j)
	j.global_position = pos
	j.add_to_group("ragdoll_joint")
	j.node_a = a.get_path()
	j.node_b = b.get_path()


## Turns the animated body into physics bodies joined by ball joints; they stay on the floor for good.
## `cuts` = parts whose joint is not made (torn off). Returns the bodies by part name.
func _ragdoll(push: Vector3, cuts: Array = []) -> Dictionary:
	dead = true
	talking = false
	if _tag != null and is_instance_valid(_tag):
		_tag.queue_free()
	var level := get_tree().current_scene
	var bodies := {}
	for key in PersonModel.PARTS:
		if not _missing.has(key):
			bodies[key] = _make_body(key, level)
	for key in PARENTS:
		if _missing.has(key) or key in cuts:
			continue
		_pin(level, bodies[PARENTS[key]], bodies[key], (_pivots[key] as Node3D).global_position)
	for l in _labels:
		if is_instance_valid(l):
			l.reparent(bodies.torso, true)
	for st in _stumps:
		if is_instance_valid(st.node) and bodies.has(st.parent):
			(st.node as Node).reparent(bodies[st.parent], true)
	Person._freeze_later(get_tree(), bodies.values())
	(bodies.torso as RigidBody3D).linear_velocity = push
	if bodies.has("head"):
		(bodies.head as RigidBody3D).linear_velocity = push * 1.3
	(bodies.hips as RigidBody3D).linear_velocity = push * 0.5
	queue_free()
	return bodies


## Once a ragdoll has come to rest it is frozen where it lies: no more jitter, no CPU cost, never removed.
static func _freeze_later(tree: SceneTree, bodies: Array) -> void:
	await tree.create_timer(4.0).timeout
	for b in bodies:
		if is_instance_valid(b):
			(b as RigidBody3D).linear_velocity = Vector3.ZERO
			(b as RigidBody3D).angular_velocity = Vector3.ZERO
			(b as RigidBody3D).freeze = true
