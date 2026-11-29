extends Node
## The mission: talk to the guard (get the card), find your desk, work in the spreadsheet, and the finale.
##   SHOT_DIR=/some/dir godot --path . res://tests/story.tscn

var _failures := 0
var _out := ""
var _level: Node3D
var _player: Player


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		_failures += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _stand(pos: Vector3, look_at: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.05, pos.z)
	_player.velocity = Vector3.ZERO
	var eye := _player.global_position + Vector3(0, 1.55, 0)
	_player.look_at(Vector3(look_at.x, _player.global_position.y, look_at.z))
	_player.head.rotation.x = atan2(look_at.y - eye.y, Vector2(look_at.x - eye.x, look_at.z - eye.z).length())
	_player._update_interaction()


func _key(ui: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ui._input(ev)


func _run() -> void:
	seed(11)
	_out = OS.get_environment("SHOT_DIR") if OS.has_environment("SHOT_DIR") else "user://"
	_level = load("res://scenes/levels/level_01.tscn").instantiate()
	add_child(_level)
	await _frames(10)
	_player = _level.get_node("Player")
	var weapons: Weapons = _player.get_node("Head/Camera3D/Weapons")
	var dlg := get_tree().get_first_node_in_group("dialogue") as DialogueUI
	var ss := get_tree().get_first_node_in_group("spreadsheet") as SpreadsheetUI
	var finale := get_tree().get_first_node_in_group("finale") as Finale
	var hud := get_tree().get_first_node_in_group("hud")

	# --- the beginning: lobby, no card, objective
	_check(Quest.stage == Quest.Stage.TALK_TO_GUARD and not Quest.has_card, "the mission starts: talk to the guard")
	_check(Quest.objective().contains("GUARD"), "the objective says so (%s)" % Quest.objective())
	_check(Quest.guard != null and Quest.desk != null, "the guard and your desk exist")
	_check(dlg != null and ss != null and finale != null, "conversation box, spreadsheet and finale are in the level")
	var pistol: Pistol = weapons.get_node("Pistol")
	var shotgun: Shotgun = weapons.get_node("Shotgun")
	var grenade: GrenadeWeapon = weapons.get_node("Grenade")
	_check(not Quest.armed and not pistol.visible and not shotgun.visible and not grenade.visible and not pistol.active, "at the start you have no weapon")
	weapons.select(1)
	_check(not shotgun.visible and not shotgun.active, "(selecting one does nothing)")
	weapons.select(0)
	_check(not weapons._card.visible, "and no card yet either")
	await _wait(0.3)
	await _shot("80_start_lobby")

	# --- talk to the guard
	var g: Person = Quest.guard
	var gpos := g.global_position
	_stand(gpos + Vector3(-1.6, 0, 0), gpos + Vector3(0, 1.45, 0))
	_check(_player._prompt == "[E] TALK TO SECURITY GUARD", "looking at the guard: %s" % _player._prompt)
	_player.interact()
	await _frames(2)
	_check(dlg.is_open and _player.locked, "E opens the conversation and freezes you")
	_check(dlg.current_text().begins_with("Halt."), "the guard speaks first (%s)" % dlg.current_text().left(30))
	_check(dlg.choice_texts().size() == 3, "you get three answers")
	await _wait(0.2)
	await _shot("81_dialogue_start")
	var p0 := _player.global_position
	Input.action_press("move_forward")
	await _wait(0.4)
	Input.action_release("move_forward")
	_check(_player.global_position.distance_to(p0) < 0.05, "you cannot walk away while talking")
	# keyboard: Down, Up, Enter go through the same code path
	dlg.finish_typing()
	_key(dlg, KEY_DOWN)
	_check(dlg._sel == 1, "Down moves the selection")
	_key(dlg, KEY_UP)
	_key(dlg, KEY_ENTER)  # "I'm the new hire"
	_check(dlg.current_text().begins_with("New hire."), "Enter picks the answer (%s)" % dlg.current_text().left(24))
	dlg.finish_typing()
	_key(dlg, KEY_1)  # "No. That's why I'm talking to you."
	_check(dlg.current_text().begins_with("Policy says"), "number keys pick answers too")
	dlg.finish_typing()
	await _shot("82_dialogue_choices")
	dlg.choose(1)  # 'Anonymous'
	_check(dlg.current_text().begins_with("'Anonymous.'"), "a different answer leads to a different reply")
	dlg.finish_typing()
	dlg.choose(0)  # Kowalski
	dlg.finish_typing()
	_check(not Quest.has_card, "no card yet")
	dlg.choose(0)  # take the card
	_check(Quest.has_card and Quest.stage == Quest.Stage.FIND_DESK, "the guard hands over the access card -> objective: find your desk")
	_check(Quest.objective().contains("DESK"), "new objective: %s" % Quest.objective())
	dlg.finish_typing()
	dlg.choose(1)  # bye
	await _frames(2)
	_check(not dlg.is_open and not _player.locked, "the conversation ends and you can move again")
	_check(weapons._card.visible and not pistol.visible, "the access card is in your hand (still no weapon)")
	await _wait(0.8)
	await _shot("81b_card_in_hand")

	# --- others have something to say too
	var worker: Person = null
	for p in get_tree().get_nodes_in_group("people"):
		if (p as Person).npc_id == "worker" and (p as Person).mode == Person.Mode.STAND:
			worker = p
			break
	_check(worker != null, "workers can be talked to")
	if worker != null:
		_stand(worker.global_position + Vector3(0, 0, 1.4), worker.global_position + Vector3(0, 1.45, 0))
		_check(_player._prompt.begins_with("[E] TALK TO"), "prompt over a colleague: %s" % _player._prompt)
		_player.interact()
		await _frames(2)
		_check(dlg.is_open, "colleague conversation opens")
		_key(dlg, KEY_ESCAPE)
		_check(not dlg.is_open and not _player.locked, "Esc walks away")

	# --- if the guard is killed first you take the card from the body
	var desk: Node3D = Quest.desk
	Quest.reset()
	Quest.guard = g
	Quest.desk = desk
	Quest.guard_killed()
	_check(Quest.has_card and Quest.stage == Quest.Stage.FIND_DESK, "killing the guard also gets you the card")

	# --- find the desk
	_player.global_position = desk.global_position + Vector3(8, 0.05, 6)
	await _wait(0.3)
	_check(Quest.stage == Quest.Stage.FIND_DESK, "far from the desk: still looking")
	var chair_side: Vector3 = desk.global_transform * Vector3(0, 0, 1.4)
	_stand(chair_side, desk.global_transform * Vector3(0, 1.05, 0.18))
	await _wait(0.3)
	_check(Quest.stage == Quest.Stage.WORK, "walking up to the cactus desk finds it -> objective: start working")
	await _shot("83_desk")
	_stand(chair_side, desk.global_transform * Vector3(0, 1.05, 0.18))
	_check(_player._prompt == "[E] START WORKING", "look at your desk: %s" % _player._prompt)
	_check(desk.get_children().any(func(c): return c is Destructible and c.kind == Destructible.Kind.CACTUS), "a cactus stands on it")

	# --- bullets pass through the use-volume: shoot the monitor
	var monitor: Destructible = null
	for c in desk.get_children():
		if c is Destructible and c.kind == Destructible.Kind.MONITOR:
			monitor = c
	weapons.force_aim = true
	weapons.infinite_ammo = true
	_stand(chair_side, monitor.global_position + Vector3(0, 0.39, 0))
	var shots := 0
	while is_instance_valid(monitor) and monitor.health > 0 and shots < 6:
		pistol._cooldown = 0.0
		pistol.fire()
		await _wait(0.05)
		shots += 1
	_check(shots == 2, "the desk's monitor can still be shot through the use-volume (%d shots)" % shots)

	# --- work: the spreadsheet
	_stand(chair_side, desk.global_transform * Vector3(0, 1.05, 0.18))
	_player.interact()
	await _frames(3)
	_check(ss.is_open and _player.locked and Quest.stage == Quest.Stage.WORK, "E opens the spreadsheet")
	await _wait(0.2)
	await _shot("84_spreadsheet")
	ss.type_text("1")
	ss.submit()
	await _frames(1)
	_check(ss.errors == 1 and ss.solved == 0, "a wrong answer is an error (errors: %d)" % ss.errors)
	_check(ss._buffer == "", "and the cell is cleared")
	await _shot("85_spreadsheet_error")
	var typed_ok := true
	for i in 3:  # real keyboard events for the first answers
		var task: Dictionary = ss.tasks[ss._cur]
		for ch in str(task.answer):
			var ev := InputEventKey.new()
			ev.keycode = (KEY_0 + int(ch)) as Key
			ev.unicode = ch.unicode_at(0)
			ev.pressed = true
			ss._input(ev)
		_key(ss, KEY_ENTER)
		typed_ok = typed_ok and bool(task.done)
	_check(typed_ok and ss.solved == 3, "typing digits and Enter solves rows (%d/10)" % ss.solved)
	_key(ss, KEY_ESCAPE)
	_check(not ss.is_open and not _player.locked, "Esc stands up from the desk")
	await _frames(3)
	_player.interact()
	await _frames(2)
	_check(ss.is_open and ss.solved == 3, "sitting down again keeps your progress")
	await _wait(0.2)
	await _shot("86_spreadsheet_progress")
	var ops := {"+": 0, "-": 0, "×": 0, "÷": 0}
	for t in ss.tasks:
		for o in ops:
			if str(t.text).contains(o):
				ops[o] += 1
	_check(ops["+"] >= 3 and ops["-"] >= 2 and ops["×"] >= 2 and ops["÷"] >= 1, "the sheet mixes all four operations %s" % str(ops))
	while ss.solved < SpreadsheetUI.ROWS:
		var t: Dictionary = ss.tasks[ss._cur]
		ss.type_text(str(t.answer))
		ss.submit()
	_check(ss.solved == 10 and Quest.stage == Quest.Stage.WORK, "all ten rows solved")
	await _wait(1.6)
	_check(Quest.stage == Quest.Stage.DONE, "work done -> mission stage DONE")
	_check(finale.active and _player.locked, "the finale takes over")

	# --- the psychedelic finale
	await _wait(1.5)
	await _shot("87_finale_start")
	_check(finale.intensity > 0.05 and finale.intensity < 1.0, "the wave rises (%.2f)" % finale.intensity)
	await _wait(2.5)
	await _shot("88_finale_wave")
	await _wait(2.8)
	_check(finale.intensity > 0.99, "full psychedelia (%.2f)" % finale.intensity)
	_check(finale._text.modulate.a > 0.9 and Finale.TEXT == "ATTACK AND DETHRONE GOD", "the message is shown: %s" % Finale.TEXT)
	await _shot("89_finale_text")
	await _wait(1.0)
	await _shot("90_finale_text2")
	_key(finale, KEY_ENTER)  # too early: ignored
	_check(not finale._waking, "you cannot wake up right away")
	await _wait(3.5)
	_key(finale, KEY_ENTER)
	_check(finale._waking, "after a while Enter wakes you up")
	await _wait(3.0)
	_check(not finale.active and not _player.locked, "back in the office")
	_check(Quest.armed and pistol.visible and pistol.active and not weapons._card.visible, "after the finale the weapons are unlocked (card put away)")
	weapons.select(1)
	_check(shotgun.visible and not pistol.visible, "and you can switch between them")
	await _wait(0.8)
	await _shot("91_armed")

	# --- the guard after all that
	Quest.guard = g
	_stand(gpos + Vector3(-1.6, 0, 0), gpos + Vector3(0, 1.45, 0))
	_player.interact()
	await _frames(2)
	_check(dlg.is_open and dlg.current_text().contains("different"), "the guard notices the change (%s)" % dlg.current_text().left(24))
	dlg.close()

	# --- the K shortcut: skip the spreadsheet and go straight to the finale
	Quest.stage = Quest.Stage.WORK
	Quest.start_work(_player)
	await _frames(2)
	_check(ss.is_open and ss.solved == 0, "a new sheet opens")
	_key(ss, KEY_K)
	await _frames(2)
	_check(not ss.is_open and Quest.stage == Quest.Stage.DONE and finale.active, "K skips the sheet and goes straight to the finale")
	finale.wake()
	await _wait(3.0)
	_check(not finale.active and not _player.locked, "and back again")

	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
