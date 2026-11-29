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

	# every kind of breakable thing, in rows
	var i := 0
	for k in Destructible.Kind.values():
		var d := Destructible.create(k)
		var row := i / 7
		d.position = Vector3(-4.2 + (i % 7) * 1.4, 0.0, -row * 1.6)
		if k == Destructible.Kind.CLOCK or k == Destructible.Kind.LIGHT:
			d.position.y = 0.8
		if k == Destructible.Kind.POSTER or k == Destructible.Kind.WHITEBOARD:
			d.position.y = 0.6
		add_child(d)
		i += 1
	for v in 5:  # the five monitor screens
		var m := Destructible.create(Destructible.Kind.MONITOR, v)
		m.position = Vector3(-2.8 + v * 1.4, 0.0, 1.9)
		add_child(m)
	var desk := Desk.create(1.6, 0.8, 1, true)
	desk.position = Vector3(3.2, 0, -5.0)
	add_child(desk)

	var cam := Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.position = Vector3(0.8, 3.2, 5.5)
	cam.look_at(Vector3(0.8, 0.4, -1.6))
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_props.png")

	# close-up of the five monitor screens
	cam.position = Vector3(0.0, 0.95, 5.0)
	cam.look_at(Vector3(0.0, 0.4, 1.9))
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/gallery_chair.png")

	# weapons, viewed as in-game (hip pose and aimed down the sights)
	for c in get_children():
		if c is Destructible or c is Desk:
			c.queue_free()
	cam.fov = 72.0
	cam.position = Vector3(0, 1.5, 0)
	cam.rotation = Vector3.ZERO
	Quest.set_armed(true)
	var holder := Weapons.new()
	holder.add_child(Pistol.new())
	holder.add_child(Shotgun.new())
	holder.add_child(GrenadeWeapon.new())
	cam.add_child(holder)
	var out := OS.get_environment("SHOT_DIR")
	for w in 3:
		holder.select(w)
		for aimed in [false, true]:
			holder.force_aim = aimed
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/gallery_%s_%s.png" % [out, ["pistol", "shotgun", "grenade"][w], "ads" if aimed else "hip"])
	get_tree().quit()
