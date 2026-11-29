class_name Interactable
extends StaticBody3D
## Something you can use with E: a button, a handle. Looking at it within reach shows "[E] ..." in the HUD.

var prompt := "USE"
var action := Callable()
var prompt_fn := Callable()  # optional: returns the prompt text (empty = nothing to use right now)


func _init() -> void:
	collision_layer = 1
	add_to_group("interactable")


func interact_prompt() -> String:
	if prompt_fn.is_valid():
		return str(prompt_fn.call())
	return prompt


func interact(player: Node) -> void:
	if action.is_valid():
		action.call(player)


## A small box (collision + optional visible mesh) at the origin of the returned node.
## `layer` 4 = a use-only volume: the use-ray sees it but bullets and grenades pass through.
static func create(size: Vector3, p_prompt: String, p_action: Callable, mat: Material = null, layer := 1) -> Interactable:
	var i := Interactable.new()
	i.collision_layer = layer
	i.prompt = p_prompt
	i.action = p_action
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	i.add_child(cs)
	if mat != null:
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.rbox(size, 0.004, 1)
		mi.material_override = mat
		i.add_child(mi)
	return i
