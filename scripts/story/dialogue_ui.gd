class_name DialogueUI
extends CanvasLayer
## The conversation box at the bottom of the screen: the speaker, what they say (typed out), and your possible answers.
## Up/Down (W/S) or 1-4 pick an answer, Enter / E / Space confirms (and skips the typing), Esc walks away.

signal closed

const TYPE_SPEED := 75.0  # characters per second

var is_open := false

var _tree: Dictionary
var _node: Dictionary
var _choices: Array = []
var _sel := 0
var _typing := 0.0
var _player: Player
var _npc: Node
var _panel: PanelContainer
var _name: Label
var _text: Label
var _choice_box: VBoxContainer
var _choice_labels: Array[Label] = []
var _hint: Label


func _ready() -> void:
	layer = 20
	add_to_group("dialogue")
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Ui.fill(root)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.05, 0.9)
	sb.border_color = Ui.COLOR_ACCENT
	sb.set_border_width_all(3)
	sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 40
	_panel.offset_right = -40
	_panel.offset_bottom = -28
	_panel.offset_top = -300
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_name = Ui.label("", 26, Ui.COLOR_ACCENT)
	box.add_child(_name)
	_text = Ui.label("", 24, Color(0.95, 0.92, 0.85))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(1100, 66)
	box.add_child(_text)
	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 4)
	box.add_child(_choice_box)
	_hint = Ui.label("UP / DOWN - SELECT    ENTER / E - CONFIRM    ESC - WALK AWAY", 16, Color(0.55, 0.55, 0.6))
	box.add_child(_hint)
	visible = false


## Opens the conversation with an NPC (the player is frozen until it ends).
func start(npc_id: String, npc_name: String, npc: Node, player: Player) -> void:
	if is_open:
		return
	_tree = Dialogues.tree(npc_id)
	_npc = npc
	_player = player
	if _player != null:
		_player.locked = true
	if npc != null and "talking" in npc:
		npc.talking = true
	is_open = true
	visible = true
	_name.text = npc_name
	Sfx.play_2d(self, Sfx.click(), -4.0)
	_go(Dialogues.start_node(npc_id))


func _go(id: String) -> void:
	_node = _tree[id]
	_text.text = _node.text
	_text.visible_characters = 0
	_typing = 0.0
	_choices = _node.get("choices", [])
	if _choices.is_empty():
		_choices = [{"text": "[Leave]", "next": "", "do": ""}]
	_sel = 0
	_rebuild_choices()
	_choice_box.visible = false


func _rebuild_choices() -> void:
	for c in _choice_labels:
		_choice_box.remove_child(c)
		c.queue_free()
	_choice_labels.clear()
	for i in _choices.size():
		var l := Ui.label("", 22, Ui.COLOR_TEXT)
		_choice_box.add_child(l)
		_choice_labels.append(l)
	_refresh_choices()


func _refresh_choices() -> void:
	for i in _choices.size():
		var l := _choice_labels[i]
		l.text = ("> " if i == _sel else "  ") + "%d. %s" % [i + 1, _choices[i].text]
		l.add_theme_color_override("font_color", Ui.COLOR_ACCENT if i == _sel else Ui.COLOR_TEXT)


func _process(delta: float) -> void:
	if not is_open:
		return
	if not typing_done():
		_typing += delta * TYPE_SPEED
		_text.visible_characters = int(_typing)
		if typing_done():
			_choice_box.visible = true
	elif _npc != null and is_instance_valid(_npc) and _player != null:
		pass


func typing_done() -> bool:
	return _typing >= float(_text.text.length())


func finish_typing() -> void:
	_typing = float(_text.text.length())
	_text.visible_characters = -1
	_choice_box.visible = true


func current_text() -> String:
	return _text.text


func choice_texts() -> Array:
	return _choices.map(func(c): return c.text)


func select(i: int) -> void:
	if _choices.is_empty():
		return
	_sel = wrapi(i, 0, _choices.size())
	_refresh_choices()
	Sfx.play_2d(self, Sfx.click(), -10.0)


## Confirms the highlighted answer (or finishes the typing first).
func confirm() -> void:
	if not typing_done():
		finish_typing()
		return
	choose(_sel)


func choose(i: int) -> void:
	if not is_open or i < 0 or i >= _choices.size():
		return
	var c: Dictionary = _choices[i]
	if str(c.get("do", "")) != "":
		Dialogues.run_action(c.do)
	var next := str(c.get("next", ""))
	if next == "":
		close()
	else:
		_go(next)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if _player != null and is_instance_valid(_player):
		_player.locked = false
	if _npc != null and is_instance_valid(_npc) and "talking" in _npc:
		_npc.talking = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			_key(event as InputEventKey)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_UP, KEY_W:
			if typing_done():
				select(_sel - 1)
		KEY_DOWN, KEY_S:
			if typing_done():
				select(_sel + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE:
			confirm()
		KEY_ESCAPE:
			close()
		_:
			if e.keycode >= KEY_1 and e.keycode <= KEY_9 and typing_done():
				var i: int = e.keycode - KEY_1
				if i < _choices.size():
					select(i)
					choose(i)
