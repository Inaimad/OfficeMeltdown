extends Node3D
## Model gallery: every prop kind + both weapons close up. SHOT_DIR=... godot --path . res://tests/gallery.tscn


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.3, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.92)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	Build.box(self, Vector3(0, -0.5, 0), Vector3(20, 1, 20), Mats.carpet())

	var x := -3.0
	for k in [Destructible.Kind.MONITOR, Destructible.Kind.COMPUTER, Destructible.Kind.PHONE, Destructible.Kind.CHAIR, Destructible.Kind.COPIER]:
		var d := Destructible.create(k)
		d.position = Vector3(x, 0, 0)
		add_child(d)
		x += 1.3
	var desk := Desk.create(1.6, 0.8, 1, true)
	desk.position = Vector3(1.6, 0, -1.8)
	add_child(desk)

	var cam := Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.position = Vector3(0.4, 1.3, 3.2)
	cam.look_at(Vector3(0.4, 0.4, 0))
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_props.png")

	# top-down look at a chair
	cam.position = Vector3(1.0, 1.6, 1.0)
	cam.look_at(Vector3(1.0, 0.0, 0.0))
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_chair.png")

	# weapons, viewed as in-game but with a plain background
	for c in get_children():
		if c is Destructible or c is Desk:
			c.queue_free()
	cam.position = Vector3(0, 1.5, 0)
	cam.rotation = Vector3.ZERO
	var holder := Weapons.new()
	holder.add_child(Pistol.new())
	holder.add_child(Shotgun.new())
	cam.add_child(holder)
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_pistol.png")
	holder.select(1)
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_shotgun.png")
	get_tree().quit()
