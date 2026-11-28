class_name Pistol
extends Weapon
## Light, accurate, fast: hold the button to keep firing.


func _init() -> void:
	display_name = "PISTOL"
	damage = 1
	fire_interval = 0.28
	automatic = true
	impulse = 2.0


func _build_model() -> void:
	scale = Vector3.ONE * 0.8
	var metal := Mats.solid(Color(0.40, 0.41, 0.46))
	var dark := Mats.solid(Color(0.14, 0.14, 0.16))
	var skin := Mats.solid(Color(0.85, 0.65, 0.50))
	var shirt := Mats.solid(Color(0.92, 0.92, 0.95))
	var parts: Array = [
		Shapes.pbox(Vector3(0, 0.03, -0.10), Vector3(0.05, 0.055, 0.26), metal, 0.012, Vector3.ZERO, false, 3),  # slide
		Shapes.pcyl(Vector3(0, 0.028, -0.235), 0.011, 0.03, dark, Vector3(PI / 2, 0, 0), false, 10),  # muzzle
		Shapes.pbox(Vector3(0, 0.063, -0.21), Vector3(0.01, 0.012, 0.012), dark, 0.0),  # front sight
		Shapes.pbox(Vector3(0, 0.063, -0.005), Vector3(0.024, 0.012, 0.012), dark, 0.0),  # rear sight
		Shapes.pbox(Vector3(0, -0.01, -0.07), Vector3(0.045, 0.04, 0.2), dark, 0.012, Vector3.ZERO, false, 2),  # frame
		Shapes.pbox(Vector3(0, -0.04, -0.07), Vector3(0.012, 0.02, 0.07), dark, 0.0),  # guard (front)
		Shapes.pbox(Vector3(0, -0.07, -0.045), Vector3(0.012, 0.012, 0.07), dark, 0.0),  # guard (bottom)
		Shapes.pbox(Vector3(0, -0.055, -0.045), Vector3(0.008, 0.03, 0.012), metal, 0.0),  # trigger
		Shapes.pbox(Vector3(0, -0.08, 0.0), Vector3(0.042, 0.115, 0.058), dark, 0.014, Vector3(-0.2, 0, 0), false, 3),  # grip
		Shapes.pbox(Vector3(0, -0.07, 0.03), Vector3(0.075, 0.085, 0.09), skin, 0.02, Vector3.ZERO, false, 3),  # hand
		Shapes.pbox(Vector3(0.045, -0.055, -0.01), Vector3(0.025, 0.03, 0.05), skin, 0.01),  # thumb
		Shapes.pcyl(Vector3(0.02, -0.13, 0.20), 0.06, 0.30, shirt, Vector3(PI / 2 + 0.3, 0, 0), false, 14),  # sleeve
	]
	Build.model(self, parts)

	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.03, -0.27)
	_flash.visible = false
	var fparts: Array = [
		Shapes.psph(Vector3.ZERO, 0.05, Mats.emissive(Color(1.0, 0.85, 0.4), 3.0), Vector3(1, 1, 1.6), 8),
	]
	Build.model(_flash, fparts)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 2.0
	light.omni_range = 6.0
	_flash.add_child(light)
	add_child(_flash)


func _on_fire() -> void:
	Sfx.play_2d(self, Sfx.shot(), -4.0)
