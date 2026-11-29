class_name Shotgun
extends Weapon
## Pump-action 12-gauge in the style of a Mossberg 500/590: ventilated heat shield, magazine tube with
## cap, grooved pump forend riding on two action bars, ghost-ring rear sight with a blade front sight,
## tang safety, synthetic stock. 8 pellets per blast, heavy damage. One shot per click; the pump (and
## the left hand holding it) slides back and forth after every shot.
##
## Model space: origin = bore axis at the middle of the receiver, -Z = muzzle direction.

const SIGHT_HEIGHT := 0.0495  # ghost-ring centre / front bead above the bore axis
const RING_Z := 0.10  # where the rear sight sits

var _pump: Node3D


func _init() -> void:
	display_name = "SHOTGUN"
	damage = 2
	pellets = 8
	fire_interval = 0.95
	automatic = false
	impulse = 1.5
	recoil_back = 0.14
	recoil_pitch = 0.30
	hip_spread_deg = 5.0  # the pellet cone shown by the crosshair
	ads_spread_deg = 2.4
	move_spread_deg = 2.0
	air_spread_deg = 3.0
	bloom_per_shot = 0.0
	bloom_max = 0.0
	rest_pos = Vector3(0.11, -0.09, -0.38)
	ads_pos = Vector3(0.0, -SIGHT_HEIGHT, -0.42)
	ads_fov_factor = 0.8
	dismembers = true  # a blast tears off whatever it hits
	mag_size = 8  # the 590's eight-shell tube
	start_reserve = 32
	shell_reload = true
	shell_time = 0.6
	reload_rot = Vector3(0.4, 0.0, -0.45)


