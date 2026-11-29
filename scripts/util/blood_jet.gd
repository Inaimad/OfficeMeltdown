class_name BloodJet
extends Node3D
## Rides on a blood fountain (child of its CPUParticles3D): while it spurts, the blood it throws lands as stains on whatever
## it reaches - floor, walls, furniture, other people - simulated by tracing the drops' arcs.

var dir := Vector3.UP  # spray direction in the emitter's space
var speed_min := 2.2
var speed_max := 4.6
var spread_deg := 14.0
var interval := 0.13
var size := 0.22
var _acc := randf() * 0.2


func _process(delta: float) -> void:
	var em := get_parent() as CPUParticles3D
	if em == null or not em.emitting:
		return
	_acc += delta
	if _acc < interval:
		return
	_acc = 0.0
	var world_dir := (em.global_transform.basis * dir).normalized()
	for i in 2:
		Fx.spray_marks(get_tree().current_scene, global_position, world_dir, speed_min, speed_max, spread_deg, size)
