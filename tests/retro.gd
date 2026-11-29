extends Node
## Retro look test: with F9 on the 3D view really is chunky and limited to a 248-colour palette.
##   SHOT_DIR=/some/dir godot --path . res://tests/retro.tscn

var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _grab(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OS.get_environment("SHOT_DIR"), name])
	return img


## Distinct colours and the share of horizontally adjacent pixels that are equal, in a window of the 3D view.
func _stats(img: Image) -> Dictionary:
	var colors := {}
	var same := 0
	var total := 0
	for y in range(130, 560, 3):
		var prev := Color.BLACK
		for x in range(330, 960, 1):
			var c := img.get_pixel(x, y)
			colors[c.to_rgba32()] = true
			if x > 330:
				total += 1
				same += 1 if c == prev else 0
			prev = c
	return {"colors": colors.size(), "same": float(same) / float(total)}


func _run() -> void:
	var level: Node3D = load("res://scenes/levels/level_01.tscn").instantiate()
	level.armed_at_start = true
	level.spawn_people = true
	add_child(level)
	await _wait(1.0)
	var post: RetroPost = level.find_children("*", "RetroPost", false, false)[0]
	var player: Player = level.get_node("Player")
	player.global_position = Vector3(0, 0.05, 11.5)
	await _wait(0.5)

	Game.retro = true
	post._apply()
	await _wait(0.3)
	var on := _stats(await _grab("30_retro_on"))
	_check(post.pixel_size() >= 3.0, "pixels are chunky (%d px blocks at 720p, ~%d rows)" % [post.pixel_size(), 720 / post.pixel_size()])
	_check(on.colors <= 250, "the 3D view uses a limited palette of at most 248 colours (%d)" % on.colors)
	_check(on.same > 0.6, "and is blocky (%.0f%% of neighbouring pixels identical)" % (on.same * 100.0))

	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F9
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.4)
	_check(not Game.retro, "F9 switches the look off")
	var off := _stats(await _grab("31_retro_off"))
	_check(off.colors > on.colors * 10 and off.same < on.same - 0.1, "the modern look is smooth (%d colours vs %d)" % [off.colors, on.colors])
	Input.parse_input_event(ev)
	await _wait(0.3)
	_check(Game.retro, "F9 switches it back on")

	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_F10
	ev2.pressed = true
	Input.parse_input_event(ev2)
	await _wait(0.4)
	var chunky := post.pixel_size()
	await _grab("32_retro_chunky")
	Input.parse_input_event(ev2)
	await _wait(0.4)
	var fine := post.pixel_size()
	await _grab("33_retro_fine")
	_check(chunky > fine, "F10 cycles the pixel size (%d px, then %d px)" % [chunky, fine])
	Input.parse_input_event(ev2)
	await _wait(0.3)

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