func _build_model() -> void:
	var blued := Mats.solid(Color(0.13, 0.14, 0.16))
	var receiver_mat := Mats.solid(Color(0.17, 0.18, 0.20))
	var steel := Mats.solid(Color(0.45, 0.46, 0.50))
	var dark := Mats.solid(Color(0.035, 0.035, 0.04))
	var synthetic := Mats.solid(Color(0.075, 0.075, 0.085))
	var rubber := Mats.solid(Color(0.03, 0.03, 0.035))
	var red := Mats.solid(Color(0.8, 0.12, 0.1))
	var white := Mats.solid(Color(0.96, 0.96, 0.92))
	var skin := Hands.skin()
	var along_z := Vector3(PI / 2, 0, 0)
	var parts: Array = []

	# --- barrel, heat shield with vent slots, magazine tube + cap, barrel clamp
	parts.append(Shapes.pcyl(Vector3(0, 0, -0.36), 0.0105, 0.52, blued, along_z, false, 16))
	parts.append(Shapes.pcyl(Vector3(0, 0, -0.623), 0.0118, 0.01, steel, along_z, false, 16))  # muzzle crown
	parts.append(Shapes.pcyl(Vector3(0, 0, -0.34), 0.0158, 0.30, blued, along_z, false, 18))  # heat shield
	for i in 7:
		parts.append(Shapes.pbox(Vector3(0, 0.0160, -0.47 + i * 0.04), Vector3(0.0045, 0.0022, 0.022), dark, 0.0))
		for sx in [-1.0, 1.0]:
			parts.append(Shapes.pbox(Vector3(sx * 0.0157, 0.004, -0.47 + i * 0.04), Vector3(0.0022, 0.0045, 0.022), dark, 0.0))
	parts.append(Shapes.pcyl(Vector3(0, -0.0258, -0.33), 0.0096, 0.46, blued, along_z, false, 14))  # magazine tube
	parts.append(Shapes.pcyl(Vector3(0, -0.0258, -0.572), 0.0118, 0.022, steel, along_z, false, 14))  # magazine cap
	parts.append(Shapes.pbox(Vector3(0, -0.0115, -0.55), Vector3(0.030, 0.056, 0.012), blued, 0.004, Vector3.ZERO, false, 2))

	# --- sights: blade + bead in front, ghost ring behind
	parts.append(Shapes.pbox(Vector3(0, 0.0285, -0.585), Vector3(0.0042, 0.036, 0.012), blued, 0.001))
	parts.append(Shapes.psph(Vector3(0, SIGHT_HEIGHT, -0.585), 0.0036, white, Vector3.ONE, 8))
	parts.append(Shapes.pbox(Vector3(0, 0.0375, RING_Z), Vector3(0.012, 0.012, 0.03), receiver_mat, 0.002))
	parts.append(Shapes.ptorus(Vector3(0, SIGHT_HEIGHT, RING_Z), 0.0062, 0.0118, dark, Vector3(PI / 2, 0, 0)))
	for sx in [-1.0, 1.0]:  # protective ears
		parts.append(Shapes.pbox(Vector3(sx * 0.0135, 0.045, RING_Z), Vector3(0.0035, 0.016, 0.014), receiver_mat, 0.001))

	# --- receiver, ejection port, release button, tang safety
	parts.append(Shapes.pbox(Vector3(0, -0.003, 0.03), Vector3(0.042, 0.062, 0.26), receiver_mat, 0.008, Vector3.ZERO, false, 3))
	parts.append(Shapes.pbox(Vector3(0.0212, 0.012, 0.03), Vector3(0.0016, 0.022, 0.075), dark, 0.0))
	parts.append(Shapes.pbox(Vector3(-0.0212, -0.004, -0.04), Vector3(0.0016, 0.004, 0.11), dark, 0.0))  # panel line
	parts.append(Shapes.pcyl(Vector3(-0.0225, -0.022, -0.052), 0.0055, 0.004, steel, Vector3(0, 0, PI / 2), false, 10))  # slide release
	parts.append(Shapes.pbox(Vector3(0, 0.0345, 0.145), Vector3(0.016, 0.007, 0.03), dark, 0.002))  # tang safety
	parts.append(Shapes.pcyl(Vector3(0, 0.0385, 0.155), 0.0028, 0.002, red, Vector3.ZERO, false, 8))
	# trigger guard + trigger
	parts.append(Shapes.pbox(Vector3(0, -0.052, 0.012), Vector3(0.007, 0.036, 0.007), receiver_mat, 0.002))
	parts.append(Shapes.pbox(Vector3(0, -0.0705, 0.052), Vector3(0.007, 0.007, 0.087), receiver_mat, 0.002))
	parts.append(Shapes.pbox(Vector3(0, -0.052, 0.092), Vector3(0.007, 0.036, 0.007), receiver_mat, 0.002))
	parts.append(Shapes.pbox(Vector3(0, -0.052, 0.04), Vector3(0.006, 0.022, 0.007), steel, 0.0015, Vector3(0.25, 0, 0)))

	# --- synthetic stock: wrist, comb, butt, rubber recoil pad
	parts.append(Shapes.pbox(Vector3(0, -0.03, 0.19), Vector3(0.038, 0.056, 0.12), synthetic, 0.012, Vector3.ZERO, false, 3))
	parts.append(Shapes.pbox(Vector3(0, -0.062, 0.34), Vector3(0.042, 0.082, 0.24), synthetic, 0.016, Vector3(0.16, 0, 0), false, 3))
	parts.append(Shapes.pbox(Vector3(0, -0.08, 0.455), Vector3(0.044, 0.1, 0.02), rubber, 0.006, Vector3(0.16, 0, 0)))
	parts.append(Shapes.pbox(Vector3(-0.0215, -0.06, 0.32), Vector3(0.0016, 0.04, 0.12), Mats.solid(Color(0.1, 0.1, 0.11)), 0.0, Vector3(0.16, 0, 0)))  # checkering panel
	parts.append(Shapes.pcyl(Vector3(-0.0215, -0.085, 0.4), 0.006, 0.01, steel, Vector3(0, 0, PI / 2), false, 8))  # sling stud

	# --- right hand around the wrist of the stock (fingers wrap under it, thumb over the top)
	for i in 4:
		var z := 0.15 + i * 0.0185
		parts.append_array(Hands.limb([Vector3(0.026, -0.012, z), Vector3(0.024, -0.05, z), Vector3(0.002, -0.066, z), Vector3(-0.022, -0.05, z), Vector3(-0.026, -0.022, z)], 0.0086 - i * 0.0004, skin, 8))
	parts.append(Shapes.pbox(Vector3(0.03, -0.028, 0.205), Vector3(0.016, 0.07, 0.07), skin, 0.01, Vector3.ZERO, false, 3))  # palm
	parts.append_array(Hands.limb([Vector3(0.028, -0.006, 0.22), Vector3(0.012, 0.016, 0.205), Vector3(-0.016, 0.01, 0.19), Vector3(-0.026, -0.004, 0.18)], 0.0098, skin, 8, 0.0088))  # thumb
	parts.append_array(Hands.forearm(Vector3(0.034, -0.05, 0.235), Vector3(0.09, -0.21, 0.36)))

	Build.model(self, parts)

	# --- pump: forend with grip rings, two action bars, and the left hand + forearm holding it
	_pump = Node3D.new()
	add_child(_pump)
	var pump_parts: Array = []
	pump_parts.append(Shapes.pbox(Vector3(0, -0.0258, -0.345), Vector3(0.052, 0.052, 0.20), synthetic, 0.014, Vector3.ZERO, false, 3))
	for i in 7:  # grip grooves
		pump_parts.append(Shapes.pbox(Vector3(0, -0.0258, -0.425 + i * 0.026), Vector3(0.0535, 0.0535, 0.005), dark, 0.0))
	for sx in [-1.0, 1.0]:  # action bars
		pump_parts.append(Shapes.pcyl(Vector3(sx * 0.0165, -0.0258, -0.18), 0.0042, 0.14, steel, along_z, false, 8))
	# left hand: palm under the forend, fingers wrap up the right side, thumb along the left
	pump_parts.append(Shapes.pbox(Vector3(-0.004, -0.064, -0.345), Vector3(0.052, 0.022, 0.09), skin, 0.01, Vector3.ZERO, false, 3))
	for i in 4:
		var z := -0.39 + i * 0.0185
		pump_parts.append_array(Hands.limb([Vector3(-0.024, -0.052, z), Vector3(-0.004, -0.058, z), Vector3(0.022, -0.046, z), Vector3(0.032, -0.022, z), Vector3(0.028, -0.004, z)], 0.0085 - i * 0.0004, skin, 8))
	pump_parts.append_array(Hands.limb([Vector3(-0.026, -0.058, -0.29), Vector3(-0.033, -0.034, -0.31), Vector3(-0.032, -0.016, -0.35), Vector3(-0.024, -0.002, -0.385)], 0.0102, skin, 8, 0.0088))
	pump_parts.append_array(Hands.forearm(Vector3(-0.022, -0.066, -0.285), Vector3(-0.2, -0.3, -0.1), true, 1.5, 0.15))  # rolled-up sleeve: a natural-looking bare forearm  # a thick forearm that leaves the frame quickly
	Build.model(_pump, pump_parts)

	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.0, -0.65)
	_flash.visible = false
	var fparts: Array = [Shapes.psph(Vector3.ZERO, 0.08, Mats.emissive(Color(1.0, 0.8, 0.35), 3.0), Vector3(1, 1, 2.0), 8)]
	Build.model(_flash, fparts)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 3.5
	light.omni_range = 9.0
	_flash.add_child(light)
	add_child(_flash)


func _on_shell_loaded() -> void:
	Sfx.play_2d(self, Sfx.shell_in(), -3.0)
	var tw := create_tween()  # the pump hand dips with each shell
	tw.tween_property(_pump, "position:z", 0.03, 0.08)
	tw.tween_property(_pump, "position:z", 0.0, 0.1)


func _on_reload_start() -> void:
	Sfx.play_2d(self, Sfx.click(), -6.0)


func _on_reload_end() -> void:
	Sfx.play_2d(self, Sfx.pump(), -4.0)


func _on_fire() -> void:
	Sfx.play_2d(self, Sfx.shotgun(), -1.0)
	# pump action: slide back, clack, slide forward, clack
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(_pump, "position:z", 0.13, 0.16)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.pump(), -4.0))
	tw.tween_property(_pump, "position:z", 0.0, 0.16)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.pump(), -4.0))
