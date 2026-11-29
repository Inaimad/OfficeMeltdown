class_name Door
extends Node3D
## A hinged door; the node's origin is the hinge (bottom). E opens or closes it, swinging away from you.
## Wooden doors can be shot to splinters, glass doors crack and shatter, grenades blow them out.

const OPEN_ANGLE := 1.75  # radians (100 degrees)

var width := 1.0
var height := 2.1
var glass := false
var hinge_left := true  # the leaf extends toward +X from the hinge (false: toward -X)
var is_open := false
var broken := false
var health := 14

var _leaf: Node3D
var _tween: Tween


## A leaf of wood (or glass) with its own breakable behaviour.
class DoorLeaf extends StaticBody3D:
	signal destroyed(who: Node)
	var door: Door

	func _init() -> void:
		collision_layer = 1
		add_to_group("destructible")
		add_to_group("world")  # bullet marks

	func take_damage(amount: int, hit_pos: Vector3, _n: Vector3) -> void:
		door.hurt(amount, hit_pos)

	func blast(origin: Vector3, _power: float) -> void:
		door.hurt(999, origin)

	func interact_prompt() -> String:
		return door.interact_prompt()

	func interact(player: Node) -> void:
		door.interact(player)


static func create(w := 1.0, h := 2.1, p_glass := false, p_hinge_left := true, wood_color := Color(0.55, 0.38, 0.22)) -> Door:
	var d := Door.new()
	d.width = w
	d.height = h
	d.glass = p_glass
	d.hinge_left = p_hinge_left
	d._build(wood_color)
	return d


func _build(wood_color: Color) -> void:
	var sx := 1.0 if hinge_left else -1.0
	if glass:
		var pane := GlassPane.create(width - 0.08, height - 0.04)
		pane.door = self
		pane.position = Vector3(sx * width / 2.0, height / 2.0, 0)
		add_child(pane)
		_leaf = pane
		pane.destroyed.connect(_on_glass_destroyed)
		var frame := Mats.solid(Color(0.25, 0.25, 0.28))  # metal frame swings with the door
		var parts: Array = [
			Shapes.pbox(Vector3(sx * width / 2.0, 0.03, 0), Vector3(width, 0.06, 0.06), frame, 0.008),
			Shapes.pbox(Vector3(sx * width / 2.0, height - 0.03, 0), Vector3(width, 0.06, 0.06), frame, 0.008),
			Shapes.pbox(Vector3(sx * 0.03, height / 2.0, 0), Vector3(0.06, height, 0.06), frame, 0.008),
			Shapes.pbox(Vector3(sx * (width - 0.03), height / 2.0, 0), Vector3(0.06, height, 0.06), frame, 0.008),
			Shapes.pcyl(Vector3(sx * (width - 0.12), 1.0, 0.05), 0.014, 0.35, Mats.solid(Color(0.7, 0.7, 0.74)), Vector3.ZERO, false, 8),
		]
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.merge(parts)
		add_child(mi)
		return
	var leaf := DoorLeaf.new()
	leaf.door = self
	leaf.position = Vector3(sx * width / 2.0, height / 2.0, 0)
	var wood := Mats.solid(wood_color)
	var dark := Mats.solid(wood_color.darkened(0.2))
	var brass := Mats.solid(Color(0.75, 0.65, 0.3))
	var parts: Array = [Shapes.pbox(Vector3.ZERO, Vector3(width, height, 0.045), wood, 0.006, Vector3.ZERO, true)]
	for face in [-1.0, 1.0]:
		parts.append(Shapes.pbox(Vector3(0, height * 0.22, face * 0.025), Vector3(width * 0.68, height * 0.34, 0.012), dark, 0.004))
		parts.append(Shapes.pbox(Vector3(0, -height * 0.2, face * 0.025), Vector3(width * 0.68, height * 0.4, 0.012), dark, 0.004))
		parts.append(Shapes.pcyl(Vector3(-sx * (width / 2.0 - 0.1), -height * 0.02, face * 0.05), 0.014, 0.12, brass, Vector3(0, 0, PI / 2), false, 8))
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.merge(parts)
	leaf.add_child(mi)
	for c in Shapes.colliders(parts):
		var cs := CollisionShape3D.new()
		cs.shape = c.shape
		cs.transform = c.xf
		leaf.add_child(cs)
	add_child(leaf)
	_leaf = leaf
	_planks_mat = wood


var _planks_mat: Material


func interact_prompt() -> String:
	if broken:
		return ""
	return "[E] CLOSE DOOR" if is_open else "[E] OPEN DOOR"


func interact(player: Node) -> void:
	if broken:
		return
	var side := 1.0 if to_local((player as Node3D).global_position).z >= 0.0 else -1.0
	var target := 0.0
	if not is_open:
		target = OPEN_ANGLE * side * (1.0 if hinge_left else -1.0)  # swing away from the player
	is_open = not is_open
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", target, 0.5).set_trans(Tween.TRANS_SINE)
	Sfx.play_3d(get_tree().current_scene, Sfx.door(), global_position + Vector3(0, 1.0, 0), -4.0, randf_range(0.9, 1.1))
	if not is_open:
		_tween.tween_callback(func(): Sfx.play_3d(get_tree().current_scene, Sfx.door_shut(), global_position + Vector3(0, 1.0, 0), -2.0))


## A wooden leaf takes a beating; glass is handled by its own GlassPane.
func hurt(amount: int, hit_pos: Vector3) -> void:
	if broken or glass:
		return
	health -= amount
	var level := get_tree().current_scene
	if health > 0:
		Sfx.play_3d(level, Sfx.hit(), hit_pos, -4.0, 0.7)
		return
	broken = true
	Sfx.play_3d(level, Sfx.smash(), hit_pos)
	var leaf := _leaf as DoorLeaf
	var xf := leaf.global_transform
	for i in 3:  # three planks
		var plank_xf := xf * Transform3D(Basis.IDENTITY, Vector3((i - 1) * width / 3.0, 0, 0))
		var away := (plank_xf.origin - hit_pos).normalized()
		Debris.spawn(level, plank_xf, Shapes.rbox(Vector3(width / 3.0, height, 0.045), 0.004, 1), _planks_mat,
			away * randf_range(1.5, 3.5) + Vector3(0, randf_range(1.0, 3.0), 0), Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)))
	leaf.destroyed.emit(leaf)
	leaf.queue_free()


func _on_glass_destroyed(_who: Node) -> void:
	broken = true
