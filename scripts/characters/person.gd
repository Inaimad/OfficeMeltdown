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
var _physics_ready := false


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
	if mode == Mode.WALK:
		_walk(delta)
	_apply_pose(delta)
	_track_player(delta)


func _rot(key: String, x: float, y := 0.0, z := 0.0) -> void:
	(_pivots[key] as Node3D).rotation = Vector3(x, y, z)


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


# --- damage -------------------------------------------------------------------------------------

func hit(zone: String, amount: float, pos: Vector3, normal: Vector3) -> void:
	if dead:
		return
	var level := get_tree().current_scene
	health -= amount * DMG_SCALE * ZONE_MULT[zone]
	Fx.blood(level, pos, normal)
	_flinch = 1.0
	if _grunt_cd <= 0.0:
		_grunt_cd = 0.45
		Sfx.play_3d(level, Sfx.grunt(), pos, -3.0, (1.45 if look.female else 0.85) * randf_range(0.92, 1.08))
	if health <= 0.0:
		_die(-normal * 3.0, pos)


func _die(push: Vector3, pos: Vector3) -> void:
	var level := get_tree().current_scene
	Fx.puddle(level, Vector3(global_position.x, 0, global_position.z), 0.55, Color(0.42, 0.03, 0.03, 0.85))
	Sfx.play_3d(level, Sfx.grunt(), pos, 0.0, (1.2 if look.female else 0.7))
	killed.emit(self)
	_ragdoll(push)


## Falls over without being hurt (e.g. the chair was shot out from under them).
func knock_down() -> void:
	if dead:
		return
	_ragdoll(Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)))


## Turns the animated body into physics bodies joined by ball joints; they stay on the floor for good.
func _ragdoll(push: Vector3) -> void:
	dead = true
	var level := get_tree().current_scene
	var bodies := {}
	for key in PersonModel.PARTS:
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
		bodies[key] = rb
	for key in PARENTS:
		var j := PinJoint3D.new()
		level.add_child(j)
		j.global_position = (_pivots[key] as Node3D).global_position
		j.add_to_group("ragdoll_joint")
		j.node_a = (bodies[PARENTS[key]] as Node).get_path()
		j.node_b = (bodies[key] as Node).get_path()
	for l in _labels:
		l.reparent(bodies.torso, true)
	Person._freeze_later(get_tree(), bodies.values())
	(bodies.torso as RigidBody3D).linear_velocity = push
	(bodies.head as RigidBody3D).linear_velocity = push * 1.3
	(bodies.hips as RigidBody3D).linear_velocity = push * 0.5
	queue_free()


## Once a ragdoll has come to rest it is frozen where it lies: no more jitter, no CPU cost, never removed.
static func _freeze_later(tree: SceneTree, bodies: Array) -> void:
	await tree.create_timer(4.0).timeout
	for b in bodies:
		if is_instance_valid(b):
			(b as RigidBody3D).linear_velocity = Vector3.ZERO
			(b as RigidBody3D).angular_velocity = Vector3.ZERO
			(b as RigidBody3D).freeze = true
