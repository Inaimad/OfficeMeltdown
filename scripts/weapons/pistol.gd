class_name Pistol
extends Weapon
## A compact striker-fired 9 mm pistol (Glock-style: blocky slide with serrations, polymer frame with
## finger grooves, trigger safety, accessory rail) held in both hands. Hold the button to keep firing.
##
## Model space: origin = bore axis at the rear of the slide, -Z = muzzle direction.

const GRIP_TILT := 0.38  # radians the grip leans back
const SIGHT_HEIGHT := 0.029  # top of the sights above the bore axis


func _init() -> void:
	display_name = "PISTOL"
	damage = 1
	fire_interval = 0.28
	automatic = true
	impulse = 2.0
	hip_spread_deg = 2.2
	ads_spread_deg = 0.0
	move_spread_deg = 1.6
	air_spread_deg = 2.6
	bloom_per_shot = 0.9
	bloom_max = 2.6
	rest_pos = Vector3(0.10, -0.075, -0.30)
	ads_pos = Vector3(0.0, -SIGHT_HEIGHT, -0.28)  # rear and front sight line up with the screen centre
	ads_fov_factor = 0.82
	mag_size = 17  # a 9 mm Glock 17 magazine
	start_reserve = 85  # five spare magazines
	reload_time = 1.9
	reload_rot = Vector3(0.3, 0.0, -0.55)


