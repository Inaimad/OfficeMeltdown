class_name GrenadeWeapon
extends Weapon
## Fragmentation grenade (key 0). Click to throw; it bounces and explodes after about two seconds,
## tearing apart everything nearby - furniture, glass and people.

const THROW_SPEED := 14.0

var _nade: MeshInstance3D
var _throwing := false


func _init() -> void:
	display_name = "GRENADE"
	damage = 0
	fire_interval = 1.2
	automatic = false
	start_reserve = 5
	hip_spread_deg = 0.0
	ads_spread_deg = 0.0
	move_spread_deg = 0.0
	air_spread_deg = 0.0
	bloom_per_shot = 0.0
	bloom_max = 0.0
	ads_fov_factor = 1.0  # no aiming with a grenade
	rest_pos = Vector3(0.16, -0.17, -0.36)
	ads_pos = rest_pos


func ammo_text() -> String:
	return "GRENADES  %s" % ("INF" if _infinite() else str(reserve))


func _build_model() -> void:
	var skin := Hands.skin()
	_nade = Build.model(self, GrenadeProjectile.model_parts())
	var hand: Array = []
	# right hand seen from behind: the palm is on the lever side (+X), the fingers wrap round the far side of
	# the body (-Z) and their tips come back on the left, the thumb crosses the near side and pins the lever down
	for i in 4:
		var y := -0.03 + i * 0.017
		var r := 0.038 - absf(y) * 0.1  # the body is an ellipsoid, narrower toward the ends
		hand.append_array(Hands.limb([Vector3(r + 0.012, y, -0.004), Vector3(r * 0.74, y, -r * 0.74), Vector3(0.0, y + 0.002, -r - 0.004),
				Vector3(-r * 0.78, y + 0.003, -r * 0.62), Vector3(-r - 0.006, y + 0.004, -0.004)], 0.0078, skin, 8, 0.0068))
	hand.append(Shapes.pbox(Vector3(0.058, -0.004, 0.004), Vector3(0.036, 0.098, 0.072), skin, 0.014, Vector3.ZERO, false, 3))  # palm
	hand.append_array(Hands.limb([Vector3(0.056, -0.034, 0.03), Vector3(0.044, -0.008, 0.036), Vector3(0.03, 0.018, 0.034), Vector3(0.014, 0.036, 0.026)], 0.0098, skin, 8, 0.0085))  # thumb over the lever
	hand.append_array(Hands.forearm(Vector3(0.062, -0.068, 0.03), Vector3(0.17, -0.2, 0.26), true))
	Build.model(self, hand)


func fire() -> bool:
	if _cooldown > 0.0 or _throwing:
		return false
	if reserve <= 0 and not _infinite():
		Sfx.play_2d(self, Sfx.click(), -6.0)
		_cooldown = 0.4
		return false
	_cooldown = fire_interval
	_throwing = true
	Sfx.play_2d(self, Sfx.pin(), -3.0)
	var tw := create_tween()  # wind up, throw, recover
	tw.tween_method(func(k: float): anim_offset = Vector3(0.06, 0.08, 0.22) * k; anim_rot = Vector3(0.9, 0.2, -0.25) * k, 0.0, 1.0, 0.3)
	tw.tween_callback(_release)
	tw.tween_method(func(k: float): anim_offset = Vector3(0.06, 0.08, 0.22) * (1.0 - k) + Vector3(-0.04, -0.02, -0.22) * k; anim_rot = Vector3(0.9, 0.2, -0.25) * (1.0 - k) + Vector3(-0.8, 0.0, 0.1) * k, 0.0, 1.0, 0.12)
	tw.tween_interval(0.25)
	tw.tween_method(func(k: float): anim_offset = Vector3(-0.04, -0.02, -0.22) * (1.0 - k) + Vector3(0, -0.35, 0) * (1.0 - k); anim_rot = Vector3(-0.8, 0.0, 0.1) * (1.0 - k), 0.0, 1.0, 0.01)
	tw.tween_callback(func(): _nade.visible = true; anim_offset = Vector3(0, -0.3, 0))
	tw.tween_method(func(k: float): anim_offset = Vector3(0, -0.3, 0) * (1.0 - k), 0.0, 1.0, 0.35)
	tw.tween_callback(func(): _throwing = false; anim_offset = Vector3.ZERO; anim_rot = Vector3.ZERO)
	return true


func _release() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var level := get_tree().current_scene
	var g := GrenadeProjectile.new()
	level.add_child(g)
	var fwd := -cam.global_transform.basis.z
	g.global_position = cam.global_position + fwd * 0.5 + cam.global_transform.basis.x * 0.12 - cam.global_transform.basis.y * 0.1
	var carry := Vector3.ZERO
	if _player != null:
		carry = _player.velocity * 0.6
	g.linear_velocity = fwd * THROW_SPEED + cam.global_transform.basis.y * 2.5 + carry
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	_nade.visible = false
	if not _infinite():
		reserve -= 1
		ammo_changed.emit()
	Sfx.play_2d(self, Sfx.whoosh(), -4.0)
