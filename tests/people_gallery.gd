extends Node3D
## Line-up of random workers. SHOT_DIR=... godot --path . res://tests/people_gallery.tscn


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.3, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 25, 0)
	add_child(light)
	Build.box(self, Vector3(0, -0.5, 0), Vector3(40, 1, 40), Mats.carpet())
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7
	for row in 2:
		for i in 8:
			var kind := "business" if row == 0 else "programmer"
			var p := Person.create(Look.random(rng, kind), Person.Mode.STAND, "stand")
			p.position = Vector3(-7.0 + i * 2.0, 0, -row * 2.2)
			p.rotation.y = 0.15 * (i - 4) * 0.2
			add_child(p)
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.position = Vector3(0, 1.5, 9.5)
	cam.look_at(Vector3(0, 1.0, -1))
	await get_tree().create_timer(0.8).timeout
	var out := OS.get_environment("SHOT_DIR")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/people_all.png")
	# close-ups of a business pair and two programmers
	for pair in [[3, 0], [4, 1]]:
		cam.fov = 30
		cam.position = Vector3(-7.0 + pair[0] * 2.0 + 1.0, 1.35, 4.5 - pair[1] * 2.2)
		cam.look_at(Vector3(-7.0 + pair[0] * 2.0 + 1.0, 1.1, -pair[1] * 2.2))
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/people_close_%d.png" % [out, pair[1]])
	get_tree().quit()
