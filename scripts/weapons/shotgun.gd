class_name Shotgun
extends Weapon
## Pump-action shotgun: 8 pellets per blast, heavy damage, slow to pump. One shot per click.

var _pump: Node3D
var _pump_rest := Vector3.ZERO


func _init() -> void:
	display_name = "SHOTGUN"
	damage = 2
	pellets = 8
	spread_deg = 4.5
	fire_interval = 0.95
	automatic = false
	impulse = 1.5
	recoil_back = 0.14
	recoil_pitch = 0.30
	rest_pos = Vector3(0.19, -0.20, -0.40)


func _build_model() -> void:
	scale = Vector3.ONE * 0.85
	var metal := Mats.solid(Color(0.26, 0.27, 0.30))
	var steel := Mats.solid(Color(0.34, 0.34, 0.38))
	var wood := Mats.solid(Color(0.40, 0.24, 0.12))
	var skin := Mats.solid(Color(0.85, 0.65, 0.50))
	var shirt := Mats.solid(Color(0.92, 0.92, 0.95))
	var along_z := Vector3(PI / 2, 0, 0)

	var body: Array = [
		Shapes.pcyl(Vector3(0, 0.03, -0.38), 0.02, 0.66, metal, along_z, false, 16),  # barrel
		Shapes.pcyl(Vector3(0, -0.012, -0.34), 0.016, 0.55, steel, along_z, false, 14),  # magazine tube
		Shapes.psph(Vector3(0, 0.056, -0.70), 0.007, steel, Vector3.ONE, 8),  # bead sight
		Shapes.pbox(Vector3(0, 0.02, 0.0), Vector3(0.062, 0.09, 0.22), metal, 0.016, Vector3.ZERO, false, 3),  # receiver
		Shapes.pbox(Vector3(0.033, 0.03, -0.02), Vector3(0.006, 0.02, 0.07), steel, 0.0),  # ejection port
		Shapes.pbox(Vector3(0, -0.06, 0.02), Vector3(0.012, 0.02, 0.1), metal, 0.0),  # trigger guard
		Shapes.pbox(Vector3(0, -0.045, 0.01), Vector3(0.008, 0.03, 0.012), steel, 0.0),  # trigger
		Shapes.pbox(Vector3(0, -0.02, 0.28), Vector3(0.05, 0.1, 0.30), wood, 0.02, Vector3(0.12, 0, 0), false, 3),  # stock
		Shapes.pbox(Vector3(0, -0.06, 0.15), Vector3(0.045, 0.09, 0.07), wood, 0.016, Vector3(-0.3, 0, 0), false, 3),  # grip
		Shapes.pbox(Vector3(0, -0.07, 0.16), Vector3(0.075, 0.085, 0.085), skin, 0.02, Vector3.ZERO, false, 3),  # right hand
		Shapes.pcyl(Vector3(0.03, -0.14, 0.30), 0.06, 0.30, shirt, Vector3(PI / 2 + 0.3, 0, 0), false, 14),  # right sleeve
	]
	Build.model(self, body)

	# the pump (forend) is its own node so it can slide back and forth
	_pump = Node3D.new()
	_pump_rest = Vector3(0, -0.012, -0.30)
	_pump.position = _pump_rest
	add_child(_pump)
	var pump_parts: Array = [
		Shapes.pbox(Vector3(0, -0.02, 0), Vector3(0.075, 0.065, 0.22), wood, 0.022, Vector3.ZERO, false, 3),
		Shapes.pbox(Vector3(0, -0.075, 0.0), Vector3(0.08, 0.07, 0.10), skin, 0.02, Vector3.ZERO, false, 3),  # left hand
		Shapes.pcyl(Vector3(-0.02, -0.17, 0.12), 0.055, 0.26, shirt, Vector3(PI / 2 + 0.5, 0, 0), false, 14),  # left sleeve
	]
	for i in 4:
		pump_parts.append(Shapes.pbox(Vector3(0, -0.012, -0.08 + i * 0.05), Vector3(0.078, 0.01, 0.012), Mats.solid(Color(0.25, 0.15, 0.08)), 0.0))
	Build.model(_pump, pump_parts)

	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.03, -0.74)
	_flash.visible = false
	var fparts: Array = [
		Shapes.psph(Vector3.ZERO, 0.08, Mats.emissive(Color(1.0, 0.8, 0.35), 3.0), Vector3(1, 1, 2.0), 8),
	]
	Build.model(_flash, fparts)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 3.5
	light.omni_range = 9.0
	_flash.add_child(light)
	add_child(_flash)


func _on_fire() -> void:
	Sfx.play_2d(self, Sfx.shotgun(), -1.0)
	# pump action: slide back, clack, slide forward, clack
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_pump, "position:z", _pump_rest.z + 0.13, 0.16)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.pump(), -4.0))
	tw.tween_property(_pump, "position:z", _pump_rest.z, 0.16)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.pump(), -4.0))
