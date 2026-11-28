extends Node
## Screenshot helper: SCENE=res://scenes/intro.tscn DELAY=2 SHOT=/path/out.png godot --path . res://tests/shot.tscn


func _ready() -> void:
	var scene: PackedScene = load(OS.get_environment("SCENE"))
	add_child(scene.instantiate())
	await get_tree().create_timer(float(OS.get_environment("DELAY")) if OS.has_environment("DELAY") else 2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
	get_tree().quit()