func _build_model() -> void:
	var slide := Mats.solid(Color(0.17, 0.18, 0.20))
	var polymer := Mats.solid(Color(0.09, 0.09, 0.10))
	var groove := Mats.solid(Color(0.035, 0.035, 0.04))
	var steel := Mats.solid(Color(0.42, 0.43, 0.47))
	var white := Mats.solid(Color(0.96, 0.96, 0.92))
	var skin := Hands.skin()
	var rot := Vector3(-GRIP_TILT, 0, 0)
	var gxf := Transform3D(Basis.from_euler(rot), Vector3(0, -0.0688, 0.0145))  # grip box centre / orientation
	var parts: Array = []

	# --- slide
	parts.append(Shapes.pbox(Vector3(0, 0.005, -0.1), Vector3(0.028, 0.034, 0.2), slide, 0.005, Vector3.ZERO, false, 3))
	parts.append(Shapes.pcyl(Vector3(0, 0.0, -0.206), 0.0058, 0.012, steel, Vector3(PI / 2, 0, 0), false, 12))  # barrel tip
	for i in 5:  # front serrations
		parts.append(Shapes.pbox(Vector3(0, 0.004, -0.185 + i * 0.007), Vector3(0.0286, 0.028, 0.0022), groove, 0.0))
	for i in 6:  # rear serrations
		parts.append(Shapes.pbox(Vector3(0, 0.004, -0.052 + i * 0.007), Vector3(0.0286, 0.028, 0.0022), groove, 0.0))
	parts.append(Shapes.pbox(Vector3(0.0141, 0.012, -0.085), Vector3(0.0014, 0.012, 0.04), groove, 0.0))  # ejection port
	parts.append(Shapes.pbox(Vector3(0, 0.0225, -0.1), Vector3(0.012, 0.0012, 0.14), groove, 0.0))  # top flat

	# --- sights: dot front sight, notched rear sight
	parts.append(Shapes.pbox(Vector3(0, 0.0255, -0.178), Vector3(0.005, 0.007, 0.014), groove, 0.0))
	parts.append(Shapes.pcyl(Vector3(0, 0.0262, -0.1707), 0.0017, 0.002, white, Vector3(PI / 2, 0, 0), false, 8))
	for sx in [-1.0, 1.0]:
		parts.append(Shapes.pbox(Vector3(sx * 0.0078, 0.0255, -0.012), Vector3(0.0075, 0.007, 0.010), groove, 0.0))
	parts.append(Shapes.pbox(Vector3(0, 0.0235, -0.012), Vector3(0.024, 0.003, 0.010), groove, 0.0))

	# --- polymer frame: dust cover with accessory rail, rear frame, beavertail
	parts.append(Shapes.pbox(Vector3(0, -0.0155, -0.125), Vector3(0.0265, 0.017, 0.10), polymer, 0.004, Vector3.ZERO, false, 2))
	parts.append(Shapes.pbox(Vector3(0, -0.0235, -0.14), Vector3(0.0268, 0.003, 0.003), groove, 0.0))
	parts.append(Shapes.pbox(Vector3(0, -0.0235, -0.115), Vector3(0.0268, 0.003, 0.003), groove, 0.0))
	parts.append(Shapes.pbox(Vector3(0, -0.0165, -0.035), Vector3(0.0265, 0.019, 0.07), polymer, 0.004))
	parts.append(Shapes.pbox(Vector3(0, -0.011, 0.016), Vector3(0.0265, 0.016, 0.03), polymer, 0.006, Vector3(0.12, 0, 0)))
	# controls (left side)
	parts.append(Shapes.pbox(Vector3(-0.0155, -0.0045, -0.058), Vector3(0.004, 0.007, 0.03), steel, 0.0015))  # slide stop
	parts.append(Shapes.pcyl(Vector3(-0.0148, -0.012, -0.095), 0.0045, 0.004, steel, Vector3(0, 0, PI / 2), false, 10))  # takedown lever
	parts.append(Shapes.pcyl(Vector3(-0.0150, -0.040, -0.026), 0.0048, 0.004, steel, Vector3(0, 0, PI / 2), false, 10))  # mag release

	# --- trigger guard + trigger with its safety blade
	parts.append(Shapes.pbox(Vector3(0, -0.0395, -0.082), Vector3(0.0075, 0.034, 0.0065), polymer, 0.002))
	parts.append(Shapes.pbox(Vector3(0, -0.0545, -0.052), Vector3(0.0075, 0.0065, 0.062), polymer, 0.002))
	parts.append(Shapes.pbox(Vector3(0, -0.0345, -0.050), Vector3(0.0065, 0.024, 0.007), steel, 0.0015, Vector3(0.35, 0, 0)))
	parts.append(Shapes.pbox(Vector3(0, -0.030, -0.0545), Vector3(0.0035, 0.012, 0.003), Mats.solid(Color(0.6, 0.6, 0.64)), 0.0, Vector3(0.35, 0, 0)))

	# --- grip: leaning box, textured side panels, finger grooves, flared magazine baseplate
	parts.append(Shapes.pbox(gxf.origin, Vector3(0.0335, 0.105, 0.048), polymer, 0.006, rot, false, 3))
	for sx in [-1.0, 1.0]:
		parts.append(Shapes.pbox(gxf * Vector3(sx * 0.0168, -0.004, 0.002), Vector3(0.0014, 0.078, 0.036), groove, 0.0, rot))
	for j in 3:
		parts.append(Shapes.pbox(gxf * Vector3(0, 0.026 - j * 0.026, -0.0242), Vector3(0.030, 0.007, 0.0035), groove, 0.0, rot))
	parts.append(Shapes.pbox(gxf * Vector3(0, -0.0558, 0.001), Vector3(0.0365, 0.008, 0.054), polymer, 0.003, rot))

	# --- hands (right hand shoots, left hand supports) -----------------------------------------
	var r_fingers := [0.022, 0.003, -0.016]  # middle, ring, pinky: grip-local heights
	for i in 3:
		var y: float = r_fingers[i]
		var pts: Array = []
		for p in [Vector3(0.020, y, 0.014), Vector3(0.022, y, -0.012), Vector3(0.012, y, -0.029), Vector3(-0.012, y, -0.029), Vector3(-0.022, y, -0.016), Vector3(-0.025, y, -0.002)]:
			pts.append(gxf * p)
		parts.append_array(Hands.limb(pts, 0.0085 - i * 0.0006, skin, 8))
	parts.append(Shapes.pbox(gxf * Vector3(0.0, 0.006, 0.036), Vector3(0.037, 0.066, 0.026), skin, 0.011, rot, false, 3))  # palm
	parts.append(Shapes.pbox(gxf * Vector3(0.0, 0.05, 0.031), Vector3(0.034, 0.03, 0.03), skin, 0.012, rot, false, 3))  # web of the hand
	parts.append_array(Hands.limb([gxf * Vector3(0.022, 0.034, 0.02), gxf * Vector3(0.024, 0.036, -0.03), Vector3(0.022, -0.026, -0.1)], 0.0092, skin, 8))  # index finger along the frame
	parts.append_array(Hands.limb([gxf * Vector3(0.020, 0.044, 0.026), Vector3(0.023, -0.002, -0.015), Vector3(0.022, -0.008, -0.055)], 0.0098, skin, 8))  # right thumb
	# left hand: palm on the left of the grip, fingers wrap the front below the right hand, thumb along the frame
	parts.append(Shapes.pbox(gxf * Vector3(-0.0275, -0.012, 0.004), Vector3(0.016, 0.064, 0.046), skin, 0.008, rot, false, 3))
	var l_fingers := [-0.030, -0.046, -0.062]
	for i in 3:
		var y: float = l_fingers[i]
		var pts: Array = []
		for p in [Vector3(-0.026, y, 0.014), Vector3(-0.024, y, -0.014), Vector3(-0.012, y, -0.031), Vector3(0.012, y, -0.031), Vector3(0.023, y, -0.018), Vector3(0.025, y, -0.004)]:
			pts.append(gxf * p)
		parts.append_array(Hands.limb(pts, 0.0084 - i * 0.0007, skin, 8))
	parts.append_array(Hands.limb([gxf * Vector3(-0.030, 0.03, 0.018), Vector3(-0.026, -0.016, -0.02), Vector3(-0.024, -0.014, -0.075), Vector3(-0.022, -0.013, -0.118)], 0.0100, skin, 8, 0.0085))  # left thumb
	parts.append(Shapes.pbox(Vector3(-0.0225, -0.0045, -0.118), Vector3(0.0036, 0.002, 0.012), Mats.solid(Color(0.93, 0.80, 0.72)), 0.0))  # thumbnail
	# forearms with shirt cuffs; the left wrist wears a watch
	parts.append_array(Hands.forearm(gxf * Vector3(0.004, 0.014, 0.062), gxf * Vector3(0.004, 0.014, 0.062) + Vector3(0.05, -0.15, 0.13)))
	parts.append_array(Hands.forearm(gxf * Vector3(-0.03, -0.018, 0.058), gxf * Vector3(-0.03, -0.018, 0.058) + Vector3(-0.07, -0.15, 0.13), true))

	Build.model(self, parts)

	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.0, -0.215)
	_flash.visible = false
	var fparts: Array = [Shapes.psph(Vector3.ZERO, 0.05, Mats.emissive(Color(1.0, 0.85, 0.4), 3.0), Vector3(1, 1, 1.6), 8)]
	Build.model(_flash, fparts)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 2.0
	light.omni_range = 6.0
	_flash.add_child(light)
	add_child(_flash)


func _on_reload_start() -> void:
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.mag_out(), -4.0))
	tw.tween_interval(0.75)
	tw.tween_callback(func(): Sfx.play_2d(self, Sfx.mag_in(), -3.0))


func _on_reload_end() -> void:
	Sfx.play_2d(self, Sfx.slide(), -4.0)


func _on_fire() -> void:
	Sfx.play_2d(self, Sfx.shot(), -4.0)
