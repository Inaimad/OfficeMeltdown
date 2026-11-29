class_name GlassPane
extends StaticBody3D
## A pane of glass. The first hits only leave spider-web cracks; once the damage adds up
## the whole pane shatters into shards that stay on the floor for good.

signal destroyed(who: Node)

const SHARD_CELL := 0.5

static var _shard_cache := {}

var width := 2.0
var height := 3.0
var health := 3

var door: Node  # set when this pane is the leaf of a glass door

var _cracks := 0


static func create(w: float, h: float) -> GlassPane:
	var g := GlassPane.new()
	g.width = w
	g.height = h
	g._setup()
	return g


func _init() -> void:
	collision_layer = 1
	collision_mask = 1
	add_to_group("destructible")


func interact_prompt() -> String:
	return door.interact_prompt() if door != null else ""


func interact(player: Node) -> void:
	if door != null:
		door.interact(player)


func take_damage(amount: int, hit_pos: Vector3, hit_normal: Vector3) -> void:
	if health <= 0:
		return
	health -= amount
	var level := get_tree().current_scene
	if health > 0:
		Sfx.play_3d(level, Sfx.glass_crack(), hit_pos, -2.0)
		_add_crack(hit_pos, hit_normal)
	else:
		Sfx.play_3d(level, Sfx.glass_break(), hit_pos)
		_shatter(hit_pos, hit_normal)
		destroyed.emit(self)
		queue_free()


## A grenade went off nearby: the pane bursts outward.
func blast(origin: Vector3, _power: float) -> void:
	if health <= 0:
		return
	var toward := (origin - global_position)
	var n := global_transform.basis.z
	if toward.dot(n) < 0.0:
		n = -n
	take_damage(health + 99, global_position, n)


func _setup() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(Vector3(width, height, 0.04))
	mi.material_override = Mats.glass(Color(0.6, 0.8, 0.9, 0.22))
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, height, 0.04)
	cs.shape = sh
	add_child(cs)


func _add_crack(hit_pos: Vector3, hit_normal: Vector3) -> void:
	if _cracks >= 6:
		return
	_cracks += 1
	var local := to_local(hit_pos)
	var facing := signf(to_local(hit_pos + hit_normal).z - local.z)  # which side was shot
	var size := 0.8 if _cracks == 1 else 1.3
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.quad(Vector2.ONE * size)
	mi.material_override = Mats.crack(randi())
	mi.position = Vector3(local.x, local.y, 0.026 * facing)
	var yaw := 0.0 if facing >= 0.0 else PI
	mi.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, randf() * TAU)
	add_child(mi)


func _shatter(hit_pos: Vector3, hit_normal: Vector3) -> void:
	var level := get_tree().current_scene
	var glass := Mats.glass(Color(0.6, 0.8, 0.9, 0.35))
	var cols := maxi(int(ceil(width / SHARD_CELL)), 1)
	var rows := maxi(int(ceil(height / SHARD_CELL)), 1)
	var cw := width / cols
	var rh := height / rows
	var push := -hit_normal  # the bullet's direction
	for i in cols:
		for j in rows:
			var lp := Vector3(-width / 2 + (i + 0.5) * cw + randf_range(-0.08, 0.08), -height / 2 + (j + 0.5) * rh + randf_range(-0.08, 0.08), 0.0)
			var xf := global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, randf() * TAU), lp)
			var dist := xf.origin.distance_to(hit_pos)
			var speed := clampf(3.0 / (1.0 + dist * 1.5), 0.2, 3.0)
			var vel := push * speed + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.6), randf_range(-0.4, 0.4))
			var shard := _shard(randi_range(3, 5), randf_range(0.14, 0.30))
			Debris.spawn(level, xf, shard.mesh, glass, vel, Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)), shard.shape)


## Flat triangular/pentagonal shard meshes (a few shared variants).
static func _shard(segs: int, radius: float) -> Dictionary:
	var r := snappedf(radius, 0.04)
	var key := "%d_%s" % [segs, r]
	if not _shard_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = 0.03
		m.radial_segments = segs
		m.rings = 1
		_shard_cache[key] = {"mesh": m, "shape": m.create_convex_shape()}
	return _shard_cache[key]
